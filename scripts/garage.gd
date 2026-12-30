class_name SFGarage
extends Node3D
## Owns the drivable vehicles: brings them to the player, and handles getting in and out.

const MAX_PARKED := 8

var city: SFCity
var player: SFPlayer
var hud: SFHud
## Parked and moving street cars (real asset proxies) that can be taken with E. Set by main.gd.
var street: SFStreetCars
## Enterable shops; set by main.gd so car prompts yield to shop doors and the indoor room.
var interiors: SFInteriors
var vehicles: Array[SFVehicle] = []
var skids := SFSkids.new()
var _next := 0
var _mats: Dictionary
var _welcome := true
var _prompted := ""
var _prompt_wait := 0.0


func setup(city_: SFCity, player_: SFPlayer, hud_: SFHud) -> void:
	city = city_
	player = player_
	hud = hud_
	_mats = SFCarMesh.materials()
	add_child(skids)
	_key_action("enter_vehicle", KEY_E, JOY_BUTTON_X)
	_key_action("next_vehicle", KEY_B, JOY_BUTTON_DPAD_UP)
	_key_action("flip_vehicle", KEY_X, JOY_BUTTON_DPAD_DOWN)
	_key_action("car_doors", KEY_Q, JOY_BUTTON_DPAD_LEFT)
	_key_action("car_mirror", KEY_K, JOY_BUTTON_DPAD_RIGHT)
	var mirror := SFMirror.new()
	add_child(mirror)
	mirror.setup(city, player, hud)


func _key_action(action: String, key: Key, button: JoyButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var k := InputEventKey.new()
	k.physical_keycode = key
	InputMap.action_add_event(action, k)
	var b := InputEventJoypadButton.new()
	b.button_index = button
	InputMap.action_add_event(action, b)


func _unhandled_input(event: InputEvent) -> void:
	if player.held or hud.map_open():
		return
	if event.is_action_pressed("enter_vehicle"):
		if player.vehicle:
			player.leave_vehicle()
		else:
			var v := nearest(5.0)
			if v:
				player.enter_vehicle(v)
				hud.toast(v.title)
			else:
				# any parked or moving street car of the real asset pool can be taken too
				var taken := street.take_nearest(player.global_position, SFStreetCars.REACH) if street else {}
				if taken.is_empty():
					hud.toast("No vehicle close by - press B to bring one")
				else:
					var got := _enter_taken(taken)
					hud.toast(got.title)
		_prompted = ""
		_prompt_wait = 0.0
	elif event.is_action_pressed("car_doors"):
		var target := player.vehicle if player.vehicle else nearest(5.0)
		if target:
			target.toggle_doors()
	elif event.is_action_pressed("next_vehicle"):
		bring_next()
	elif event.is_action_pressed("flip_vehicle") and player.vehicle:
		player.vehicle.flip_upright()


## Spawns the full drivable asset car for a street car taken by [method SFStreetCars.take_nearest]
## (same model, colour, position and heading; moving traffic keeps its speed) and gets in.
func _enter_taken(taken: Dictionary) -> SFVehicle:
	var model: int = taken.model
	var index := SFCarProxies.list_index(model)
	if index < 0:
		index = 0
	var colour: Color = taken.colour
	var at: Vector3 = taken.pos
	var yaw: float = taken.yaw
	var speed: float = taken.get("speed", 0.0)
	var v := spawn(index, at, yaw, colour, speed)
	player.enter_vehicle(v)
	return v


## Shows a prompt when the player on foot is close enough to get into a car (brought or street).
func _process(delta: float) -> void:
	if not player or not hud or player.held:
		return
	_prompt_wait = maxf(_prompt_wait - delta, 0.0)
	if player.vehicle or hud.map_open() or player.indoors or (interiors and interiors.is_inside()):
		_prompted = ""
		return
	if interiors and not interiors.nearest_entrance(SFInteriors.REACH).is_empty():
		_prompted = ""
		return
	if _prompt_wait > 0.0:
		return
	var title := ""
	var v := nearest(SFStreetCars.REACH)
	if v:
		title = v.title
	elif street:
		title = street.nearest_title(player.global_position, SFStreetCars.REACH)
	if title == "":
		_prompted = ""
		return
	if title != _prompted:
		_prompted = title
		_prompt_wait = 4.0
		hud.toast("Press E to drive the " + title)


func nearest(reach: float) -> SFVehicle:
	var best: SFVehicle = null
	for v in vehicles:
		var d := v.global_position.distance_to(player.global_position)
		if d < reach:
			reach = d
			best = v
	return best


## Puts the next vehicle of the list on the road beside the player, or swaps the one being driven for it.
func bring_next(road_reach := 14.0) -> SFVehicle:
	while not SFVehicleSpecs.present(SFVehicleSpecs.LIST[_next % SFVehicleSpecs.LIST.size()]):
		_next += 1
	var spec: Dictionary = SFVehicleSpecs.LIST[_next % SFVehicleSpecs.LIST.size()]
	var at: Vector3
	var yaw: float
	var old := player.vehicle
	if old:
		at = old.global_position
		yaw = old.heading()
		player.leave_vehicle()
		vehicles.erase(old)
		old.collision_layer = 0   # so the new car is not measured on top of the old one
		old.queue_free()
	else:
		yaw = player.view_yaw() + PI
		var view := Vector3(sin(yaw), 0, cos(yaw))
		at = player.global_position + view * 4.5
		var road := _road_near(at, view, road_reach)
		if road:
			at = road[0]
			yaw = atan2(road[1].x, road[1].z)
		at = _free_spot(at, Vector3(sin(yaw), 0, cos(yaw)))
	var v := spawn(_next % SFVehicleSpecs.LIST.size(), at, yaw)
	_next += 1
	if old:
		player.enter_vehicle(v)
	var far := v.global_position.distance_to(player.global_position) > 8.0
	var hint := " - parked on the street, or press B to bring one to you" if far else " - press E to get in"
	hud.toast(spec.title + ("" if old else hint))
	return v


## The first place along the road, from `at`, that no other vehicle is standing on.
func _free_spot(at: Vector3, along: Vector3) -> Vector3:
	for step in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
		var spot: Vector3 = at + along * (6.5 * step)
		# not on top of the person it is being brought to
		var clear := Vector2(spot.x - player.global_position.x, spot.z - player.global_position.z).length() >= 4.0
		for v in vehicles:
			if Vector2(v.global_position.x - spot.x, v.global_position.z - spot.z).length() < 5.5:
				clear = false
		if clear and street and street.is_occupied(spot, 2.8):
			clear = false
		if clear:
			return spot
	return at


## [point, direction] of the closest street within `reach` metres, pointing the way the player looks, or [].
func _road_near(at: Vector3, view: Vector3, reach: float) -> Array:
	var best: Array = []
	var best_d := reach * reach
	var p := Vector2(at.x, at.z)
	for street in city.streets_near(at):
		var pts: PackedVector3Array = street[1]
		for i in pts.size() - 1:
			var a := Vector2(pts[i].x, pts[i].z)
			var b := Vector2(pts[i + 1].x, pts[i + 1].z)
			var q := Geometry2D.get_closest_point_to_segment(p, a, b)
			var d := p.distance_squared_to(q)
			if d < best_d and a != b:
				best_d = d
				var along := (pts[i + 1] - pts[i]).normalized()
				if along.dot(view) < 0.0:
					along = -along
				var f := a.distance_to(q) / a.distance_to(b)
				best = [Vector3(q.x, lerpf(pts[i].y, pts[i + 1].y, f), q.y), along]
	return best


## Spawns the LIST vehicle `index` at `at` facing `yaw`. `paint` (alpha > 0) recolours the body paint
## of cars that support tinting, and `speed` is the forward speed it starts with (for moving traffic).
func spawn(index: int, at: Vector3, yaw: float, paint := Color(0.0, 0.0, 0.0, 0.0), speed := 0.0) -> SFVehicle:
	var spec: Dictionary = SFVehicleSpecs.LIST[index]
	spec = SFVehicleSpecs.resolve(spec.duplicate())
	var v := SFVehicle.new()
	add_child(v)
	var parts := SFVehicleSpecs.build(spec, _mats)
	if paint.a > 0.0:
		SFVehicleSpecs.tint(parts, spec, paint)
	v.setup(spec, parts[0], parts[1])
	v.skids = skids
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(at + Vector3(0, 3, 0), at - Vector3(0, 10, 0))
	# measure the road, not the roof of whatever is parked there
	var skip: Array[RID] = [player.get_rid(), v.get_rid()]
	for other in vehicles:
		skip.append(other.get_rid())
	query.exclude = skip
	query.collision_mask = 1
	var hit := space.intersect_ray(query)
	if hit:
		at.y = hit.position.y
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.15, 0))
	v.reset_physics_interpolation()
	if speed > 0.01:
		v.linear_velocity = Basis(Vector3.UP, yaw) * Vector3(0.0, 0.0, speed)
	vehicles.append(v)
	while vehicles.size() > MAX_PARKED:
		var gone: SFVehicle = vehicles.pop_front()
		if gone == player.vehicle:
			vehicles.append(gone)
		else:
			gone.queue_free()
	return v


func _physics_process(_delta: float) -> void:
	if not player or player.held:
		return
	if _welcome and city.is_ready_at(player.global_position):
		_welcome = false
		# the first one waits on the nearest real road
		bring_next(45.0)
	for v in vehicles:
		# never let a vehicle fall through ground that is still being built
		var ready_ := city.is_ready_at(v.global_position)
		if not ready_ and not v.freeze:
			v.frozen_for_streaming = true
			v.set_meta("speed", v.linear_velocity)
			v.freeze = true
		elif ready_ and v.frozen_for_streaming:
			v.frozen_for_streaming = false
			v.freeze = false
			v.linear_velocity = v.get_meta("speed")
		if v.global_position.y < -3.0:
			if v == player.vehicle:
				player.leave_vehicle()
			vehicles.erase(v)
			v.queue_free()
			break


## Removes every vehicle, for example before a jump across town.
func clear() -> void:
	player.leave_vehicle()
	for v in vehicles:
		v.queue_free()
	vehicles.clear()
	_welcome = true
	_prompted = ""
	_prompt_wait = 0.0
	_next = maxi(_next - 1, 0)
