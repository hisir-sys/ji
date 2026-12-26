class_name SFPlayer
extends CharacterBody3D
## Explorer at real-world speeds: walk, run, jump, swim, fly. Swap in your own character if you like.

@export var walk_speed := 4.2
@export var run_speed := 11.0
@export var jump_velocity := 5.0
@export var fly_speed := 45.0
@export var fly_fast_speed := 260.0
@export var swim_speed := 2.6
@export var gravity := 14.0
@export var mouse_sensitivity := 0.0025

var city: SFCity
var flying := false
var swimming := false
var first_person := false
var camera_distance := 3.8
## True while the ground around the player is still being built.
var held := false

var _water_leap := 0.0
var _human: SFHuman

@onready var pivot: Node3D = $CameraPivot
@onready var arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var avatar: Node3D = $Avatar


func _ready() -> void:
	arm.add_excluded_object(get_rid())
	arm.spring_length = camera_distance
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.6
	floor_constant_speed = true
	camera.h_offset = 0.42
	_build_avatar()


func _build_avatar() -> void:
	_human = SFHuman.new()
	avatar.add_child(_human)
	# the body faces +Z, the player walks towards -Z
	_human.rotation.y = PI
	_human.setup(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event.relative * mouse_sensitivity)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_camera_distance(camera_distance - 1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_camera_distance(camera_distance + 1.0)
	elif event.is_action_pressed("fly_toggle"):
		flying = not flying
		velocity = Vector3.ZERO
	elif event.is_action_pressed("camera_toggle"):
		first_person = not first_person
		avatar.visible = not first_person
		arm.spring_length = 0.0 if first_person else camera_distance
		camera.h_offset = 0.0 if first_person else 0.42


func set_camera_distance(value: float) -> void:
	camera_distance = clampf(value, 2.0, 60.0)
	if not first_person:
		arm.spring_length = camera_distance


func view_yaw() -> float:
	return pivot.rotation.y


func teleport(pos: Vector3, yaw: float, pitch := -0.08) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	pivot.rotation = Vector3(pitch, yaw, 0.0)
	avatar.rotation.y = yaw
	_water_leap = 0.0
	reset_physics_interpolation()


func _look(delta_angles: Vector2) -> void:
	pivot.rotation.y = wrapf(pivot.rotation.y - delta_angles.x, -PI, PI)
	pivot.rotation.x = clampf(pivot.rotation.x - delta_angles.y, -1.45, 1.3)


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick != Vector2.ZERO:
		_look(stick * 2.6 * delta)
	if held or not city:
		velocity = Vector3.ZERO
		_human.animate(delta, 0.0)
		return

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw := pivot.rotation.y
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var wish := right * input.x - forward * input.y
	var sprint := Input.is_action_pressed("sprint")

	var ground := city.ground_height(global_position.x, global_position.z)
	_water_leap = maxf(_water_leap - delta, 0.0)
	swimming = not flying and _water_leap <= 0.0 and ground < -0.6 and global_position.y < -0.9

	if flying:
		var view := camera.global_transform.basis
		var direction := view.x * input.x + view.z * input.y
		direction.y += Input.get_action_strength("jump") - Input.get_action_strength("fly_down")
		var speed := fly_fast_speed if sprint else fly_speed
		velocity = velocity.lerp(direction.limit_length(1.0) * speed, 1.0 - exp(-8.0 * delta))
	elif swimming:
		var target := wish * swim_speed * (1.8 if sprint else 1.0)
		velocity.x = move_toward(velocity.x, target.x, 14.0 * delta)
		velocity.z = move_toward(velocity.z, target.z, 14.0 * delta)
		velocity.y = lerpf(velocity.y, (-1.3 - global_position.y) * 3.0, 1.0 - exp(-6.0 * delta))
		if Input.is_action_just_pressed("jump") and global_position.y > -2.2:
			velocity.y = 8.0
			_water_leap = 0.7
	else:
		var target := wish * (run_speed if sprint else walk_speed)
		var grip := 40.0 if is_on_floor() else 8.0
		velocity.x = move_toward(velocity.x, target.x, grip * delta)
		velocity.z = move_toward(velocity.z, target.z, grip * delta)
		if not is_on_floor():
			velocity.y = maxf(velocity.y - gravity * delta, -55.0)
		elif Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity

	move_and_slide()

	if wish.length() > 0.1:
		avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(-wish.x, -wish.z), 1.0 - exp(-12.0 * delta))
	_human.animate(delta, Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0)

	var max_x := city.data.x0 + city.data.tc * city.data.tile
	var max_z := city.data.z0 + city.data.tr * city.data.tile
	global_position.x = clampf(global_position.x, city.data.x0 + 8.0, max_x - 8.0)
	global_position.z = clampf(global_position.z, city.data.z0 + 8.0, max_z - 8.0)
	global_position.y = minf(global_position.y, 1500.0)
	if not flying and not swimming and global_position.y < ground - 3.0 and ground > -0.5:
		# never lose the player under the street
		global_position.y = ground + 0.5
		velocity = Vector3.ZERO
