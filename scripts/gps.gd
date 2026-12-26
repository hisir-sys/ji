class_name SFGps
extends RefCounted
## Finds a way along the real streets from where you are to a destination.

## The route as (x, z) points, starting near the player. Empty when there is nowhere to go.
var route := PackedVector2Array()
var destination := Vector2.INF
var destination_name := ""
var length := 0.0

var _astar := AStar2D.new()
var _from := Vector2.INF
var _age := 0.0


func _init() -> void:
	var file := FileAccess.get_file_as_bytes("res://data/graph.gz")
	if file.is_empty():
		return
	var blob := file.slice(4).decompress(file.decode_u32(0), FileAccess.COMPRESSION_GZIP)
	var points := blob.decode_u32(0)
	var links := blob.decode_u32(4)
	var xyz := blob.slice(8, 8 + points * 12).to_float32_array()
	_astar.reserve_space(points)
	for i in points:
		_astar.add_point(i, Vector2(xyz[i * 3], xyz[i * 3 + 2]))
	var pairs := blob.slice(8 + points * 12, 8 + points * 12 + links * 8).to_int32_array()
	for i in links:
		_astar.connect_points(pairs[i * 2], pairs[i * 2 + 1])


func set_destination(at: Vector2, name: String) -> void:
	destination = at
	destination_name = name
	_from = Vector2.INF
	route = PackedVector2Array()


## Keeps the route up to date; cheap enough to call every frame.
func update(here: Vector2, delta: float) -> void:
	if destination == Vector2.INF or _astar.get_point_count() == 0:
		return
	_age -= delta
	# drop the stretch already travelled
	while route.size() > 1:
		var on_next := Geometry2D.get_closest_point_to_segment(here, route[0], route[1])
		if on_next.distance_to(route[1]) < 8.0:
			route.remove_at(0)
		else:
			route[0] = on_next
			break
	var strayed := route.size() < 2 or here.distance_to(route[0]) > 30.0
	if _from == Vector2.INF or (strayed and _age <= 0.0 and here.distance_to(_from) > 20.0):
		_find(here)
	length = 0.0
	for i in route.size() - 1:
		length += route[i].distance_to(route[i + 1])


func _find(here: Vector2) -> void:
	_age = 1.5
	_from = here
	var a := _astar.get_closest_point(here)
	var b := _astar.get_closest_point(destination)
	route = _astar.get_point_path(a, b)
	if route.size() > 1:
		# join the street at the nearest spot rather than at a corner behind
		var on_first := Geometry2D.get_closest_point_to_segment(here, route[0], route[1])
		route[0] = on_first
