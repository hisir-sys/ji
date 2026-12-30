@tool
class_name SFCity
extends Node3D
## The streamed city. Drop this node into your game, point `focus` at your camera, and ask it about the world.

signal tile_loaded(tile: Vector2i, lod: int)

const QUALITY := {
	"low": {"near": 100.0, "mid": 460.0, "far": 1700.0, "lamps": 8, "car_range": 0.6, "clutter_range": 0.65},
	"medium": {"near": 260.0, "mid": 900.0, "far": 4200.0, "lamps": 16, "car_range": 1.0, "clutter_range": 1.0},
	"high": {"near": 420.0, "mid": 1500.0, "far": 8000.0, "lamps": 24, "car_range": 1.0, "clutter_range": 1.0},
	"ultra": {"near": 560.0, "mid": 1900.0, "far": 13000.0, "lamps": 32, "car_range": 1.0, "clutter_range": 1.0},
}
const MAX_LAMP_LIGHTS := 32
## Tile LOD switches need this much extra distance before they happen, so boundary tiles do not thrash.
const LOD_HYSTERESIS := 0.12

@export_enum("low", "medium", "high", "ultra") var quality := "medium"
## Shows the streets around `preview_latitude/longitude` while you edit the scene.
@export var editor_preview := true
@export var preview_latitude := 37.7762
@export var preview_longitude := -122.4337
@export var preview_radius := 450.0

var data := CityData.new()
var materials: CityMaterials
var props: PropMeshes
var focus: Node3D

var _loaded := {}          # Vector2i -> {node, lod, streets, lamps}
var _pending := {}         # Vector2i -> {task, lod, result}
var _wanted := {}          # Vector2i -> lod
var _queue: Array = []
var _timer := 0.0
var _finished: Array = []
var _mutex := Mutex.new()
var _workers := 2
var _lamp_lights: Array[OmniLight3D] = []
var _night := false
## Milliseconds per frame spent putting finished tiles into the scene.
var collect_budget_ms := 10


func _ready() -> void:
	if not data.open():
		push_error("city_b.pack is missing: put the file from part 2 next to project.godot" if data.missing_part else "res://data is missing: the city data did not import")
		set_process(false)
		return
	materials = CityMaterials.new(data)
	props = PropMeshes.new()
	_workers = clampi(OS.get_processor_count() - 2, 1, 4)
	_make_water()
	if Engine.is_editor_hint():
		if editor_preview:
			_build_preview()
		return
	for i in MAX_LAMP_LIGHTS:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.72, 0.4)
		light.light_energy = 7.0
		light.omni_range = 26.0
		light.omni_attenuation = 1.0
		light.visible = false
		add_child(light)
		_lamp_lights.append(light)


func _exit_tree() -> void:
	for t in _pending:
		WorkerThreadPool.wait_for_task_completion(_pending[t].task)
	_pending.clear()


func _make_water() -> void:
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60000, 60000)
	sea.mesh = plane
	sea.material_override = materials.water
	sea.position = Vector3(data.x0 + data.tc * data.tile * 0.5, 0.0, data.z0 + data.tr * data.tile * 0.5)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea.layers = 1 << (SFReflections.WATER_LAYER - 1)
	add_child(sea)
	var steam := SFSteam.new()
	steam.setup(data)
	add_child(steam)
	var tea_garden := data.latlon_to_world(37.7701, -122.4704)
	for lake in data.lakes:
		# the Tea Garden's pond has clear water and koi of its own
		if tea_garden.distance_to(Vector2((lake.x0 + lake.x1) * 0.5, (lake.z0 + lake.z1) * 0.5)) < 60.0:
			add_child(SFKoiPond.new(data, lake))
			continue
		var m := MeshInstance3D.new()
		var p := PlaneMesh.new()
		p.size = Vector2(lake.x1 - lake.x0, lake.z1 - lake.z0)
		m.mesh = p
		m.material_override = materials.water
		m.layers = 1 << (SFReflections.WATER_LAYER - 1)
		m.position = Vector3((lake.x0 + lake.x1) * 0.5, lake.level, (lake.z0 + lake.z1) * 0.5)
		add_child(m)


func set_quality(value: String) -> void:
	if not QUALITY.has(value):
		value = "medium"
	quality = value
	_timer = 0.0
	if materials:
		materials.set_quality(value)


## Low graphics rebuild near tiles with fewer fittings, half the trees and half the parked cars.
func _detail_level() -> int:
	return 0 if quality == "low" else 1


func set_night(value: bool) -> void:
	_night = value
	RenderingServer.global_shader_parameter_set("night_amount", 1.0 if value else 0.0)
	if props:
		props.lamp_glass.emission_enabled = value


## Builds a few tiles straight away for the editor viewport. Nothing is saved into the scene.
func _build_preview() -> void:
	var at := data.latlon_to_world(preview_latitude, preview_longitude)
	for t in data.tiles:
		var o := data.tile_origin(t)
		var d := Vector2(maxf(maxf(o.x - at.x, at.x - o.x - data.tile), 0.0), maxf(maxf(o.y - at.y, at.y - o.y - data.tile), 0.0)).length()
		if data.tiles[t][5] == 1 or d > 2500.0:
			continue
		var lod := 0 if d <= 0.0 else (1 if d <= preview_radius else 3)
		_wanted[t] = lod
		_attach(TileBuilder.build(data, t, lod))


func _process(delta: float) -> void:
	if not focus or not materials:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.35
		_plan()
		if _night:
			_place_lamp_lights()
		else:
			for l in _lamp_lights:
				l.visible = false
	_dispatch()
	_collect()


## Level of detail wanted at distance `d`. With hysteresis, a tile only drops a level once clearly past
## the boundary and only gains one once clearly inside it, so standing on a boundary does not rebuild tiles.
static func _lod_for(d: float, q: Dictionary, have: int) -> int:
	var lod := 3
	if d <= q.near:
		lod = 0
	elif d <= q.mid:
		lod = 1
	elif d <= q.far:
		lod = 2
	if have < 0 or have > 3 or absi(have - lod) != 1:
		return lod
	var edges := [q.near, q.mid, q.far]
	if lod > have:
		return lod if d > float(edges[have]) * (1.0 + LOD_HYSTERESIS) else have
	return lod if d <= float(edges[lod]) * (1.0 - LOD_HYSTERESIS) else have


## Decides which level of detail every tile should have from where the focus is now.
func _plan() -> void:
	var here := focus.global_position
	var q: Dictionary = QUALITY[quality]
	var detail := _detail_level()
	var height := maxf(here.y - data.coarse_height(here.x, here.z), 0.0)
	_wanted.clear()
	_queue.clear()
	for t in data.tiles:
		if data.tiles[t][5] == 1:
			continue
		var o := data.tile_origin(t)
		var dx := maxf(maxf(o.x - here.x, here.x - o.x - data.tile), 0.0)
		var dz := maxf(maxf(o.y - here.z, here.z - o.y - data.tile), 0.0)
		var d := Vector3(dx, dz, maxf(height - 60.0, 0.0)).length()
		var have: int = _loaded[t].lod if _loaded.has(t) else -1
		var lod := _lod_for(d, q, have)
		_wanted[t] = lod
		if have == lod and (have > 1 or int(_loaded[t].get("detail", 1)) == detail):
			continue
		if _pending.has(t) and _pending[t].lod == lod and int(_pending[t].get("detail", 1)) == detail:
			continue
		# nearest first; a tile with nothing at all on screen jumps the queue
		var rank := d + lod * 150.0 - (600.0 if have < 0 else 0.0)
		_queue.append([rank, t, lod])
	_queue.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _dispatch() -> void:
	var detail := _detail_level()
	while _pending.size() < _workers and not _queue.is_empty():
		var job: Array = _queue.pop_front()
		var t: Vector2i = job[1]
		var lod: int = job[2]
		if _pending.has(t):
			continue
		var entry := {"lod": lod, "detail": detail}
		_pending[t] = entry
		entry.task = WorkerThreadPool.add_task(_work.bind(t, lod, detail))


func _work(t: Vector2i, lod: int, detail: int) -> void:
	var result := TileBuilder.build(data, t, lod, detail)
	_mutex.lock()
	_finished.append(result)
	_mutex.unlock()


func _collect() -> void:
	var spent := Time.get_ticks_msec()
	while true:
		_mutex.lock()
		var result = _finished.pop_front() if not _finished.is_empty() else null
		_mutex.unlock()
		if result == null:
			return
		var t: Vector2i = result.t
		WorkerThreadPool.wait_for_task_completion(_pending[t].task)
		_pending.erase(t)
		var current: bool = _wanted.get(t, -1) == result.lod
		if current and result.lod <= 1 and int(result.get("detail", 1)) != _detail_level():
			current = false
		if current:
			_attach(result)
		if Time.get_ticks_msec() - spent > collect_budget_ms:
			return


func _attach(result: Dictionary) -> void:
	var t: Vector2i = result.t
	var lod: int = result.lod
	var detail: int = int(result.get("detail", 1))
	var node := Node3D.new()
	node.name = "Tile_%d_%d" % [t.x, t.y]
	var q: Dictionary = QUALITY[quality]
	var clutter_range: float = q.get("clutter_range", 1.0)

	# the baked ambient occlusion map is shared by the terrain and road materials of this tile
	var ao_tex: Texture2D = null
	if lod < 2 and result.has("ao"):
		ao_tex = ImageTexture.create_from_image(result.ao)

	var ground := ArrayMesh.new()
	ground.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result.terrain)
	if lod < 2:
		var m: ShaderMaterial = materials.terrain.duplicate()
		m.set_shader_parameter("surf_map", ImageTexture.create_from_image(result.surf))
		m.set_shader_parameter("tile_origin", data.tile_origin(t))
		if ao_tex:
			m.set_shader_parameter("ground_ao", ao_tex)
		ground.surface_set_material(0, m)
	else:
		ground.surface_set_material(0, materials.far_ground)
	_instance(node, ground, false)

	if lod < 3:
		# walls and ironwork already share one compressed surface (see TileBuilder.build)
		_instance(node, result.walls.to_mesh(materials.facade), lod < 2)
		if lod == 0 and result.trims != null and not result.trims.idx.is_empty():
			_instance(node, result.trims.to_mesh(materials.facade), true)
		_instance(node, result.roofs.to_mesh(materials.roof), lod == 0)
		var road_mesh: ArrayMesh = result.roads.to_mesh(materials.road)
		if road_mesh and lod < 2 and ao_tex:
			var rm: ShaderMaterial = materials.road.duplicate()
			rm.set_shader_parameter("ground_ao", ao_tex)
			rm.set_shader_parameter("tile_origin", data.tile_origin(t))
			road_mesh.surface_set_material(0, rm)
		_instance(node, road_mesh, false)

	# Occlusion culling: the tall, sizeable buildings of the tile as closed footprint prisms in one occluder.
	if lod < 2 and result.has("occluders") and not result.occluders.is_empty():
		var shape := ArrayOccluder3D.new()
		shape.set_arrays(result.occluders[0], result.occluders[1])
		var culler := OccluderInstance3D.new()
		culler.occluder = shape
		node.add_child(culler)

	var lamp_points := PackedVector3Array()
	if lod < 2:
		for cell in result.trees:
			for kind in PropMeshes.TREE_KINDS:
				var buffer: PackedFloat32Array = result.trees[cell][kind]
				if lod == 0:
					_multi(node, props.trees[kind], buffer, false, true, 150.0)
					_multi(node, props.trees_far[kind], buffer, false, false, 0.0, 150.0)
					if kind == 5:
						_multi(node, props.petals, buffer, false, false, 110.0)
				else:
					_multi(node, props.trees_far[kind], buffer, false, false, 1600.0)
	if lod == 0:
		# parked cars are drawn by SFStreetCars with proxies of the real car assets, from `parked`
		_instance(node, result.wires.to_mesh(props.utility_material), true)
		for cell in result.clutter:
			var sets: Array = result.clutter[cell]
			_multi(node, props.hydrant, sets[StreetKit.HYDRANT], true, true, 190.0 * clutter_range)
			_multi(node, props.bin, sets[StreetKit.BIN], true, true, 170.0 * clutter_range)
			_multi(node, props.meter, sets[StreetKit.METER], true, false, 140.0 * clutter_range)
			_multi(node, props.weed, sets[StreetKit.WEED], true, false, 125.0 * clutter_range)
			_multi(node, props.lantern, sets[StreetKit.LANTERN], true, false, 320.0 * clutter_range)
		_multi(node, props.lamp, result.lamps, false, false, 700.0)
		_multi(node, props.signal_pole, result.signals, false, false, 600.0)
		var f: PackedFloat32Array = result.lamps
		for i in f.size() / 12:
			lamp_points.append(Vector3(f[i * 12 + 3], f[i * 12 + 7] + 6.9, f[i * 12 + 11]) + Vector3(f[i * 12 + 2], 0, f[i * 12 + 10]) * 1.45)
		_collision(node, result)

	add_child(node)
	if _loaded.has(t):
		_loaded[t].node.queue_free()
	_loaded[t] = {"node": node, "lod": lod, "detail": detail, "streets": result.get("streets", []), "lamps": lamp_points,
			"parked": result.get("cars", {}) if lod == 0 else {}}
	tile_loaded.emit(t, lod)


func _instance(parent: Node3D, mesh: ArrayMesh, shadows: bool) -> void:
	if mesh == null:
		return
	var m := MeshInstance3D.new()
	m.mesh = mesh
	if not shadows:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)


func _multi(parent: Node3D, mesh: Mesh, buffer: PackedFloat32Array, coloured: bool, shadows: bool, range_end: float,
		range_begin := 0.0) -> void:
	if buffer.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = coloured
	mm.mesh = mesh
	mm.instance_count = buffer.size() / (16 if coloured else 12)
	mm.buffer = buffer
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	# ranges are measured to the middle of the instances, so near and far versions swap together
	m.visibility_range_end = range_end
	m.visibility_range_begin = range_begin
	if not shadows:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)


func _collision(node: Node3D, result: Dictionary) -> void:
	var body := StaticBody3D.new()
	var origin := data.tile_origin(result.t)
	var shape := HeightMapShape3D.new()
	shape.map_width = 129
	shape.map_depth = 129
	var scaled := PackedFloat32Array()
	scaled.resize(129 * 129)
	for i in 129 * 129:
		scaled[i] = result.heights[i] / data.cell
	shape.map_data = scaled
	var ground := CollisionShape3D.new()
	ground.shape = shape
	ground.scale = Vector3.ONE * data.cell
	ground.position = Vector3(origin.x + data.tile * 0.5, 0, origin.y + data.tile * 0.5)
	body.add_child(ground)
	if not result.solid.is_empty():
		var solid := ConcavePolygonShape3D.new()
		solid.backface_collision = true
		solid.set_faces(result.solid)
		var cs := CollisionShape3D.new()
		cs.shape = solid
		body.add_child(cs)
	node.add_child(body)


## Parked car instance buffers of the loaded tiles near `position_`: entries are [tile origin, cells]
## where cells maps a 128 m cell index to its per-street-model PackedFloat32Array of instances
## (16 floats each: transform + colour). SFStreetCars turns them into proxies and colliders.
func parked_buffers(position_: Vector3, radius: float) -> Array:
	var out: Array = []
	for key in _loaded:
		var info: Dictionary = _loaded[key]
		if int(info.lod) != 0:
			continue
		var buffers: Dictionary = info.get("parked", {})
		if buffers.is_empty():
			continue
		var o := data.tile_origin(key)
		var nearest_x := clampf(position_.x, o.x, o.x + data.tile)
		var nearest_z := clampf(position_.z, o.y, o.y + data.tile)
		if Vector2(nearest_x - position_.x, nearest_z - position_.z).length() > radius + 96.0:
			continue
		out.append([o, buffers])
	return out


## Distance factor for parked cars and traffic at the current quality tier.
func car_range() -> float:
	return float(QUALITY[quality].get("car_range", 1.0))


## Streets close enough for traffic and people: entries are
## [name, points, width, one way, class, pavement width, sides without pavement, is bridge].
func streets_near(position_: Vector3) -> Array:
	var out: Array = []
	var t := data.tile_at(position_.x, position_.z)
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var key := t + Vector2i(dx, dz)
			if _loaded.has(key) and _loaded[key].lod == 0:
				out.append_array(_loaded[key].streets)
	return out


## Streets of the loaded tiles within `radius`, ready to draw: [points in (x, z), width, colour].
func streets_around(position_: Vector3, radius: float) -> Array:
	var out: Array = []
	for key in _loaded:
		var o := data.tile_origin(key)
		if position_.x < o.x - radius or position_.x > o.x + data.tile + radius \
				or position_.z < o.y - radius or position_.z > o.y + data.tile + radius:
			continue
		for street in _loaded[key].streets:
			var pts: PackedVector3Array = street[1]
			var flat := PackedVector2Array()
			for p in pts:
				flat.append(Vector2(p.x, p.z))
			var major: bool = street[4] in ["motorway", "trunk", "primary", "secondary"]
			out.append([flat, maxf(float(street[2]) * 0.8, 5.0), major])
	return out


## Frustum test with a margin: a lamp that sits just outside the screen can still light what is on it.
static func _in_view(cam: Camera3D, p: Vector3, pad: float) -> bool:
	if cam == null:
		return true
	if cam.is_position_in_frustum(p):
		return true
	var b := cam.global_transform.basis
	for offset in [b.x * pad, -b.x * pad, b.y * pad, Vector3(0, pad, 0)]:
		if cam.is_position_in_frustum(p + offset):
			return true
	return false


## Hands the nearest street lamps that are inside the view frustum to the pooled OmniLights.
## Lamps behind the camera or far to the side do not consume a dynamic light at all.
func _place_lamp_lights() -> void:
	var here := focus.global_position
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var limit: int = int(QUALITY[quality].get("lamps", 16))
	var near: Array = []
	for t in _loaded:
		for p in _loaded[t].lamps:
			var d: float = here.distance_squared_to(p)
			if d < 90.0 * 90.0 and _in_view(cam, p, 12.0):
				near.append([d, p])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _lamp_lights.size():
		var show := i < near.size() and i < limit
		_lamp_lights[i].visible = show
		if show:
			_lamp_lights[i].global_position = near[i][1]


# ------------------------------------------------------------------ questions your game can ask
## True once the ground, walls and collision around this point are in place.
func is_ready_at(position_: Vector3) -> bool:
	var t := data.tile_at(position_.x, position_.z)
	return data.tiles[t][5] == 1 or (_loaded.has(t) and _loaded[t].lod == 0)


## Tiles still waiting to be built at any level of detail.
func pending_count() -> int:
	return _queue.size() + _pending.size()


func near_pending_count() -> int:
	var n := 0
	for t in _wanted:
		if _wanted[t] <= 1 and (not _loaded.has(t) or _loaded[t].lod != _wanted[t]):
			n += 1
	return n


func ground_height(x: float, z: float) -> float:
	return data.ground_height(x, z)


func district_at(position_: Vector3) -> String:
	return data.district_at(position_.x, position_.z)


func street_at(position_: Vector3) -> String:
	var best := ""
	var best_d := 18.0 * 18.0
	var t := data.tile_at(position_.x, position_.z)
	var p := Vector2(position_.x, position_.z)
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var key := t + Vector2i(dx, dz)
			if not _loaded.has(key):
				continue
			for street in _loaded[key].streets:
				if street[0] == "":
					continue
				var pts: PackedVector3Array = street[1]
				for i in pts.size() - 1:
					var a := Vector2(pts[i].x, pts[i].z)
					var b := Vector2(pts[i + 1].x, pts[i + 1].z)
					var d := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, a, b))
					if d < best_d:
						best_d = d
						best = street[0]
	return best


## The closest point of a street within `reach` metres, or `position_` unchanged.
func snap_to_street(position_: Vector3, reach := 70.0) -> Vector3:
	var p := Vector2(position_.x, position_.z)
	var best_d := reach * reach
	var best := position_
	for key in _loaded:
		for street in _loaded[key].streets:
			var pts: PackedVector3Array = street[1]
			for i in pts.size() - 1:
				var a := Vector2(pts[i].x, pts[i].z)
				var b := Vector2(pts[i + 1].x, pts[i + 1].z)
				var q := Geometry2D.get_closest_point_to_segment(p, a, b)
				var d := p.distance_squared_to(q)
				if d < best_d:
					best_d = d
					var f := 0.0 if a.distance_to(b) < 0.01 else a.distance_to(q) / a.distance_to(b)
					best = Vector3(q.x, lerpf(pts[i].y, pts[i + 1].y, f), q.y)
	return best
