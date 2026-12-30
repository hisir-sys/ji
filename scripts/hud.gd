class_name SFHud
extends CanvasLayer
## Street and district names, GTA V-style corner radar with status bars, city map, loading screen and help.

signal travel_requested(x: float, z: float)

const HELP := """WASD / arrows   move
Shift   run          Space   jump
F   fly (Space up, C down)
V   first / third person     wheel   zoom
M   city map (click: travel, right-click: GPS)
T / Shift+T   next / previous sight
N   day / sunset / night
G   graphics: low / medium / high / ultra
P   rain on / off
E   get in / out of any car   enter / leave shops
B   bring the next car or bike
    W/S throttle and brake   A/D steer
    Space handbrake (drift)   X flip upright
    Q car doors     K rear-view mirror
R   back to Alamo Square     H   hide help
Click the window to look with the mouse, Esc frees it"""

const MARGIN := 24.0
const PLACE_SIZE := 30
const SUB_SIZE := 18
const STATUS_SIZE := 13
const HELP_SIZE := 14
const TOAST_SIZE := 24

var city: SFCity
var sky: SFSky
var player: SFPlayer

var _place := Label.new()
var _sub := Label.new()
var _status := Label.new()
var _toast := Label.new()
var _help := PanelContainer.new()
var _loading := ColorRect.new()
var _loading_text := Label.new()
var _mini := SFRadar.new()
var gps := SFGps.new()
var _big := SFMapView.new()
var _plate := Panel.new()
var _status_plate := Panel.new()
var _toast_time := 0.0
var _slow := 0.0
var _capture_before_map := false


static func _label(label: Label, size: int) -> Label:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func _plate_style(colour: Color, radius: int, skew: float = 0.0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.skew = Vector2(skew, 0.0)
	box.anti_aliasing = true
	return box


func _place_control(c: Control, anchor: Control.LayoutPreset, at: Vector2, size: Vector2) -> void:
	add_child(c)
	c.set_anchors_preset(anchor)
	var a := Vector2(c.anchor_left, c.anchor_top)
	c.offset_left = at.x
	c.offset_top = at.y
	c.offset_right = at.x + size.x
	c.offset_bottom = at.y + size.y


## Keeps the slanted plate behind the street and district names just wide enough for their text.
func _fit_plate() -> void:
	var wide := _place.get_theme_font("font").get_string_size(_place.text, HORIZONTAL_ALIGNMENT_LEFT, -1, PLACE_SIZE).x
	wide = maxf(wide, _sub.get_theme_font("font").get_string_size(_sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_SIZE).x)
	_plate.size = Vector2(clampf(wide + 46.0, 190.0, 640.0), 76.0)


func setup(city_: SFCity, sky_: SFSky, player_: SFPlayer) -> void:
	city = city_
	sky = sky_
	player = player_

	# grain, fringing and vignette over the 3D picture, under the writing
	var film := ColorRect.new()
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/film.gdshader")
	film.material = look
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(film)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# top-left: street and district on a slanted dark plate
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_theme_stylebox_override("panel", _plate_style(Color(0.03, 0.035, 0.045, 0.42), 9, 0.10))
	_place_control(_plate, Control.PRESET_TOP_LEFT, Vector2(MARGIN, 11), Vector2(190, 76))
	_place_control(_label(_place, PLACE_SIZE), Control.PRESET_TOP_LEFT, Vector2(MARGIN + 16.0, 15), Vector2(700, 42))
	_place_control(_label(_sub, SUB_SIZE), Control.PRESET_TOP_LEFT, Vector2(MARGIN + 17.0, 57), Vector2(700, 26))

	# corner radar with its status bars, bottom-left
	_mini.city = city
	_mini.player = player
	_mini.gps = gps
	_place_control(_mini, Control.PRESET_BOTTOM_LEFT, Vector2(MARGIN, -MARGIN - SFRadar.TOTAL.y), SFRadar.TOTAL)

	# top-right: vehicle, coordinates, world and performance info on a soft plate
	_status_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_plate.add_theme_stylebox_override("panel", _plate_style(Color(0.03, 0.035, 0.045, 0.38), 9))
	_place_control(_status_plate, Control.PRESET_TOP_RIGHT, Vector2(-MARGIN - 310.0, 12), Vector2(310, 78))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place_control(_label(_status, STATUS_SIZE), Control.PRESET_TOP_RIGHT, Vector2(-MARGIN - 14.0, 20), Vector2(282, 64))

	var help_text := Label.new()
	help_text.text = HELP
	_help.add_child(_label(help_text, HELP_SIZE))
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var help_style := _plate_style(Color(0.03, 0.035, 0.045, 0.64), 10)
	help_style.content_margin_left = 14.0
	help_style.content_margin_right = 14.0
	help_style.content_margin_top = 10.0
	help_style.content_margin_bottom = 10.0
	_help.add_theme_stylebox_override("panel", help_style)
	_place_control(_help, Control.PRESET_TOP_RIGHT, Vector2(-MARGIN - 424.0, 98), Vector2(424, 344))

	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place_control(_label(_toast, TOAST_SIZE), Control.PRESET_CENTER_TOP, Vector2(-350, 110), Vector2(700, 34))

	_big.city = city
	_big.player = player
	_big.gps = gps
	_big.visible = false
	_big.picked.connect(func(x: float, z: float) -> void:
		toggle_map()
		travel_requested.emit(x, z))
	add_child(_big)
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_loading.color = Color(0.03, 0.05, 0.08)
	add_child(_loading)
	_loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading.visible = false
	_loading_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading.add_child(_label(_loading_text, 26))
	_loading_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_loading(text: String) -> void:
	_loading.visible = text != ""
	_loading_text.text = text


func toast(text: String) -> void:
	_toast.text = text
	_toast_time = 3.0


func toggle_help() -> void:
	_help.visible = not _help.visible


func map_open() -> bool:
	return _big.visible


func toggle_map() -> void:
	_big.visible = not _big.visible
	if _big.visible:
		_capture_before_map = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_big.queue_redraw()
	elif _capture_before_map:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not player:
		return
	gps.update(Vector2(player.global_position.x, player.global_position.z), delta)
	_toast_time = maxf(_toast_time - delta, 0.0)
	_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)
	if _big.visible:
		_big.queue_redraw()
	_slow -= delta
	if _slow > 0.0:
		return
	_slow = 0.25
	var street := city.street_at(player.global_position)
	var district := city.district_at(player.global_position)
	_place.text = street if street != "" else district
	_sub.text = (district + ", San Francisco") if street != "" else "San Francisco"
	_fit_plate()
	var mode := "%s  %d km/h%s" % [player.vehicle.title, roundi(player.vehicle.linear_velocity.length() * 3.6),
			"  DRIFT" if player.vehicle.drifting else ""] if player.vehicle else "Flying" if player.flying else ("Swimming - Space to climb out" if player.swimming else "On foot")
	var at := city.data.world_to_latlon(player.global_position)
	_status.text = "%s\n%.5f N  %.5f W\n%s  -  %s  -  %d fps" % [mode, at.x, -at.y, sky.mode, city.quality,
			Engine.get_frames_per_second()]
