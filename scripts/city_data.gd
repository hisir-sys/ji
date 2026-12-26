@tool
class_name CityData
extends RefCounted
## Reads the packed city: one gzip block per 512 m tile, plus a coarse height field for the horizon.

const CELLS := 128

var x0 := 0.0
var z0 := 0.0
var tile := 512.0
var cell := 4.0
var tc := 0
var tr := 0
var lat0 := 0.0
var lon0 := 0.0
var kx := 1.0
var kz := 1.0
var classes: Array = []
var names: Array = []
var tiles := {}                    # Vector2i -> [offset, size, raw size, buildings, max height cm, open sea]
var districts: Array = []          # {name, polys: Array[PackedVector2Array], rects}
var lakes: Array = []              # {name, level, x0, z0, x1, z1}
var bridges := {}                  # "gg" / "bay": deck points [x, y, z]
var coarse := PackedFloat32Array() # 16 m grid
var coarse_w := 0
var coarse_h := 0
var _heights := {}                 # Vector2i -> PackedFloat32Array, for ground queries
var _lock := Mutex.new()
## The map tiles may come in two files: data/city.pack, then city_b.pack for the rest.
var missing_part := false
var _part_b := ""
var _split := 0


func open() -> bool:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/index.json"))
	if parsed == null:
		return false
	x0 = parsed.x0; z0 = parsed.z0; tile = parsed.tile; cell = parsed.cell
	tc = int(parsed.tc); tr = int(parsed.tr)
	lat0 = parsed.lat0; lon0 = parsed.lon0; kx = parsed.kx; kz = parsed.kz
	classes = parsed.classes; names = parsed.names
	lakes = parsed.lakes; bridges = parsed.bridges
	for key in parsed.tiles:
		var p: PackedStringArray = key.split("_")
		tiles[Vector2i(int(p[0]), int(p[1]))] = parsed.tiles[key]
	var total := 0
	for t in tiles:
		total = maxi(total, int(tiles[t][0]) + int(tiles[t][1]))
	var first := FileAccess.open("res://data/city.pack", FileAccess.READ)
	if first == null:
		return false
	_split = first.get_length()
	if _split < total:
		for path in ["res://city_b.pack", "res://data/city_b.pack"]:
			if FileAccess.file_exists(path) and FileAccess.open(path, FileAccess.READ).get_length() == total - _split:
				_part_b = path
		if _part_b == "":
			missing_part = true
			return false
	coarse_w = int(parsed.coarse[0]); coarse_h = int(parsed.coarse[1])
	coarse = FileAccess.get_file_as_bytes("res://data/coarse.gz").decompress(coarse_w * coarse_h * 4, FileAccess.COMPRESSION_GZIP).to_float32_array()
	for d in JSON.parse_string(FileAccess.get_file_as_string("res://data/districts.json")):
		var polys: Array = []
		var rects: Array = []
		for p in d.polys:
			var ring := PackedVector2Array()
			var rect := Rect2(Vector2(p[0][0], p[0][1]), Vector2.ZERO)
			for q in p:
				ring.append(Vector2(q[0], q[1]))
				rect = rect.expand(ring[-1])
			polys.append(ring)
			rects.append(rect)
		districts.append({"name": d.name, "polys": polys, "rects": rects})
	return true


func tile_at(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(int((x - x0) / tile), 0, tc - 1), clampi(int((z - z0) / tile), 0, tr - 1))


func tile_origin(t: Vector2i) -> Vector2:
	return Vector2(x0 + t.x * tile, z0 + t.y * tile)


## Raw bytes of every section of one tile. Safe to call from worker threads.
func read_tile(t: Vector2i) -> Array:
	var entry: Array = tiles[t]
	var offset := int(entry[0])
	var path := "res://data/city.pack"
	if offset >= _split:
		path = _part_b
		offset -= _split
	var file := FileAccess.open(path, FileAccess.READ)
	file.seek(offset)
	var raw := file.get_buffer(int(entry[1])).decompress(int(entry[2]), FileAccess.COMPRESSION_GZIP)
	var sections: Array = []
	var at := 40
	for i in 10:
		var size := raw.decode_u32(i * 4)
		sections.append(raw.slice(at, at + size))
		at += size
	return sections


static func decode_heights(bytes: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(129 * 129)
	var i := 0
	for row in 129:
		var v := 0
		for col in 129:
			v += bytes.decode_s16(i * 2)
			v = ((v + 32768) & 0xffff) - 32768
			out[i] = v * 0.01
			i += 1
	return out


func remember_heights(t: Vector2i, h: PackedFloat32Array) -> void:
	_lock.lock()
	_heights[t] = h
	_lock.unlock()


func ground_height(x: float, z: float) -> float:
	var t := tile_at(x, z)
	_lock.lock()
	var h: PackedFloat32Array = _heights.get(t, PackedFloat32Array())
	_lock.unlock()
	if h.is_empty():
		h = decode_heights(read_tile(t)[0])
		remember_heights(t, h)
	var o := tile_origin(t)
	var fx := clampf((x - o.x) / cell, 0.0, 127.999)
	var fz := clampf((z - o.y) / cell, 0.0, 127.999)
	var i := int(fx)
	var j := int(fz)
	var a := fx - i
	var b := fz - j
	var k := j * 129 + i
	# the same triangle split as the terrain mesh and collision
	if a + b <= 1.0:
		return h[k] + (h[k + 1] - h[k]) * a + (h[k + 129] - h[k]) * b
	return h[k + 130] + (h[k + 129] - h[k + 130]) * (1.0 - a) + (h[k + 1] - h[k + 130]) * (1.0 - b)


func coarse_height(x: float, z: float) -> float:
	var i := clampi(int((x - x0) / 16.0), 0, coarse_w - 1)
	var j := clampi(int((z - z0) / 16.0), 0, coarse_h - 1)
	return coarse[j * coarse_w + i]


func latlon_to_world(lat: float, lon: float) -> Vector2:
	return Vector2((lon - lon0) * kx, -(lat - lat0) * kz)


func world_to_latlon(p: Vector3) -> Vector2:
	return Vector2(lat0 - p.z / kz, lon0 + p.x / kx)


func district_at(x: float, z: float) -> String:
	var p := Vector2(x, z)
	for d in districts:
		for i in d.polys.size():
			if d.rects[i].has_point(p) and Geometry2D.is_point_in_polygon(p, d.polys[i]):
				return d.name
	return ""
