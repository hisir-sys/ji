class_name SFMapView
extends Control
## The whole-city map (click to travel, wheel to zoom, drag to pan) or, when `mini` is on, the corner map.

signal picked(x: float, z: float)

var city: SFCity
var player: SFPlayer
var mini := false
var gps: SFGps

var texture: Texture2D
var _zoom := 1.0
var _centre := Vector2(0.5, 0.45)
var _pressed_at := Vector2.ZERO
var _dragging := false
var _moved := false


func _ready() -> void:
	texture = load("res://data/citymap.jpg")
	clip_contents = true


func _extent() -> Vector2:
	var d := city.data
	return Vector2(d.tc * d.tile + d.cell, d.tr * d.tile + d.cell)


## Screen rectangle that the whole texture occupies right now.
func _map_rect() -> Rect2:
	var shape := texture.get_size()
	if mini:
		var span := 700.0 if not player.flying else 2200.0      # metres across the corner map
		var scale := size.x / span
		var full := _extent() * scale
		var here := Vector2(player.global_position.x - city.data.x0, player.global_position.z - city.data.z0) * scale
		return Rect2(size * 0.5 - here, full)
	var fit := minf(size.x / shape.x, size.y / shape.y) * _zoom
	return Rect2(size * 0.5 - _centre * shape * fit, shape * fit)


func _to_screen(x: float, z: float) -> Vector2:
	var r := _map_rect()
	return r.position + Vector2(x - city.data.x0, z - city.data.z0) / _extent() * r.size


const MAP_GOLD := Color(0.98, 0.82, 0.28)
const MAP_INK := Color(0.025, 0.04, 0.05)


## GTA-style blip: dark drop ring, white rim, coloured centre, optional white pip for waypoints.
func _blip(at: Vector2, colour: Color, radius: float, pip: bool) -> void:
	draw_circle(at, radius + 2.6, Color(MAP_INK, 0.9))
	draw_circle(at, radius + 1.2, Color.WHITE)
	draw_circle(at, radius, colour)
	if pip:
		draw_circle(at, radius * 0.36, Color.WHITE)


func _draw() -> void:
	if not city or not player:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.085, 0.11, 1.0 if mini else 0.97))
	if not mini:
		# pause-map backdrop: map is drawn over a dimmed world, the screen edges darken towards the bars
		for i in 6:
			var alpha := 0.1 - i * 0.016
			draw_rect(Rect2(Vector2(i * 3.0, i * 3.0), size - Vector2(i * 6.0, i * 6.0)), Color(MAP_INK, alpha), false, 3.0)
	draw_texture_rect(texture, _map_rect(), false)
	var font := ThemeDB.fallback_font
	if not mini:
		var taken: Array[Rect2] = []
		for place in SFPlaces.LIST:
			var w: Vector2 = city.data.latlon_to_world(place.at[0], place.at[1])
			var at: Vector2 = _to_screen(w.x, w.y)
			_blip(at, MAP_GOLD, 4.6, false)
			var place_name: String = str(place.name)
			var extent := font.get_string_size(place_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			for offset: Vector2 in [Vector2(11, 4), Vector2(-extent.x - 11, 4), Vector2(11, -12), Vector2(11, 20), Vector2(-extent.x - 11, -12)]:
				var box := Rect2(at + offset - Vector2(4.0, 12.0), Vector2(extent.x + 8.0, 16.0))
				if box.position.x < 6.0 or box.end.x > size.x - 6.0 or box.position.y < 72.0 or box.end.y > size.y - 70.0:
					continue
				if not taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
					taken.append(box)
					draw_rect(box, Color(MAP_INK, 0.76))
					draw_string(font, at + offset, place_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.96, 0.94))
					break
		# top and bottom bars
		draw_rect(Rect2(0.0, 0.0, size.x, 62.0), Color(MAP_INK, 0.86))
		draw_rect(Rect2(0.0, size.y - 58.0, size.x, 58.0), Color(MAP_INK, 0.9))
		draw_line(Vector2(0.0, 62.0), Vector2(size.x, 62.0), Color(1, 1, 1, 0.1), 1.0)
		draw_line(Vector2(0.0, size.y - 58.0), Vector2(size.x, size.y - 58.0), Color(1, 1, 1, 0.1), 1.0)
		draw_string(font, Vector2(28.0, 41.0), "SAN FRANCISCO", HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color(0.97, 0.96, 0.92))
		draw_string(font, Vector2(250.0, 41.0), "CITY MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, MAP_GOLD)
		draw_rect(Rect2(28.0, 50.0, 300.0, 3.0), Color(MAP_GOLD, 0.85))
		draw_rect(Rect2(328.0, 50.0, 6.0, 3.0), Color(MAP_GOLD, 0.85))
		var hint := "Left-click to travel    -    Right-click to set GPS    -    Wheel to zoom    -    Drag to pan    -    M to close"
		var hint_size := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		draw_string(font, Vector2((size.x - hint_size.x) * 0.5, size.y - 24.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.9, 0.92, 0.94, 0.92))
		# legend plate, top right
		var lx := size.x - 238.0
		var plate := Rect2(lx, 78.0, 214.0, 106.0)
		draw_rect(plate, Color(MAP_INK, 0.84))
		draw_rect(Rect2(plate.position, Vector2(3.0, plate.size.y)), MAP_GOLD)
		draw_rect(plate, Color(1, 1, 1, 0.09), false, 1.0)
		draw_string(font, Vector2(lx + 16.0, 100.0), "LEGEND", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MAP_GOLD)
		_blip(Vector2(lx + 26.0, 121.0), MAP_GOLD, 4.6, false)
		draw_string(font, Vector2(lx + 44.0, 126.0), "Places to visit", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.95, 0.93))
		_blip(Vector2(lx + 26.0, 146.0), SFRadar.ROUTE, 4.6, true)
		draw_string(font, Vector2(lx + 44.0, 151.0), "GPS waypoint", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.95, 0.93))
		_blip(Vector2(lx + 26.0, 171.0), Color.WHITE, 4.2, false)
		draw_string(font, Vector2(lx + 44.0, 176.0), "Your position", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.95, 0.95, 0.93))

	if gps and gps.route.size() > 1:
		var line := PackedVector2Array()
		for p in gps.route:
			line.append(_to_screen(p.x, p.y))
		if not mini:
			draw_polyline(line, Color(MAP_INK, 0.88), 8.0, true)
			draw_polyline(line, Color.WHITE, 5.6, true)
		draw_polyline(line, SFRadar.ROUTE, 4.0, true)
		var dest := _to_screen(gps.destination.x, gps.destination.y)
		if mini:
			draw_circle(dest, 7.0, SFRadar.ROUTE)
		else:
			_blip(dest, SFRadar.ROUTE, 7.0, true)

	var yaw := player.view_yaw()
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var side := ahead.orthogonal()
	var c := _to_screen(player.global_position.x, player.global_position.z)
	var arrow := PackedVector2Array([c + ahead * 11.0, c - ahead * 7.0 + side * 7.0, c - ahead * 3.0, c - ahead * 7.0 - side * 7.0])
	if mini:
		draw_colored_polygon(arrow, Color(1.0, 0.3, 0.2))
		arrow.append(arrow[0])
		draw_polyline(arrow, Color.WHITE, 1.5, true)
	else:
		var core := PackedVector2Array([c + ahead * 7.6, c - ahead * 4.6 + side * 4.6, c - ahead * 1.8, c - ahead * 4.6 - side * 4.6])
		draw_colored_polygon(arrow, MAP_INK)
		draw_colored_polygon(core, Color.WHITE)
		arrow.append(arrow[0])
		draw_polyline(arrow, MAP_INK, 2.5, true)
	if mini:
		draw_string_outline(font, Vector2(size.x / 2.0 - 5.0, 16.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color.BLACK)
		draw_string(font, Vector2(size.x / 2.0 - 5.0, 16.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5), false, 2.0)


func _gui_input(event: InputEvent) -> void:
	if mini or not city:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and gps:
			var r := _map_rect()
			var f: Vector2 = (event.position - r.position) / r.size
			if Rect2(0, 0, 1, 1).has_point(f):
				var w := f * _extent()
				gps.set_destination(Vector2(city.data.x0 + w.x, city.data.z0 + w.y), "Waypoint")
				queue_redraw()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressed_at = event.position
				_dragging = true
				_moved = false
			else:
				_dragging = false
				if not _moved:
					var r := _map_rect()
					var f: Vector2 = (event.position - r.position) / r.size
					if Rect2(0, 0, 1, 1).has_point(f):
						var w := f * _extent()
						picked.emit(city.data.x0 + w.x, city.data.z0 + w.y)
		elif event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var r := _map_rect()
			var under: Vector2 = (event.position - r.position) / r.size
			_zoom = clampf(_zoom * (1.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 1.0, 8.0)
			# keep the point under the mouse where it is
			var after := _map_rect()
			_centre = under - (event.position - size * 0.5) / after.size
			queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if event.position.distance_to(_pressed_at) > 6.0:
			_moved = true
		if _moved:
			_centre -= event.relative / _map_rect().size
			queue_redraw()
