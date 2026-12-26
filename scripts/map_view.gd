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


func _draw() -> void:
	if not city or not player:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.12, 0.16, 1.0 if mini else 0.96))
	draw_texture_rect(texture, _map_rect(), false)
	var font := ThemeDB.fallback_font
	if not mini:
		var taken: Array[Rect2] = []
		for place in SFPlaces.LIST:
			var w := city.data.latlon_to_world(place.at[0], place.at[1])
			var at := _to_screen(w.x, w.y)
			draw_circle(at, 5.0, Color(1.0, 0.82, 0.25))
			draw_arc(at, 5.0, 0.0, TAU, 16, Color.BLACK, 1.5, true)
			var extent := font.get_string_size(place.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			for offset in [Vector2(9, 4), Vector2(-extent.x - 9, 4), Vector2(9, -11), Vector2(9, 19), Vector2(-extent.x - 9, -11)]:
				var box := Rect2(at + offset - Vector2(0, 11), Vector2(extent.x, 14))
				if not taken.any(func(r: Rect2) -> bool: return r.intersects(box)):
					taken.append(box)
					draw_string_outline(font, at + offset, place.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color.BLACK)
					draw_string(font, at + offset, place.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
					break
		draw_string_outline(font, Vector2(24, 32), "Click to travel  -  right-click to set GPS  -  wheel to zoom  -  drag to pan  -  M to close",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color.BLACK)
		draw_string(font, Vector2(24, 32), "Click to travel  -  right-click to set GPS  -  wheel to zoom  -  drag to pan  -  M to close",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

	if gps and gps.route.size() > 1:
		var line := PackedVector2Array()
		for p in gps.route:
			line.append(_to_screen(p.x, p.y))
		draw_polyline(line, SFRadar.PINK, 4.0, true)
		draw_circle(_to_screen(gps.destination.x, gps.destination.y), 7.0, SFRadar.PINK)

	var yaw := player.view_yaw()
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var side := ahead.orthogonal()
	var c := _to_screen(player.global_position.x, player.global_position.z)
	var arrow := PackedVector2Array([c + ahead * 11.0, c - ahead * 7.0 + side * 7.0, c - ahead * 3.0, c - ahead * 7.0 - side * 7.0])
	draw_colored_polygon(arrow, Color(1.0, 0.3, 0.2))
	arrow.append(arrow[0])
	draw_polyline(arrow, Color.WHITE, 1.5, true)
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
