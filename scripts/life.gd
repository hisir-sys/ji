class_name SFLife
extends Node3D
## Traffic that drives the real streets and people who walk their pavements, around the player.

const CARS := 34
const PEOPLE := 14
## Low graphics keep fewer cars and people alive around the player.
const LOW_CARS := 18
const LOW_PEOPLE := 8
const CAR_REACH := 240.0
const PERSON_REACH := 85.0
## Traffic within this distance of the player is drawn with the near-detail proxy of its asset car.
const NEAR_DIST := 60.0
const LOW_NEAR_DIST := 36.0

var city: SFCity
var player: SFPlayer
var enabled := true

var _low := false

var _cars: Array = []
var _people: Array = []
var _near_meshes: Array = []      # street model -> MultiMeshInstance3D (near proxy), or null
var _far_meshes: Array = []       # street model -> MultiMeshInstance3D (far proxy), or null
var _boxes: Array = []            # street model -> BoxShape3D for collisions
var _rng := RandomNumberGenerator.new()
var _streets: Array = []
var _ends := {}            # rounded end point -> [[street, direction], ...]
var _refresh := 0.0
var _next_look := 1


func setup(city_: SFCity, player_: SFPlayer) -> void:
	city = city_
	player = player_
	_rng.seed = 2024
	# AI traffic uses the same real asset cars as the parked ones, drawn with decimated proxies:
	# one MultiMesh per street model and detail level, each holding every traffic car at most once.
	for model in SFVehicleSpecs.STREET.size():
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
			mm.instance_count = CARS
			mm.visible_instance_count = 0
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.custom_aabb = AABB(Vector3(-20000, -100, -20000), Vector3(40000, 1000, 40000))
			if far:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			pair.append(node)
		_near_meshes.append(pair[0])
		_far_meshes.append(pair[1])
		var box := BoxShape3D.new()
		box.size = SFCarProxies.collision_box(model)
		_boxes.append(box)


func set_quality(value: String) -> void:
	_low = value == "low"


func _car_target() -> int:
	return LOW_CARS if _low else CARS


func _people_target() -> int:
	return LOW_PEOPLE if _low else PEOPLE


static func _key(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.z))


func _gather() -> void:
	_streets = city.streets_near(player.global_position)
	_ends.clear()
	for street in _streets:
		var pts: PackedVector3Array = street[1]
		for pair in [[pts[0], 1], [pts[-1], -1]]:
			var k := _key(pair[0])
			if not _ends.has(k):
				_ends[k] = []
			_ends[k].append([street, pair[1]])


## A new traveller on a random street between `near` and `far` metres from the player, or {}.
func _place(near: float, far: float, walking: bool) -> Dictionary:
	if _streets.is_empty():
		return {}
	var here := player.global_position
	for attempt in 12:
		var street: Array = _streets[_rng.randi() % _streets.size()]
		if not _usable(street, walking):
			continue
		var pts: PackedVector3Array = street[1]
		var i := _rng.randi() % (pts.size() - 1)
		var p := pts[i].lerp(pts[i + 1], _rng.randf())
		var d := Vector2(p.x - here.x, p.z - here.z).length()
		if d < near or d > far:
			continue
		var along := 1 if street[3] and not walking else (1 if _rng.randf() < 0.5 else -1)
		var agent := {"street": street, "dir": along, "seg": i, "s": pts[i].distance_to(p)}
		if walking:
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			if int(street[6]) & (2 if side > 0.0 else 1):
				side = -side
			agent.side = side
		else:
			var lanes_half: float = float(street[2]) * 0.25
			agent.lane = clampf(lanes_half, 1.5, 3.2)
		agent.pos = _position(agent, walking)
		return agent
	return {}


func _usable(street: Array, walking: bool) -> bool:
	var kind: String = street[4]
	if walking:
		return not street[7] and float(street[5]) > 1.2 and int(street[6]) != 3
	return kind != "service" and float(street[2]) >= 5.0


func _position(agent: Dictionary, walking: bool) -> Vector3:
	var pts: PackedVector3Array = agent.street[1]
	var i: int = agent.seg
	var a := pts[i]
	var b := pts[i + 1]
	var run := maxf(a.distance_to(b), 0.01)
	var p := a.lerp(b, clampf(agent.s / run, 0.0, 1.0))
	var forward := (b - a) * float(agent.dir)
	agent.forward = forward.normalized()
	var right := Vector3(-(b.z - a.z), 0.0, b.x - a.x).normalized()
	if walking:
		# pavements belong to the street, whichever way the person is heading
		var offset: float = float(agent.street[2]) * 0.5 + float(agent.street[5]) * 0.55
		return p + right * (offset * float(agent.side)) + Vector3(0, 0.23, 0)
	return p + right * (float(agent.lane) * float(agent.dir)) + Vector3(0, 0.07, 0)


## Moves `metres` along the street, turning into a connected one at the end. False at a dead end.
func _advance(agent: Dictionary, metres: float, walking: bool) -> bool:
	var pts: PackedVector3Array = agent.street[1]
	var i: int = agent.seg
	agent.s += metres * float(agent.dir)
	var run := pts[i].distance_to(pts[i + 1])
	if agent.dir > 0 and agent.s > run:
		if i + 2 < pts.size():
			agent.seg = i + 1
			agent.s -= run
		else:
			return _turn_corner(agent, pts[-1], walking)
	elif agent.dir < 0 and agent.s < 0.0:
		if i > 0:
			agent.seg = i - 1
			agent.s += pts[i - 1].distance_to(pts[i])
		else:
			return _turn_corner(agent, pts[0], walking)
	return true


func _turn_corner(agent: Dictionary, at: Vector3, walking: bool) -> bool:
	var heading: Vector3 = agent.forward
	var choices: Array = []
	for option in _ends.get(_key(at), []):
		var street: Array = option[0]
		var along: int = option[1]
		if street == agent.street or not _usable(street, walking) or (street[3] and along < 0 and not walking):
			continue
		var pts: PackedVector3Array = street[1]
		var out := (pts[1] - pts[0]) if along > 0 else (pts[-2] - pts[-1])
		var straight := out.normalized().dot(heading)
		if straight > (0.85 if walking else -0.4):
			choices.append([street, along, straight])
	if choices.is_empty():
		if walking:
			# turn round at the corner instead of crossing
			agent.dir = -agent.dir
			return true
		return false
	choices.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	var pick: Array = choices[0] if _rng.randf() < 0.65 else choices[_rng.randi() % choices.size()]
	var old_right: float = float(agent.get("side", 1.0)) * float(agent.dir)
	agent.street = pick[0]
	agent.dir = pick[1]
	var points: PackedVector3Array = pick[0][1]
	agent.seg = 0 if pick[1] > 0 else points.size() - 2
	agent.s = 0.0 if pick[1] > 0 else points[-2].distance_to(points[-1])
	if walking:
		agent.side = old_right * float(agent.dir)
	else:
		agent.lane = clampf(float(pick[0][2]) * 0.25, 1.5, 3.2)
	return true


func _process(delta: float) -> void:
	if not city or not enabled:
		return
	delta = minf(delta, 0.1)
	_refresh -= delta
	if _refresh <= 0.0 or _streets.is_empty():
		_refresh = 1.5
		_gather()
	_drive(delta)
	_walk(delta)


func _drive(delta: float) -> void:
	var here := player.global_position
	var target_cars := _car_target()
	while _cars.size() < target_cars:
		# fill the whole area at first, afterwards only out of sight
		var car := _place(8.0 if _cars.size() < target_cars / 2 and _next_look == 1 else 90.0, CAR_REACH, false)
		if car.is_empty():
			break
		car.cruise = _rng.randf_range(7.0, 12.5)
		car.speed = car.cruise
		# mostly Cobra, Z28, Jaguar Mk2, R8 and Supra - the same real asset cars parked on the kerbs
		var model := SFVehicleSpecs.street_pick(_rng.randf())
		car.model = model
		car.colour = SFVehicleSpecs.street_colour(model, _rng.randf())
		car.yaw = atan2(car.forward.x, car.forward.z)
		_cars.append(car)
	var models := SFVehicleSpecs.STREET.size()
	var counts_near := PackedInt32Array()
	var counts_far := PackedInt32Array()
	counts_near.resize(models)
	counts_far.resize(models)
	var near_d := LOW_NEAR_DIST if _low else NEAR_DIST
	var near_d2 := near_d * near_d
	var keep: Array = []
	for car in _cars:
		var forward: Vector3 = car.forward
		var clear := 1e9
		for other in _cars:
			if other == car:
				continue
			var to: Vector3 = other.pos - car.pos
			var ahead := to.dot(forward)
			if ahead > 0.0 and ahead < clear and absf(to.x * forward.z - to.z * forward.x) < 2.0 and other.forward.dot(forward) > 0.3:
				clear = ahead
		var to_player: Vector3 = here - car.pos
		var ahead_player := to_player.dot(forward)
		if ahead_player > 0.0 and ahead_player < clear and absf(to_player.x * forward.z - to_player.z * forward.x) < 1.8 \
				and absf(to_player.y) < 2.5:
			clear = ahead_player
		var target: float = car.cruise * clampf((clear - 6.0) / 10.0, 0.0, 1.0)
		car.speed = move_toward(car.speed, target, (14.0 if target < car.speed else 3.0) * delta)
		if not _advance(car, car.speed * delta, false):
			_drop_body(car)
			continue
		var goal := _position(car, false)
		# ease round corners instead of jumping
		car.pos = car.pos.lerp(goal, 1.0 - exp(-9.0 * delta)) if car.pos.distance_to(goal) < 14.0 else goal
		if Vector2(car.pos.x - here.x, car.pos.z - here.z).length() > CAR_REACH + 30.0:
			_drop_body(car)
			continue
		keep.append(car)
		car.yaw = lerp_angle(car.yaw, atan2(car.forward.x, car.forward.z), 1.0 - exp(-7.0 * delta))
		var pitch: float = -asin(clampf(car.forward.y, -0.5, 0.5))
		var model: int = car.model
		var at := Transform3D(Basis(Vector3.UP, car.yaw) * Basis(Vector3.RIGHT, pitch), car.pos)
		var near: bool = at.origin.distance_squared_to(here) <= near_d2
		var node: MultiMeshInstance3D = _near_meshes[model] if near else _far_meshes[model]
		if node != null:
			var mm := node.multimesh
			var slot := counts_near[model] if near else counts_far[model]
			mm.set_instance_transform(slot, at)
			mm.set_instance_color(slot, car.colour)
			if near:
				counts_near[model] = slot + 1
			else:
				counts_far[model] = slot + 1
		_solid(car, at, here)
	_cars = keep
	if _cars.size() > target_cars / 2:
		_next_look = 0
	for model in models:
		var near_node: MultiMeshInstance3D = _near_meshes[model]
		if near_node != null:
			near_node.multimesh.visible_instance_count = counts_near[model]
		var far_node: MultiMeshInstance3D = _far_meshes[model]
		if far_node != null:
			far_node.multimesh.visible_instance_count = counts_far[model]


func _walk(delta: float) -> void:
	var here := player.global_position
	var cam := get_viewport().get_camera_3d()
	if _people.size() < _people_target():
		var person := _place(6.0, PERSON_REACH, true)
		if not person.is_empty():
			var body := SFHuman.new()
			add_child(body)
			var look := 1 + _rng.randi() % (SFHuman.COUNT - 1)
			body.setup(look)
			person.body = body
			person.speed = _rng.randf_range(1.1, 1.6)
			_people.append(person)
	var keep: Array = []
	for person in _people:
		var body: SFHuman = person.body
		var close: bool = person.pos.distance_to(here) < 1.0
		var alive := _advance(person, 0.0 if close else person.speed * delta, true)
		var goal := _position(person, true)
		person.pos = person.pos.lerp(goal, 1.0 - exp(-7.0 * delta)) if person.pos.distance_to(goal) < 9.0 else goal
		if not alive or Vector2(person.pos.x - here.x, person.pos.z - here.z).length() > PERSON_REACH + 15.0:
			body.queue_free()
			continue
		keep.append(person)
		body.position = person.pos
		body.rotation.y = lerp_angle(body.rotation.y, atan2(person.forward.x, person.forward.z), 1.0 - exp(-6.0 * delta))
		# Frustum culling for pedestrians: anyone well outside the camera view stops animating its
		# skeleton (the expensive part) and is hidden until it re-enters the view or comes close.
		var at: Vector3 = person.pos
		var in_view: bool = close or cam == null or at.distance_to(here) < 14.0 \
				or cam.is_position_in_frustum(at + Vector3(0, 0.95, 0))
		body.visible = in_view
		if in_view:
			body.animate(delta, 0.0 if close else person.speed)
	_people = keep


## Only the cars near the player need to be solid.
func _solid(car: Dictionary, at: Transform3D, here: Vector3) -> void:
	if car.pos.distance_to(here) > 40.0:
		_drop_body(car)
		return
	if not car.has("body"):
		var model: int = car.model
		var body := StaticBody3D.new()
		body.collision_layer = 4
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = _boxes[model]
		shape.position = SFCarProxies.aabb_centre(model)
		body.add_child(shape)
		add_child(body)
		car.body = body
	car.body.global_transform = at


func _drop_body(car: Dictionary) -> void:
	if car.has("body"):
		var body: StaticBody3D = car.body
		body.collision_layer = 0
		body.queue_free()
		car.erase("body")


## Nearest moving traffic car within `reach` of `pos`, or {} when there is none.
func nearest_car(pos: Vector3, reach: float) -> Dictionary:
	var best := {}
	var best_d := reach
	for car: Dictionary in _cars:
		var at: Vector3 = car.pos
		if absf(at.y - pos.y) > 2.6:
			continue
		var d := Vector2(at.x - pos.x, at.z - pos.z).length()
		if d < best_d:
			best_d = d
			best = car
	return best


## Takes a car found by [method nearest_car] off the road and describes it so the garage can spawn
## the full drivable SFVehicle of the same asset in its place.
func take_car(car: Dictionary) -> Dictionary:
	_cars.erase(car)
	var colour: Color = car.colour
	var pos: Vector3 = car.pos
	var yaw: float = car.yaw
	var speed: float = car.speed
	var model: int = car.model
	_drop_body(car)
	var entry: Dictionary = SFVehicleSpecs.STREET[model]
	var title: String = entry.title
	return {"model": model, "title": title, "colour": colour, "pos": pos, "yaw": yaw, "speed": speed}


## True when a traffic car is within `radius` of `spot`, so brought cars can avoid it.
func is_occupied(spot: Vector3, radius: float) -> bool:
	for car: Dictionary in _cars:
		var at: Vector3 = car.pos
		if absf(at.y - spot.y) < 2.5 and Vector2(at.x - spot.x, at.z - spot.z).length() < radius:
			return true
	return false


## Forget everyone, for example after a jump across town.
func clear() -> void:
	for person in _people:
		person.body.queue_free()
	_people.clear()
	for car: Dictionary in _cars:
		_drop_body(car)
	_cars.clear()
	_streets.clear()
	_next_look = 1
	for node: MultiMeshInstance3D in _near_meshes:
		if node != null:
			node.multimesh.visible_instance_count = 0
	for node: MultiMeshInstance3D in _far_meshes:
		if node != null:
			node.multimesh.visible_instance_count = 0
