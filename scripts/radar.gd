class_name SFRadar
extends Control
## The GTA V-style corner radar: heading-up street map in a rounded dark frame, blue-violet GPS route,
## destination blip, north badge, distance pill and the health, armor and special bars underneath.

const SIZE := Vector2(280, 170)
const GAP := 6.0
const BARS_H := 27.0
const TOTAL := Vector2(SIZE.x, SIZE.y + GAP + BARS_H)
const RADIUS := 11.0
const FRAME_PAD := 14.0
const FRAME_W := 4.5
const ROUTE := Color(0.42, 0.32, 1.0)
const HEALTH := Color(0.33, 0.78, 0.36)
const ARMOR := Color(0.25, 0.62, 0.96)
const SPECIAL := Color(0.98, 0.80, 0.18)
const SPECIAL_LOW := Color(0.95, 0.42, 0.16)
const DRAIN := 0.075
const REFILL := 0.15
const BAR_PAD_X := 8.0
const BAR_PAD_Y := 4.2
const BAR_H := 4.6
const BAR_GAP := 2.4

var city: SFCity
var player: SFPlayer
var gps: SFGps

var _clip := Control.new()
var _base := Control.new()
var _lines := Control.new()
var _frame := Control.new()
var _overlay := Control.new()
var _bars := Control.new()
var _texture: Texture2D
var _span := 130.0          # metres from the player to the side edge
var _streets: Array = []
var _gather := 0.0
var _gathered_at := Vector3.INF
var _special := 1.0

var _pill_style := StyleBoxFlat.new()
var _strip_style := StyleBoxFlat.new()
var _track_style := StyleBoxFlat.new()
var _health_style := StyleBoxFlat.new()
var _armor_style := StyleBoxFlat.new()
var _special_style := StyleBoxFlat.new()


static func _flat(colour: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.anti_aliasing = true
	return box


func _ready() -> void:
	_texture = load("res://data/citymap.jpg")
	custom_minimum_size = TOTAL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in [_clip, _base, _lines, _frame, _overlay, _bars]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.size = SIZE
	_clip.clip_contents = true
	_base.size = SIZE
	_lines.size = SIZE
	var material_ := ShaderMaterial.new()
	material_.shader = load("res://shaders/radar.gdshader")
	_base.material = material_
	_base.draw.connect(_draw_base)
	_lines.draw.connect(_draw_lines)
	_frame.position = Vector2(-FRAME_PAD, -FRAME_PAD)
	_frame.size = SIZE + Vector2(FRAME_PAD, FRAME_PAD) * 2.0
	var frame_material := ShaderMaterial.new()
	frame_material.shader = load("res://shaders/radar_frame.gdshader")
	frame_material.set_shader_parameter("map_size", SIZE)
	frame_material.set_shader_parameter("pad", FRAME_PAD)
	frame_material.set_shader_parameter("corner_radius", RADIUS)
	frame_material.set_shader_parameter("frame_width", FRAME_W)
	_frame.material = frame_material
	_frame.draw.connect(_draw_frame)
	_overlay.size = SIZE
	_overlay.draw.connect(_draw_overlay)
	_bars.position = Vector2(0.0, SIZE.y + GAP)
	_bars.size = Vector2(SIZE.x, BARS_H)
	_bars.draw.connect(_draw_bars)
	add_child(_clip)
	_clip.add_child(_base)
	_clip.add_child(_lines)
	add_child(_frame)
	add_child(_overlay)
	add_child(_bars)
	_pill_style = _flat(Color(0.03, 0.032, 0.042, 0.84), 10)
	_strip_style = _flat(Color(0.035, 0.038, 0.048, 0.86), 7)
	_strip_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	_strip_style.shadow_size = 5
	_strip_style.shadow_offset = Vector2(0.0, 2.0)
	_track_style = _flat(Color(0.0, 0.0, 0.0, 0.55), 2)
	_health_style = _flat(HEALTH, 2)
	_armor_style = _flat(ARMOR, 2)
	_special_style = _flat(SPECIAL, 2)


func _process(delta: float) -> void:
	if not player:
		return
	# special drains while sprinting on foot and refills the rest of the time
	var fast := player.vehicle == null and not player.flying and player.velocity.length() > 6.0
	_special = maxf(_special - DRAIN * delta, 0.25) if fast else minf(_special + REFILL * delta, 1.0)
	_special_style.bg_color = SPECIAL.lerp(SPECIAL_LOW, clampf((0.4 - _special) / 0.15, 0.0, 1.0))
	_bars.queue_redraw()
	if not city or not city.materials:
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
	_overlay.queue_redraw()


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


## Clamps a map point so it stays at least `margin` pixels inside the rounded map rectangle.
func _clamp_map(p: Vector2, margin: float) -> Vector2:
	var half := SIZE * 0.5 - Vector2(margin, margin)
	var r := maxf(RADIUS - margin, 0.0)
	var inner := half - Vector2(r, r)
	var q := p - SIZE * 0.5
	var core := Vector2(clampf(q.x, -inner.x, inner.x), clampf(q.y, -inner.y, inner.y))
	var off := q - core
	if off.length() > r:
		core += off.normalized() * r
	return core + SIZE * 0.5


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
	var casing := Color(0.21, 0.22, 0.25, 0.92)
	for street in _streets:
		var pts: PackedVector2Array = street[0]
		if pts.size() < 2:
			continue
		var width: float = float(street[1]) * 1.15
		_lines.draw_polyline(pts, casing, width + 2.6 * px, true)
	for road in _streets:
		var path: PackedVector2Array = road[0]
		if path.size() < 2:
			continue
		var width: float = float(road[1]) * 1.15
		var major: bool = road[2]
		var colour := Color(1.0, 0.95, 0.81) if major else Color(1.0, 0.995, 0.97)
		_lines.draw_polyline(path, colour, width, true)
		_lines.draw_circle(path[0], width * 0.5, colour)
		_lines.draw_circle(path[path.size() - 1], width * 0.5, colour)
	if gps and gps.route.size() > 1:
		# thick blue-violet route with a dark casing and round joins, held at a steady pixel width
		var wide := clampf(5.6 * px, 4.8, 6.6)
		var dark := Color(0.11, 0.08, 0.30, 0.95)
		_lines.draw_polyline(gps.route, dark, (wide + 3.4) * px, true)
		for corner in gps.route:
			_lines.draw_circle(corner, (wide * 0.5 + 1.7) * px, dark)
		_lines.draw_polyline(gps.route, ROUTE, wide * px, true)
		for point in gps.route:
			_lines.draw_circle(point, wide * 0.5 * px, ROUTE)
	_lines.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_frame() -> void:
	# the shader paints the shadow, rounded dark border and inner highlight over this white quad
	_frame.draw_rect(Rect2(Vector2.ZERO, _frame.size), Color.WHITE)


func _draw_overlay() -> void:
	if not player:
		return
	var font := ThemeDB.fallback_font
	# destination blip, held inside the rounded map edge while it is off the map
	if gps and gps.destination != Vector2.INF:
		var at := _clamp_map(_transform() * gps.destination, 16.0)
		_overlay.draw_circle(at + Vector2(0.0, 1.2), 8.6, Color(0.0, 0.0, 0.0, 0.45))
		_overlay.draw_circle(at, 8.2, Color(0.04, 0.04, 0.06, 0.96))
		_overlay.draw_circle(at, 6.6, Color.WHITE)
		_overlay.draw_circle(at, 4.4, ROUTE.lightened(0.06))

	# player arrow: bold white arrowhead with a dark outline and drop shadow
	var c := _anchor()
	var turn: float = player.view_yaw() - player.avatar.rotation.y
	var ahead := Vector2(0.0, -1.0).rotated(turn)
	var side := ahead.orthogonal()
	_overlay.draw_colored_polygon(_arrow(c + Vector2(0.8, 1.8), ahead, side, 1.32), Color(0.0, 0.0, 0.0, 0.38))
	_overlay.draw_colored_polygon(_arrow(c, ahead, side, 1.30), Color(0.03, 0.03, 0.045, 0.97))
	_overlay.draw_colored_polygon(_arrow(c, ahead, side, 1.0), Color.WHITE)

	# north badge on the rounded rim, in the true direction of north
	var north := Vector2(0.0, -1.0).rotated(player.view_yaw())
	var badge := _clamp_map(_anchor() + north * 2000.0, FRAME_W + 10.5)
	_overlay.draw_circle(badge + Vector2(0.0, 1.2), 9.6, Color(0.0, 0.0, 0.0, 0.42))
	_overlay.draw_circle(badge, 9.0, Color(0.055, 0.06, 0.075, 0.96))
	_overlay.draw_arc(badge, 8.4, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.22), 1.2, true)
	_draw_centred(font, badge, "N", 13, Color.WHITE)

	# GPS distance readout as a small dark pill in the map's top-left corner
	if gps and gps.destination != Vector2.INF and gps.route.size() > 1:
		var text := "%.1f mi" % (gps.length / 1609.34) if gps.length > 160.0 else "%d ft" % (gps.length * 3.281)
		var fs := 12
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pill := Rect2(11.0, 11.0, tw + 30.0, 21.0)
		_overlay.draw_style_box(_pill_style, pill)
		_overlay.draw_circle(Vector2(pill.position.x + 11.5, pill.position.y + 10.5), 3.2, ROUTE.lightened(0.10))
		var baseline := pill.position.y + pill.size.y * 0.5 + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
		_overlay.draw_string(font, Vector2(pill.position.x + 19.0, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(1.0, 1.0, 1.0, 0.97))


## Arrowhead polygon centred on `c`, pointing along `ahead`; `grow` scales it for the dark outline.
func _arrow(c: Vector2, ahead: Vector2, side: Vector2, grow: float) -> PackedVector2Array:
	var tip := c + ahead * 10.5 * grow
	var left := c + (-ahead * 6.4 + side * 6.2) * grow
	var notch := c - ahead * 2.4 * grow
	var right := c + (-ahead * 6.4 - side * 6.2) * grow
	return PackedVector2Array([tip, left, notch, right])


func _draw_centred(font: Font, at: Vector2, text: String, font_size: int, colour: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var asc := font.get_ascent(font_size)
	var desc := font.get_descent(font_size)
	var pos := Vector2(roundf(at.x - w * 0.5), roundf(at.y + (asc - desc) * 0.5))
	_overlay.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
	_overlay.draw_string(font, pos + Vector2(0.55, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)


func _draw_bars() -> void:
	_bars.draw_style_box(_strip_style, Rect2(0.0, 0.0, SIZE.x, BARS_H))
	var x := BAR_PAD_X
	var w := SIZE.x - x * 2.0
	var step := BAR_H + BAR_GAP
	_draw_bar(Vector2(x, BAR_PAD_Y), w, 1.0, _health_style)
	_draw_bar(Vector2(x, BAR_PAD_Y + step), w, 1.0, _armor_style)
	_draw_bar(Vector2(x, BAR_PAD_Y + step * 2.0), w, _special, _special_style)


func _draw_bar(at: Vector2, width: float, value: float, style: StyleBoxFlat) -> void:
	_bars.draw_style_box(_track_style, Rect2(at.x, at.y, width, BAR_H))
	var filled := maxf(width * clampf(value, 0.0, 1.0), BAR_H)
	_bars.draw_style_box(style, Rect2(at.x, at.y, filled, BAR_H))
	if filled > 10.0:
		_bars.draw_rect(Rect2(at.x + 3.5, at.y + 1.0, filled - 7.0, 1.0), Color(1.0, 1.0, 1.0, 0.18))
