class_name SFMirror
extends CanvasLayer
## A live rear-view mirror at the top of the screen while driving: a second camera that looks backwards.

var city: SFCity
var player: SFPlayer
var hud: SFHud
var enabled := true

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _frame := ColorRect.new()
var _tick := 0


func setup(city_: SFCity, player_: SFPlayer, hud_: SFHud) -> void:
	city = city_
	player = player_
	hud = hud_
	_view.size = Vector2i(370, 96)
	add_child(_view)
	_camera.fov = 38.0
	_camera.far = 350.0
	_view.add_child(_camera)
	_camera.current = true
	_frame.color = Color(0.02, 0.02, 0.02)
	_frame.anchor_left = 0.5
	_frame.anchor_right = 0.5
	_frame.offset_left = -188.0
	_frame.offset_right = 188.0
	_frame.offset_top = 6.0
	_frame.offset_bottom = 108.0
	add_child(_frame)
	var picture := TextureRect.new()
	picture.texture = _view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.flip_h = true   # a mirror swaps left and right
	picture.position = Vector2(3, 3)
	picture.size = Vector2(370, 96)
	_frame.add_child(picture)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("car_mirror"):
		enabled = not enabled


func _process(_delta: float) -> void:
	var v: SFVehicle = player.vehicle
	var on := enabled and v != null and city.quality != "low" and not hud.map_open()
	_frame.visible = on
	# drawing the city a second time is costly, so the mirror refreshes every third frame
	_tick += 1
	if not on:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	elif _tick % 3 == 0:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	if on:
		# the car faces +Z and a camera looks along -Z, so the car's own basis looks backwards
		var at := Vector3(0, 1.15, -float(v.spec.length) * 0.5 - 0.2)
		_camera.global_transform = v.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, at)
