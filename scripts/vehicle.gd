class_name SFVehicle
extends RigidBody3D
## A drivable car or bike: ray-cast suspension and tyres with a grip circle, so it rolls, slides and drifts.
## The vehicle faces +Z and its origin is at road level.

const UP_TRAVEL := 0.25
const DROOP := 0.12

var spec: Dictionary
var title := ""
var bike := false
var driven := false
var drifting := false
var frozen_for_streaming := false

var _wheels: Array = []        # {pos, front, node, spin, grounded, contact, slide}
var _steer := 0.0
var _body: Node3D              # visual root, leans on bikes
var _smoke: Array[CPUParticles3D] = []
var _engine: AudioStreamPlayer3D
var _rider: SFHuman
var _crank := 0.0
var _phase := 0.0
var _revs := 0.0
var skids: SFSkids
var doors_open := false

var _doors: Array = []
var _door_tweens := {}
var _brake_lamps: Array[StandardMaterial3D] = []


func half_width() -> float:
	return 0.45 if bike else float(spec.half)


func heading() -> float:
	var f := global_transform.basis.z
	return atan2(f.x, f.z)


func forward_speed() -> float:
	return linear_velocity.dot(global_transform.basis.z)


func setup(spec_: Dictionary, body_mesh: Node3D, wheel_nodes: Array) -> void:
	spec = spec_
	title = spec.title
	bike = spec.has("bike")
	mass = spec.mass
	continuous_cd = true
	collision_mask = 1 | 4   # layer 3 is moving traffic
	can_sleep = true
	var long: float = spec.length
	var width := 0.5 if bike else float(spec.half) * 2.0
	var height: float = 0.9 if bike else float(spec.get("height", 1.35)) - 0.38
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, height, long * (0.8 if bike else 0.96))
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.38 + height * 0.5
	add_child(cs)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.5, 0)
	# inertia of a solid box, a little heavier in yaw than the collision shape alone would give
	inertia = Vector3(long * long + 1.4, long * long + width * width, width * width + 1.4) * mass / 12.0
	angular_damp = 0.4

	_body = Node3D.new()
	add_child(_body)
	_body.add_child(body_mesh)
	_doors = body_mesh.find_children("Door_*", "Node3D", true, false)
	_find_brake_lamps(body_mesh)
	for w in wheel_nodes:
		_body.add_child(w.node)
		w.node.position = w.pos
		w.spin = 0.0
		w.grounded = false
		w.slide = false
		_wheels.append(w)
		if not w.front:
			var smoke := _make_smoke()
			smoke.position = Vector3(w.pos.x, 0.15, w.pos.z)
			add_child(smoke)
			_smoke.append(smoke)

	_engine = AudioStreamPlayer3D.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050.0
	stream.buffer_length = 0.12
	_engine.stream = stream
	_engine.volume_db = -10.0
	_engine.unit_size = 8.0
	add_child(_engine)


func _make_smoke() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.7)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	fade.gradient = g
	mat.albedo_texture = fade
	quad.material = mat
	p.mesh = quad
	p.emitting = false
	p.amount = 40
	p.lifetime = 1.3
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 40.0
	p.gravity = Vector3(0, 0.7, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.6
	p.scale_amount_min = 0.7
	p.scale_amount_max = 2.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.8, 0.8, 0.82, 0.4))
	ramp.set_color(1, Color(0.8, 0.8, 0.82, 0.0))
	p.color_ramp = ramp
	return p


func _physics_process(delta: float) -> void:
	if freeze:
		return
	var throttle := 0.0
	var turn := 0.0
	var hand := not driven
	if driven:
		throttle = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
		turn = Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
		hand = Input.is_action_pressed("jump")
		sleeping = false

	var basis_ := global_transform.basis
	var speed := forward_speed()
	# less lock the faster you go, so keys do not spin the car at motorway speed
	# about as much lock as the tyres can use at this speed, so keys do not spin the car
	var lock: float = minf(0.62, atan(float(spec.grip) * 9.8 * float(spec.axle) * 2.0 / maxf(speed * speed, 1.0)) * (1.0 if bike else 1.25))
	var slip := 0.0
	if linear_velocity.length() > 5.0 and speed > 0.0:
		var flat := linear_velocity.slide(basis_.y).normalized()
		slip = basis_.z.signed_angle_to(flat, basis_.y)
	drifting = absf(slip) > 0.2
	# a drift coupe keeps sliding for as long as you stay on the power
	var holding: bool = drifting and throttle > 0.5 and turn != 0.0 and spec.get("drifter", false)
	# some automatic counter steer keeps a slide catchable on a keyboard
	var wanted := clampf(turn * lock + slip * (0.55 if drifting else 0.0), -0.62, 0.62)
	_steer = move_toward(_steer, wanted, 3.0 * delta)

	var space := get_world_3d().direct_space_state
	var com := global_position + basis_ * center_of_mass
	var per_wheel := mass / _wheels.size()
	var spring := per_wheel * 9.8 / DROOP
	var damper := 1.3 * sqrt(spring * per_wheel)
	var braking := throttle < 0.0 and speed > 1.0 or throttle > 0.0 and speed < -1.0
	for w in _wheels:
		var top: Vector3 = global_transform * Vector3(w.pos.x, w.pos.y + UP_TRAVEL, w.pos.z)
		var reach: float = spec.wheel + UP_TRAVEL + DROOP
		var query := PhysicsRayQueryParameters3D.create(top, top - basis_.y * reach)
		query.collision_mask = 1
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		w.grounded = not hit.is_empty()
		w.slide = false
		if not w.grounded:
			w.node.position.y = w.pos.y - DROOP
			continue
		var compress: float = reach - top.distance_to(hit.position)
		w.node.position.y = w.pos.y + clampf(compress - DROOP, -DROOP, UP_TRAVEL * 0.6)
		var normal: Vector3 = hit.normal
		var arm_: Vector3 = hit.position - global_position
		var v := linear_velocity + angular_velocity.cross(hit.position - com)
		var load_ := maxf(spring * compress - damper * v.dot(normal), 0.0)
		apply_force(normal * load_, arm_)
		w.contact = hit.position

		var dir := basis_.z
		if w.front:
			dir = dir.rotated(basis_.y, _steer)
		dir = dir.slide(normal).normalized()
		var side := normal.cross(dir).normalized()
		var v_long := v.dot(dir)
		var v_side := v.dot(side)

		var drive := 0.0
		var rear_drive: bool = bike or spec.get("drive", "rear") == "rear"
		var driven_wheel: bool = not w.front if rear_drive else true
		var drive_count := _wheels.size() / 2 if rear_drive else _wheels.size()
		if braking:
			drive = -signf(speed) * mass * 9.0 / _wheels.size()
		elif driven_wheel and throttle != 0.0:
			var top_speed: float = spec.top_speed if throttle > 0.0 else 9.0
			var fade := clampf(1.0 - pow(absf(speed) / top_speed, 2.0), 0.0, 1.0)
			drive = throttle * mass * float(spec.accel) / drive_count * fade
		if hand and not w.front:
			drive = clampf(-v_long * per_wheel / delta * 0.5, -load_ * 0.7, load_ * 0.7)
		# foot off the pedals and nearly stopped: hold, so it does not creep down the hills
		if driven and throttle == 0.0 and linear_velocity.length() < 1.2:
			drive = clampf(-v_long * per_wheel / delta * 0.3, -load_, load_)
		if not driven and w.front:
			drive = clampf(-v_long * per_wheel / delta * 0.5, -load_, load_)

		var mu: float = spec.grip
		if not w.front:
			mu *= 1.06
			if hand and driven:
				mu *= 0.5
			elif holding:
				mu *= 0.7
		var limit := mu * load_
		var lateral := -v_side * per_wheel * 9.0
		# tyres give more along the car than across it, which also covers weight moving back under power
		var total := Vector2(drive / 1.5, lateral)
		if total.length() > limit:
			w.slide = absf(v_side) > 1.5 or hand and absf(v_long) > 4.0
			# wheelspin takes some, but never all, of the sideways grip
			# bikes have traction control: cornering comes first
			var most := limit * (1.0 if bike else 1.25)
			drive = clampf(drive, -most, most)
			var left := sqrt(maxf(limit * limit - pow(drive / 1.5, 2.0), 0.0))
			lateral = clampf(lateral, -left, left)
		# tyre forces act near the height of the weight, which keeps cars from rolling over
		var at := arm_ + basis_.y * (0.5 if bike else 0.32)
		apply_force(dir * drive + side * lateral, at)

	apply_central_force(-linear_velocity * linear_velocity.length() * 0.0004 * mass)
	if bike:
		_balance(basis_)
	if drifting and driven:
		apply_torque(basis_.y * -angular_velocity.dot(basis_.y) * inertia.y * 0.9)
		# past about 45 degrees, pull the nose back towards where the car is going: no spin-outs
		var over := absf(slip) - 0.75
		if over > 0.0:
			apply_torque(basis_.y * signf(slip) * minf(over, 0.8) * inertia.y * 14.0)


func _balance(basis_: Basis) -> void:
	# a rider holds the bike up; the lean you see is added to the picture only
	var roll := asin(clampf(basis_.x.y, -1.0, 1.0))
	var rate := angular_velocity.dot(basis_.z)
	apply_torque(basis_.z * (-roll * 60.0 - rate * 12.0) * inertia.z)


func flip_upright() -> void:
	var yaw := heading()
	global_transform = Transform3D(Basis(Vector3.UP, yaw), global_position + Vector3(0, 0.8, 0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


func _process(delta: float) -> void:
	if not spec:
		return
	_seat_rider()
	var speed := forward_speed()
	if spec.has("crank"):
		_pedal(speed, delta)
	for w in _wheels:
		var locked: bool = not w.front and driven and Input.is_action_pressed("jump")
		if not locked:
			w.spin = fposmod(w.spin + speed / float(spec.wheel) * delta, TAU)
		w.node.rotation = Vector3(0.0, _steer if w.front else 0.0, 0.0)
		w.node.get_child(0).rotation.x = w.spin
	if bike:
		var lean := clampf(atan(speed * angular_velocity.y / 9.8), -0.75, 0.75) if driven else 0.12
		_body.rotation.z = lerp_angle(_body.rotation.z, -lean, 1.0 - exp(-8.0 * delta))
	var rear: Array = _wheels.filter(func(w: Dictionary) -> bool: return not w.front)
	for i in rear.size():
		var on: bool = rear[i].slide and linear_velocity.length() > 3.0
		_smoke[i].emitting = on
		if skids and on:
			skids.mark(rear[i].contact, linear_velocity)
	_sound(delta, absf(speed))
	if doors_open and absf(speed) > 1.5:
		toggle_doors()
	var braking := driven and (Input.is_action_pressed("move_back") and speed > 1.0 or Input.is_action_pressed("jump"))
	for lamp in _brake_lamps:
		lamp.emission_energy_multiplier = 4.0 if braking else 0.0


## Tail lamps of this one car get their own material, so only it lights up when braking.
func _find_brake_lamps(root: Node) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and (mat.resource_name.begins_with("tail_light") or mat.resource_name in ["rear_lamp", "Back light Glass", "M_Red_Lens"]):
				var own: StandardMaterial3D = mat.duplicate()
				own.emission_enabled = true
				own.emission = Color(1.0, 0.03, 0.02)
				own.emission_energy_multiplier = 0.0
				m.set_surface_override_material(i, own)
				_brake_lamps.append(own)


## Swings one door open (hinged at its front edge) and, unless it is to stay open, shuts it again.
func _swing(door: Node3D, open: bool, shut_again: bool) -> void:
	if _door_tweens.has(door):
		_door_tweens[door].kill()
	var out := -1.0 if str(door.name).ends_with("L") else 1.0
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(door, "rotation:y", deg_to_rad(62.0) * out if open else 0.0, 0.45)
	if open and shut_again:
		tween.tween_interval(0.35)
		tween.tween_property(door, "rotation:y", 0.0, 0.45)
	_door_tweens[door] = tween


## Getting in or out: only the first door on that side ("L" or "R") moves.
func use_door(side: String) -> void:
	for door: Node3D in _doors:
		var n := str(door.name)
		if n.ends_with(side) and not n.ends_with("R" + side):
			_swing(door, true, true)


func toggle_doors() -> void:
	if not doors_open and linear_velocity.length() > 0.8:
		return
	doors_open = not doors_open
	for door: Node3D in _doors:
		_swing(door, doors_open, false)


## Turns the pedals while you push, and keeps the rider's feet on them. Coasting holds them still.
func _pedal(speed: float, delta: float) -> void:
	if driven and speed > 0.3 and Input.is_action_pressed("move_forward"):
		_crank = fposmod(_crank + speed / float(spec.wheel) / 2.4 * delta, TAU)
	var centre: Vector3 = spec.crank
	var feet: Array[Vector3] = []
	for side in 2:
		var a := -_crank + PI * side
		var at := centre + Vector3(0, sin(a), cos(a)) * 0.15
		var pedal: Node3D = _body.find_child("PedalL" if side == 0 else "PedalR", true, false)
		if pedal:
			pedal.position = Vector3(pedal.position.x, at.y, at.z)
		feet.append(Vector3(spec.pose.foot.x * (1.0 if side == 0 else -1.0), at.y + 0.02, at.z))
	if driven and _rider:
		_rider.sit(spec.pose.hip, spec.pose.lean, spec.pose.hand, feet[0], feet[1])


## The player's own character gets on: same face and clothes, posed for this vehicle.
func _seat_rider() -> void:
	if not driven:
		if _rider:
			_rider.visible = false
		return
	if _rider:
		_rider.visible = true
		return
	_rider = SFHuman.new()
	_body.add_child(_rider)
	_rider.setup(0)
	if bike:
		var hold: Dictionary = spec.get("pose", SFBikeMesh.rider(spec.bike, spec.axle))
		_rider.sit(hold.hip, hold.lean, hold.hand, hold.foot)
	else:
		var hip: Vector3 = spec.get("seat", Vector3.ZERO) if spec.has("model") or spec.has("glb") else SFCarMesh.driver_hip(spec.body)
		# sit() mirrors hands and feet about x = 0, so pose in the middle and then move across to the seat
		_rider.sit(Vector3(0, hip.y, hip.z), -0.3, Vector3(0.15, hip.y + 0.32, hip.z + 0.44), Vector3(0.14, hip.y - 0.22, hip.z + 0.62))
		_rider.position.x += hip.x


func _sound(delta: float, speed: float) -> void:
	if not driven or spec.get("pedal", false):   # a bicycle has no engine
		if _engine.playing:
			_engine.stop()
		return
	if not _engine.playing:
		_engine.play()
	var playback := _engine.get_stream_playback() as AudioStreamGeneratorPlayback
	if not playback:
		return
	# five made-up gears
	var band: float = float(spec.top_speed) / 5.0
	var gear := mini(int(speed / band), 4)
	var target := 0.25 + 0.75 * clampf((speed - gear * band) / band, 0.0, 1.0)
	_revs = lerpf(_revs, target, 1.0 - exp(-10.0 * delta))
	var hz := (70.0 if bike else 38.0) + _revs * (170.0 if bike else 95.0)
	for i in playback.get_frames_available():
		_phase = fposmod(_phase + hz / 22050.0, 2.0)
		var s := (fposmod(_phase, 1.0) - 0.5) * 0.35 + sin(_phase * PI) * 0.3 + sin(_phase * PI * 4.0) * 0.12
		playback.push_frame(Vector2(s, s) * 0.5)
