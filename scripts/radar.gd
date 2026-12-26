class_name SFRadar
extends Control
## The corner map: a light street plan in a rectangle that turns with the camera, with the GPS route in pink.

const SIZE := Vector2(250, 146)
const PINK := Color(0.93, 0.18, 0.56)

var city: SFCity
var player: SFPlayer
var gps: SFGps

var _clip := Control.new()
var _base := Control.new()
var _lines := Control.new()
var _frame := Control.new()
var _texture: Texture2D
var _span := 130.0          # metres from the player to the side edge
var _streets: Array = []
var _gather := 0.0
var _gathered_at := Vector3.INF


func _ready() -> void:
	_texture = load("res://data/citymap.jpg")
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in [_clip, _base, _lines, _frame]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.size = SIZE
	_clip.clip_contents = true
	var material_ := ShaderMaterial.new()
	material_.shader = load("res://shaders/radar.gdshader")
	_base.material = material_
	_base.draw.connect(_draw_base)
	_lines.draw.connect(_draw_lines)
	_frame.draw.connect(_draw_frame)
	add_child(_clip)
	_clip.add_child(_base)
	_clip.add_child(_lines)
	add_child(_frame)
	modulate.a = 0.93


func _process(delta: float) -> void:
	if not city or not player or not city.materials:
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var want := 520.0 if player.flying else (210.0 if speed > 6.0 else 150.0)
	_span = lerpf(_span, want, 1.0 - exp(-3.0 * delta))
	_gather -= delta
	if _gather <= 0.0 or player.global_position.distance_to(_gathered_at) > 60.0:
		_gather = 1.0
		_gathered_at = player.global_position
		_streets = city.streets_around(player.global_position, _span * 1.6)
	_base.queue_redraw()
	_lines.queue_redraw()
	_frame.queue_redraw()


## Where the player sits on the map: a little below the middle, so more of what is ahead shows.
func _anchor() -> Vector2:
	return Vector2(SIZE.x * 0.5, SIZE.y * 0.66)


## World metres (x, z) to map pixels, turned so that the view direction points up.
func _transform() -> Transform2D:
	var scale_ := (SIZE.x * 0.5) / _span
	var xf := Transform2D(player.view_yaw(), Vector2.ZERO) * Transform2D(0.0, Vector2.ONE * scale_, 0.0, Vector2.ZERO)
	var here := Vector2(player.global_position.x, player.global_position.z)
	xf.origin = _anchor() - xf.basis_xform(here)
	return xf


func _draw_base() -> void:
	if not city or not player or not city.materials:
		return
	_base.draw_set_transform_matrix(_transform())
	var d := city.data
	var extent := Vector2(d.tc * d.tile + d.cell, d.tr * d.tile + d.cell)
	_base.draw_texture_rect(_texture, Rect2(Vector2(d.x0, d.z0), extent), false)


func _draw_lines() -> void:
	if not city or not player or not city.materials:
		return
	var xf := _transform()
	_lines.draw_set_transform_matrix(xf)
	var px := _span / (SIZE.x * 0.5)        # metres in one map pixel
	for street in _streets:
		_lines.draw_polyline(street[0], Color(0.56, 0.58, 0.62), street[1] + 2.0 * px)
	for street in _streets:
		var colour := Color(1.0, 1.0, 1.0) if not street[2] else Color(0.99, 0.95, 0.84)
		_lines.draw_polyline(street[0], colour, street[1])
		_lines.draw_circle(street[0][0], street[1] * 0.5, colour)
		_lines.draw_circle(street[0][street[0].size() - 1], street[1] * 0.5, colour)
	if gps and gps.route.size() > 1:
		_lines.draw_polyline(gps.route, PINK, 5.0 * px)
		for p in gps.route:
			_lines.draw_circle(p, 2.5 * px, PINK)
	_lines.draw_set_transform_matrix(Transform2D.IDENTITY)

	# destination marker, held at the edge while it is off the map
	if gps and gps.destination != Vector2.INF:
		var at := (xf * gps.destination).clamp(Vector2(9, 9), SIZE - Vector2(9, 9))
		_lines.draw_circle(at, 7.0, Color(0.06, 0.06, 0.07))
		_lines.draw_circle(at, 4.5, PINK)

	var c := _anchor()
	var turn: float = player.view_yaw() - player.avatar.rotation.y
	var ahead := Vector2(0.0, -1.0).rotated(turn)
	var side := ahead.orthogonal()
	_lines.draw_circle(c, 9.0, Color(0.07, 0.07, 0.08))
	_lines.draw_colored_polygon(PackedVector2Array([c + ahead * 7.0, c - ahead * 4.5 + side * 4.5, c - ahead * 2.0,
			c - ahead * 4.5 - side * 4.5]), Color.WHITE)


func _draw_frame() -> void:
	if not city or not player:
		return
	_frame.draw_rect(Rect2(Vector2.ZERO, SIZE), Color(1, 1, 1, 0.55), false, 1.5)
	var font := ThemeDB.fallback_font
	# north, on the rim in its true direction
	var north := Vector2(0.0, -1.0).rotated(player.view_yaw())
	var at := (_anchor() + north * 400.0).clamp(Vector2(9, 9), SIZE - Vector2(9, 9))
	_frame.draw_circle(at, 8.0, Color(0.06, 0.06, 0.07))
	_frame.draw_string(font, at + Vector2(-4.0, 4.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	if gps and gps.destination != Vector2.INF and gps.route.size() > 1:
		var text := "%.1f mi" % (gps.length / 1609.34) if gps.length > 160.0 else "%d ft" % (gps.length * 3.281)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_frame.draw_rect(Rect2(5, 5, width + 10, 17), Color(0.06, 0.06, 0.07, 0.82))
		_frame.draw_string(font, Vector2(10, 18), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
