class_name SFStreetCars
extends Node3D
## The parked cars of the streamed city. They are drawn with proxy meshes decimated from the real
## car .glb assets (see SFCarProxies), coloured per car, split into near and far detail by distance,
## and made solid for the player and other vehicles while close. Any one of them can be taken:
## [method take_nearest] removes the parked proxy (or a moving traffic car, via SFLife) and returns
## what is needed to spawn the full drivable SFVehicle of the same asset in its place.

const NEAR_DIST := 52.0
const FAR_DIST := 360.0
const SOLID_DIST := 80.0
const REBUILD_MOVE := 6.0
const REACH := 5.0
const CELL := 128.0

var city: SFCity
var player: SFPlayer
var life: SFLife
var hud: SFHud

var _models := 0
var _near_meshes: Array = []     # model -> MultiMeshInstance3D (or null without a proxy)
var _far_meshes: Array = []
var _shapes: Array = []          # model -> BoxShape3D
var _entries: Array = []         # parked cars around the player: {key, model, pos, basis, colour}
var _taken := {}                 # parked-car key -> true (already driven away)
var _bodies := {}                # parked-car key -> StaticBody3D (only while within SOLID_DIST)
var _dirty := true
var _pool_pos := Vector3(1.0e9, 0.0, 1.0e9)
var _quality := ""


func setup(city_: SFCity, player_: SFPlayer, life_: SFLife, hud_: SFHud) -> void:
	city = city_
	player = player_
	life = life_
	hud = hud_
	_models = SFVehicleSpecs.STREET.size()
	for model in _models:
		var pair: Array = []
		for far: bool in [false, true]:
			var mesh := SFCarProxies.far_mesh(model) if far else SFCarProxies.near_mesh(model)
			if mesh == null:
				pair.append(null)
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = 0
			mm.visible_instance_count = 0
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.custom_aabb = AABB(Vector3(-20000.0, -100.0, -20000.0), Vector3(40000.0, 1000.0, 40000.0))
			if far:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			pair.append(node)
		_near_meshes.append(pair[0])
		_far_meshes.append(pair[1])
		var box := BoxShape3D.new()
		box.size = SFCarProxies.collision_box(model)
		_shapes.append(box)
	city.tile_loaded.connect(_on_tile_loaded)


func _on_tile_loaded(_tile: Vector2i, _lod: int) -> void:
	_dirty = true


func _process(_delta: float) -> void:
	_ensure_fresh()


## Rebuilds the visible parked cars if a tile arrived, the quality changed or the player moved on.
func _ensure_fresh() -> void:
	if not city or not player:
		return
	if _quality != city.quality:
		_quality = city.quality
		_dirty = true
	var p := player.global_position
	if _dirty or Vector2(p.x - _pool_pos.x, p.z - _pool_pos.z).length() > REBUILD_MOVE:
		_rebuild(p)


func _rebuild(p: Vector3) -> void:
	_dirty = false
	_pool_pos = p
	_entries.clear()
	var near_buf: Array = []
	var far_buf: Array = []
	for model in _models:
		near_buf.append(PackedFloat32Array())
		far_buf.append(PackedFloat32Array())
	var car_range := city.car_range()
	var near_d := NEAR_DIST * car_range
	var far_d := FAR_DIST * car_range
	var near_d2 := near_d * near_d
	var far_d2 := far_d * far_d
	var cell_reach := far_d + 96.0
	for item: Array in city.parked_buffers(p, far_d):
		var origin: Vector2 = item[0]
		var cells: Dictionary = item[1]
		for cell: int in cells:
			var cx := origin.x + (float(cell & 3) + 0.5) * CELL
			var cz := origin.y + (float(cell >> 2) + 0.5) * CELL
			if Vector2(cx - p.x, cz - p.z).length_squared() > cell_reach * cell_reach:
				continue
			var per_model: Array = cells[cell]
			for model in mini(per_model.size(), _models):
				var buffer: PackedFloat32Array = per_model[model]
				var dst: PackedFloat32Array
				for i in buffer.size() / 16:
					var k := i * 16
					var pos := Vector3(buffer[k + 3], buffer[k + 7], buffer[k + 11])
					var dx := pos.x - p.x
					var dy := pos.y - p.y
					var dz := pos.z - p.z
					var d2 := dx * dx + dy * dy + dz * dz
					if d2 > far_d2:
						continue
					var key := Vector3i(roundi(pos.x * 100.0), roundi(pos.y * 100.0), roundi(pos.z * 100.0))
					if _taken.has(key):
						continue
					var basis := Basis(Vector3(buffer[k], buffer[k + 4], buffer[k + 8]),
							Vector3(buffer[k + 1], buffer[k + 5], buffer[k + 9]),
							Vector3(buffer[k + 2], buffer[k + 6], buffer[k + 10]))
					_entries.append({"key": key, "model": model, "pos": pos, "basis": basis,
							"colour": Color(buffer[k + 12], buffer[k + 13], buffer[k + 14], 1.0)})
					if d2 <= near_d2:
						dst = near_buf[model]
						for j in 16:
							dst.append(buffer[k + j])
						near_buf[model] = dst
					else:
						dst = far_buf[model]
						for j in 16:
							dst.append(buffer[k + j])
						far_buf[model] = dst
	for model in _models:
		_set_pool(_near_meshes[model], near_buf[model])
		_set_pool(_far_meshes[model], far_buf[model])
	_update_solids(p)


func _set_pool(node: MultiMeshInstance3D, buffer: PackedFloat32Array) -> void:
	if node == null:
		return
	var mm := node.multimesh
	var n := buffer.size() / 16
	mm.instance_count = n
	if n > 0:
		mm.buffer = buffer
	mm.visible_instance_count = n


## Parked cars close to the player get a static box collider; far ones have none.
func _update_solids(p: Vector3) -> void:
	var keep := {}
	var solid_d2 := SOLID_DIST * SOLID_DIST
	for entry: Dictionary in _entries:
		var pos: Vector3 = entry.pos
		if pos.distance_squared_to(p) > solid_d2:
			continue
		var key: Vector3i = entry.key
		keep[key] = true
		if _bodies.has(key):
			continue
		var model: int = entry.model
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var box := CollisionShape3D.new()
		box.shape = _shapes[model]
		box.position = SFCarProxies.aabb_centre(model)
		body.add_child(box)
		add_child(body)
		# heading only: the proxy's slight per-car size scale must not scale the collider
		var basis: Basis = entry.basis
		body.global_transform = Transform3D(Basis(Vector3.UP, atan2(basis.z.x, basis.z.z)), pos)
		_bodies[key] = body
	for key: Vector3i in _bodies.keys():
		if not keep.has(key):
			_drop_body(key)


func _drop_body(key: Vector3i) -> void:
	if not _bodies.has(key):
		return
	var body: StaticBody3D = _bodies[key]
	body.collision_layer = 0
	body.queue_free()
	_bodies.erase(key)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _nearest_parked(pos: Vector3, reach: float) -> Dictionary:
	var best := {}
	var best_d := reach
	for entry: Dictionary in _entries:
		var at: Vector3 = entry.pos
		if absf(at.y - pos.y) > 2.6:
			continue
		var d := _flat(at, pos)
		if d < best_d:
			best_d = d
			best = entry
	return best


## Title of the car that pressing E would take here, or "" when none is in reach.
func nearest_title(pos: Vector3, reach := REACH) -> String:
	if not city or not player:
		return ""
	_ensure_fresh()
	var parked := _nearest_parked(pos, reach)
	var parked_d := reach + 1.0
	if not parked.is_empty():
		var ppos: Vector3 = parked.pos
		parked_d = _flat(ppos, pos)
	var car := life.nearest_car(pos, reach) if life else {}
	if not car.is_empty():
		var cpos: Vector3 = car.pos
		if _flat(cpos, pos) < parked_d:
			var car_model: int = car.model
			return SFCarProxies.title(car_model)
	if not parked.is_empty():
		var model: int = parked.model
		return SFCarProxies.title(model)
	return ""


## Takes the nearest parked car, or moving traffic car, within `reach` of `pos`.
## Returns {model, title, colour, pos, yaw, speed} for SFGarage, or {} when there is none.
func take_nearest(pos: Vector3, reach := REACH) -> Dictionary:
	if not city or not player:
		return {}
	_ensure_fresh()
	var parked := _nearest_parked(pos, reach)
	var parked_d := reach + 1.0
	if not parked.is_empty():
		var ppos: Vector3 = parked.pos
		parked_d = _flat(ppos, pos)
	var car := life.nearest_car(pos, reach) if life else {}
	if not car.is_empty():
		var cpos: Vector3 = car.pos
		if _flat(cpos, pos) < parked_d:
			return life.take_car(car)
	if not parked.is_empty():
		return _take_parked(parked)
	if not car.is_empty():
		return life.take_car(car)
	return {}


func _take_parked(entry: Dictionary) -> Dictionary:
	var key: Vector3i = entry.key
	_taken[key] = true
	var model: int = entry.model
	var colour: Color = entry.colour
	var pos: Vector3 = entry.pos
	var basis: Basis = entry.basis
	var yaw := atan2(basis.z.x, basis.z.z)
	# rebuild now so the proxy and its collider are gone before the full vehicle is spawned
	_rebuild(player.global_position)
	return {"model": model, "title": SFCarProxies.title(model), "colour": colour, "pos": pos, "yaw": yaw, "speed": 0.0}


## True when a parked or moving car stands within `radius` of `spot` (used when placing a brought car).
func is_occupied(spot: Vector3, radius: float) -> bool:
	if not city or not player:
		return false
	_ensure_fresh()
	for entry: Dictionary in _entries:
		var at: Vector3 = entry.pos
		if absf(at.y - spot.y) < 2.6 and _flat(at, spot) < radius:
			return true
	if life and life.is_occupied(spot, radius):
		return true
	return false


## Removes every parked car and collider, for example before a jump across town.
func clear() -> void:
	for key: Vector3i in _bodies.keys():
		_drop_body(key)
	_bodies.clear()
	_entries.clear()
	_taken.clear()
	for model in _models:
		_set_pool(_near_meshes[model], PackedFloat32Array())
		_set_pool(_far_meshes[model], PackedFloat32Array())
	_pool_pos = Vector3(1.0e9, 0.0, 1.0e9)
	_dirty = true
