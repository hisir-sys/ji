@tool
class_name StreetKit
extends RefCounted
## The clutter of a real street, laid out along every pavement: utility poles and overhead wires, hydrants,
## wheeled bins, parking meters and weeds in the gutter. Poles and wires go into one mesh per tile; the rest
## are instanced, split into 128 m cells so that they can fade out with distance.

enum { HYDRANT, BIN, METER, WEED, LANTERN, KINDS }

const LANTERN_STREETS := ["Grant Avenue", "Waverly Place"]
const NO_POLES := ["Financial District", "Downtown/Civic Center", "Golden Gate Park", "Presidio"]
const WOOD := Color(0.29, 0.22, 0.16)
const WIRE := Color(0.05, 0.05, 0.055)
const BIN_COLOURS := [Color(0.08, 0.22, 0.55), Color(0.1, 0.34, 0.16), Color(0.09, 0.09, 0.1)]


## `street` is [name, points, width, one way, class, pavement width, blocked sides, bridge].
static func dress(data: CityData, origin: Vector2, street: Array, dist: PackedFloat32Array, trim_a: float, trim_b: float,
		wires: MeshData, cells: Dictionary) -> void:
	var pts: PackedVector3Array = street[1]
	var kind: String = street[4]
	var walk: float = street[5]
	var blocked: int = street[6]
	if street[7] or walk < 1.0 or kind not in ["residential", "tertiary", "secondary", "primary", "unclassified"]:
		return
	var hw: float = float(street[2]) * 0.5
	var from := trim_a + 1.0
	var to := dist[-1] - trim_b - 1.0
	if to - from < 6.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(pts[0].x * 10.0), roundi(pts[0].z * 10.0), pts.size()))
	var open_side := func(side: float) -> bool: return not blocked & (2 if side > 0.0 else 1)
	var busy := kind in ["secondary", "primary", "tertiary"]

	# poles stay on the same side for the whole street
	var side := 1.0 if hash(street[0]) % 2 == 0 else -1.0
	if not open_side.call(side):
		side = -side
	var middle: Vector3 = pts[pts.size() / 2]
	var lanterns: bool = street[0] in LANTERN_STREETS and data.district_at(middle.x, middle.z) == "Chinatown"
	if lanterns:
		_lanterns(cells, origin, pts, dist, from, to, hw + walk - 0.15, wires)
	if open_side.call(side) and not lanterns and kind != "primary" and data.district_at(middle.x, middle.z) not in NO_POLES:
		_poles(pts, dist, from + 2.0, to - 2.0, side * (hw + 0.6), side, hw, rng, wires)

	for s2 in [-1.0, 1.0]:
		if not open_side.call(s2):
			continue
		var at := from + rng.randf_range(10.0, 60.0)
		while at < to and s2 == -side:
			_put(cells, origin, HYDRANT, pts, dist, at, s2 * (hw + 0.55), 0.0, 1.0, Color.WHITE)
			at += rng.randf_range(80.0, 130.0)
		at = from + rng.randf_range(2.0, 25.0)
		while at < to:
			for k in rng.randi_range(1, 3):
				_put(cells, origin, BIN, pts, dist, minf(at + k * 0.75, to), s2 * (hw + walk - 0.45), PI if s2 > 0.0 else 0.0,
						rng.randf_range(0.92, 1.05), BIN_COLOURS[(k + rng.randi() % 2) % 3])
			at += rng.randf_range(22.0, 70.0)
		if busy:
			at = from + 4.0
			while at < to - 3.0:
				_put(cells, origin, METER, pts, dist, at, s2 * (hw + 0.35), 0.0, 1.0, Color.WHITE)
				at += 6.4
		# weeds where the pavement meets the gutter and the walls
		at = from
		while at < to:
			if rng.randf() < 0.22:
				var line := hw + 0.03 if rng.randf() < 0.45 else hw + walk - 0.06
				_put(cells, origin, WEED, pts, dist, at, s2 * line, rng.randf() * TAU, rng.randf_range(0.5, 1.25),
						Color(0.85, 0.9, 0.7).lerp(Color(1.0, 0.82, 0.5), rng.randf()), 0.0 if line < hw + 0.2 else 0.17)
			at += rng.randf_range(0.7, 2.2)


static func _place_at(pts: PackedVector3Array, dist: PackedFloat32Array, s: float, offset: float) -> Array:
	var p := TileBuilder._point(pts, dist, s)
	var ahead := TileBuilder._point(pts, dist, minf(s + 1.0, dist[-1])) - TileBuilder._point(pts, dist, maxf(s - 1.0, 0.0))
	ahead.y = 0.0
	ahead = ahead.normalized()
	var right := Vector3(-ahead.z, 0.0, ahead.x)
	return [p + right * offset, ahead, right]


static func _put(cells: Dictionary, origin: Vector2, kind: int, pts: PackedVector3Array, dist: PackedFloat32Array, s: float,
		offset: float, turn: float, scale: float, colour: Color, lift := 0.17) -> void:
	var f := _place_at(pts, dist, s, offset)
	var p: Vector3 = f[0] + Vector3(0, lift, 0)
	var ahead: Vector3 = f[1]
	var cell := TileBuilder._cell(origin, p.x, p.z)
	_fill(cells, cell)
	var basis := Basis(Vector3.UP, atan2(ahead.x, ahead.z) + turn).scaled(Vector3.ONE * scale)
	var buffer: PackedFloat32Array = cells[cell][kind]
	TileBuilder._push(buffer, basis, p, colour, true)
	cells[cell][kind] = buffer


static func _poles(pts: PackedVector3Array, dist: PackedFloat32Array, from: float, to: float, offset: float, side: float,
		hw: float, rng: RandomNumberGenerator, mesh: MeshData) -> void:
	var span := to - from
	if span < 14.0:
		return
	var count := maxi(int(round(span / 34.0)), 1)
	var previous: Array = []
	for i in count + 1:
		var f := _place_at(pts, dist, from + span * i / count, offset)
		var foot: Vector3 = f[0]
		var ahead: Vector3 = f[1]
		var right: Vector3 = f[2]
		var height := rng.randf_range(10.4, 11.6)
		var top := foot + Vector3(rng.randf_range(-0.12, 0.12), height, rng.randf_range(-0.12, 0.12))
		_tube(mesh, foot, top, 0.17, 0.11, WOOD)
		var ends: Array[Vector3] = []
		for level in [[0.15, 0.95], [1.0, 0.7]]:
			var c: Vector3 = top - Vector3(0, level[0], 0)
			_bar(mesh, c - right * level[1], c + right * level[1], 0.09, WOOD)
			for k in [-1.0, -0.45, 0.45, 1.0]:
				ends.append(c + right * level[1] * k + Vector3(0, 0.1, 0))
		if rng.randf() < 0.22:
			var can := top - Vector3(0, 2.0, 0) + right * 0.34 * side
			_tube(mesh, can - Vector3(0, 0.45, 0), can + Vector3(0, 0.45, 0), 0.3, 0.3, Color(0.42, 0.44, 0.45))
		if not previous.is_empty():
			for k in ends.size():
				_wire(mesh, previous[k], ends[k], rng.randf_range(0.3, 0.7))
		previous = ends
		# feeds across the street and down to the houses
		if i % 2 == 1:
			var over := foot - right * side * (hw * 2.0 + 3.4) + Vector3(0, rng.randf_range(6.5, 8.0), 0) + ahead * rng.randf_range(-7.0, 7.0)
			_wire(mesh, top - Vector3(0, 1.2, 0), over, rng.randf_range(0.2, 0.5))
		if rng.randf() < 0.6:
			var eaves := foot + right * side * 3.0 + ahead * rng.randf_range(-9.0, 9.0) + Vector3(0, rng.randf_range(5.0, 7.0), 0)
			_wire(mesh, top - Vector3(0, 1.6, 0), eaves, 0.25)


## Strings of red paper lanterns from shopfront to shopfront.
static func _lanterns(cells: Dictionary, origin: Vector2, pts: PackedVector3Array, dist: PackedFloat32Array, from: float,
		to: float, half: float, mesh: MeshData) -> void:
	var at := from + 3.0
	var turn := 0
	while at < to:
		var f := _place_at(pts, dist, at, 0.0)
		var right: Vector3 = f[2]
		var ahead: Vector3 = f[1]
		var skew := ahead * (1.6 if turn % 2 == 0 else -1.6)
		var a: Vector3 = f[0] - right * half + Vector3(0, 6.6, 0) - skew
		var b: Vector3 = f[0] + right * half + Vector3(0, 6.6, 0) + skew
		_wire(mesh, a, b, 0.55)
		var count := int(a.distance_to(b) / 1.25)
		for i in range(1, count):
			var t := float(i) / count
			var p := a.lerp(b, t) - Vector3(0, 0.55 * 4.0 * t * (1.0 - t), 0)
			var cell := TileBuilder._cell(origin, p.x, p.z)
			_fill(cells, cell)
			var buffer: PackedFloat32Array = cells[cell][LANTERN]
			TileBuilder._push(buffer, Basis(Vector3.UP, atan2(ahead.x, ahead.z)), p, Color.WHITE, true)
			cells[cell][LANTERN] = buffer
		at += 9.0
		turn += 1


static func _fill(cells: Dictionary, cell: int) -> void:
	if not cells.has(cell):
		var fresh: Array = []
		for i in KINDS:
			fresh.append(PackedFloat32Array())
		cells[cell] = fresh


static func _wire(mesh: MeshData, a: Vector3, b: Vector3, sag: float) -> void:
	var last := a
	for i in range(1, 7):
		var t := i / 6.0
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var along := p - last
		var side := along.cross(Vector3.UP).normalized() * 0.012
		var up := Vector3(0, 0.012, 0)
		mesh.quad(last - up, p - up, p + up, last + up, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, WIRE, Color())
		mesh.quad(last - side, p - side, p + side, last + side, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, WIRE, Color())
		last = p


## A tapering round post.
static func _tube(mesh: MeshData, a: Vector3, b: Vector3, ra: float, rb: float, colour: Color) -> void:
	for i in 7:
		var t0 := TAU * i / 7.0
		var t1 := TAU * (i + 1) / 7.0
		var n0 := Vector3(cos(t0), 0, sin(t0))
		var n1 := Vector3(cos(t1), 0, sin(t1))
		mesh.quad(a + n1 * ra, a + n0 * ra, b + n0 * rb, b + n1 * rb, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, colour, Color())


## A square beam from a to b.
static func _bar(mesh: MeshData, a: Vector3, b: Vector3, thick: float, colour: Color) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP).normalized() * thick * 0.5
	var up := Vector3(0, thick * 0.5, 0)
	for face in [[-side - up, side - up], [side - up, side + up], [side + up, -side + up], [-side + up, -side - up]]:
		mesh.quad(a + face[0], b + face[0], b + face[1], a + face[1], Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, colour, Color())
