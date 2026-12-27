@tool
class_name BuildingBuilder
extends RefCounted
## Turns one real footprint record into walls, windows, bays, cornices and a roof.

enum Style { HOUSE_SIDING, HOUSE_STUCCO, APARTMENT, BRICK, STONE_OFFICE, GLASS, INDUSTRIAL, CIVIC, PLAIN, PYRAMID }

const FLOOR := [3.1, 3.0, 3.2, 3.4, 3.9, 3.9, 5.0, 4.8, 4.0, 3.9]
const TRIM := Color(20.0, 2.0, 4.0, 3.2)      # style 20: painted trim, no windows
const FABRIC := Color(21.0, 2.0, 4.0, 3.2)    # style 21: awning canvas, lit through

var walls: MeshData
var roofs: MeshData
## Ironwork and fittings: drawn like walls, but nothing bumps into them.
var trims := MeshData.new()
var detail := false


func _init(wall_data: MeshData, roof_data: MeshData, full_detail: bool) -> void:
	walls = wall_data
	roofs = roof_data
	detail = full_detail


## Distant buildings: just the box around the footprint. Returns the offset of the next record.
func add_far(bytes: PackedByteArray, at: int) -> int:
	var count := bytes.decode_u16(at + 27)
	var next := at + 29 + count * 9
	var base := bytes.decode_float(at)
	var h := bytes.decode_float(at + 4)
	var ring := bytes.slice(at + 29, at + 29 + count * 8).to_float32_array()
	if count < 3 or bytes[at + 17] == 3:
		add(bytes, at)          # spires and pyramids keep their shape
		return next
	var first := Vector2(ring[0], ring[1])
	var axis := Vector2(ring[2], ring[3]) - first
	# align the box with the longest side
	for i in count:
		var side := Vector2(ring[(i + 1) % count * 2] - ring[i * 2], ring[(i + 1) % count * 2 + 1] - ring[i * 2 + 1])
		if side.length_squared() > axis.length_squared():
			axis = side
	axis = axis.normalized()
	var other := Vector2(-axis.y, axis.x)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var area := 0.0
	for i in count:
		var p := Vector2(ring[i * 2], ring[i * 2 + 1])
		var q := Vector2(p.dot(axis), p.dot(other))
		lo = lo.min(q)
		hi = hi.max(q)
		var r := Vector2(ring[(i + 1) % count * 2], ring[(i + 1) % count * 2 + 1])
		area += (p - first).cross(r - first) * 0.5
	# shrink the box to the true footprint area so blocks do not swell together
	var size := hi - lo
	var k := sqrt(clampf(absf(area) / maxf(size.x * size.y, 1.0), 0.45, 1.0))
	var mid := (lo + hi) * 0.5
	var half := size * 0.5 * k
	var corners: Array[Vector2] = []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var q: Vector2 = mid + c * half
		corners.append(axis * q.x + other * q.y)
	var mh := bytes.decode_float(at + 8)
	var bottom := base + mh - (2.0 if mh < 0.05 else 0.0)
	var top := base + h
	var style := bytes[at + 16]
	var custom := Color(style, bytes[at + 18], 0.0, FLOOR[style])
	var paint := Color8(bytes[at + 20], bytes[at + 21], bytes[at + 22], bytes[at + 19])
	for i in 4:
		var a := corners[(i + 1) % 4]
		var b := corners[i]
		var w := a.distance_to(b)
		walls.quad(Vector3(a.x, bottom, a.y), Vector3(b.x, bottom, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y),
				Vector2(0, bottom - base), Vector2(w, bottom - base), Vector2(w, h), Vector2(0, h), Vector2(w, h - mh), paint, custom)
	var roof_col := Color8(bytes[at + 23], bytes[at + 24], bytes[at + 25])
	var start := roofs.v.size()
	for c in corners:
		roofs.vert(Vector3(c.x, top, c.y), Vector3.UP, Vector3.RIGHT, c, Vector2(7, 0), roof_col, Color())
	roofs.tri(start, start + 1, start + 2)
	roofs.tri(start, start + 2, start + 3)
	return next


## Adds the building stored at `at`; returns the offset of the next record.
func add(bytes: PackedByteArray, at: int) -> int:
	var base := bytes.decode_float(at)
	var h := bytes.decode_float(at + 4)
	var mh := bytes.decode_float(at + 8)
	var rh := bytes.decode_float(at + 12)
	var style := bytes[at + 16]
	var roof := bytes[at + 17]
	var mat := bytes[at + 18]
	var seed := bytes[at + 19]
	var paint := Color8(bytes[at + 20], bytes[at + 21], bytes[at + 22], seed)
	var roof_col := Color8(bytes[at + 23], bytes[at + 24], bytes[at + 25])
	var skirt := bytes[at + 26] * 0.1
	var count := bytes.decode_u16(at + 27)
	var p := at + 29
	var ring := bytes.slice(p, p + count * 8).to_float32_array()
	p += count * 8
	var front := p
	var next := p + count

	var pts := PackedVector2Array()
	pts.resize(count)
	for i in count:
		pts[i] = Vector2(ring[i * 2], ring[i * 2 + 1])
	var floor_h: float = FLOOR[style]
	var pitched: bool = roof != 0 and rh > 0.0
	var low := base + mh
	var eaves := base + h - (rh if pitched else 0.0)
	eaves = maxf(eaves, low + (0.0 if pitched else 0.5))
	var tower_taper := style == Style.GLASS and rh > 100.0
	var parapet := 0.0
	if not pitched and detail and h < 120.0 and style != Style.PLAIN and style != Style.INDUSTRIAL:
		parapet = 0.55
	var top := eaves + parapet
	var wall_h := eaves - base
	var bottom := low if mh > 0.05 else base - skirt

	var custom := Color(style, mat, 0.0, floor_h)
	var windows_high := wall_h
	for i in count:
		var a := pts[(i + 1) % count]
		var b := pts[i]
		var d := b - a
		var length := d.length()
		if length < 0.05:
			continue
		var f: int = bytes[front + i]
		var ground := 0
		if mh < 0.05 and detail:
			if style == Style.GLASS or style == Style.STONE_OFFICE or style == Style.PYRAMID:
				ground = 3 if f & 1 else 0
			elif f & 2 and (style == Style.APARTMENT or style == Style.BRICK or style == Style.HOUSE_SIDING or style == Style.HOUSE_STUCCO):
				ground = 1
			elif f & 1 and (style == Style.HOUSE_SIDING or style == Style.HOUSE_STUCCO or style == Style.APARTMENT):
				ground = 2
		custom.b = ground
		var size := Vector2(length, windows_high)
		if eaves - bottom > 0.05 or parapet > 0.0:
			walls.quad(Vector3(a.x, bottom, a.y), Vector3(b.x, bottom, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y),
					Vector2(0, bottom - base), Vector2(length, bottom - base), Vector2(length, top - base), Vector2(0, top - base),
					size, paint, custom)
		if not detail:
			continue
		var out := Vector3(-d.y, 0, d.x) / length
		var dir := Vector3(d.x, 0, d.y) / length
		if parapet > 0.0:
			var inner := -out * 0.25
			var ia := Vector3(a.x, eaves, a.y) + inner
			var ib := Vector3(b.x, eaves, b.y) + inner
			var up := Vector3(0, parapet, 0)
			walls.quad(ib, ia, ia + up, ib + up, Vector2.ZERO, Vector2(length, 0), Vector2(length, parapet), Vector2(0, parapet), size, paint, TRIM)
			walls.quad(Vector3(a.x, top, a.y), Vector3(b.x, top, b.y), ib + up, ia + up,
					Vector2.ZERO, Vector2(length, 0), Vector2(length, 0.25), Vector2(0, 0.25), size, paint, TRIM)
		if not (f & 1) or mh > 0.05:
			if detail and mh < 0.05 and wall_h > 6.0 and wall_h < 26.0 and length > 4.0 and style != Style.GLASS and style != Style.CIVIC:
				_wall_units(Vector3(a.x, base, a.y), dir, out, length, wall_h, floor_h, seed * 31 + i, paint.a)
			continue
		var wooden := style == Style.HOUSE_SIDING or style == Style.APARTMENT or style == Style.HOUSE_STUCCO
		if style != Style.GLASS and style != Style.PLAIN and style != Style.PYRAMID and style != Style.INDUSTRIAL and wall_h > 5.5 and length > 2.5:
			# cornice along the street front
			var trim_col := Color(0.93, 0.91, 0.85, paint.a) if wooden else Color(paint.r * 1.08, paint.g * 1.07, paint.b * 1.04, paint.a)
			_slab(Vector3(a.x, eaves - 0.35, a.y), dir, out, length, 0.38, 0.42 + parapet * 0.4, trim_col)
			if wall_h > floor_h * 1.8:
				_slab(Vector3(a.x, base + floor_h - 0.12, a.y), dir, out, length, 0.14, 0.18, trim_col)
		var bays_here := (style == Style.HOUSE_SIDING and seed % 5 != 0) or (style == Style.APARTMENT and seed % 3 != 0) or (style == Style.HOUSE_STUCCO and seed % 3 == 0)
		if bays_here and wall_h > floor_h + 2.6 and length >= 4.2:
			var bays := clampi(int(length / 5.8), 1, 8)
			var step := length / bays
			for k in bays:
				var centre := (k + 0.5) * step
				if bays == 1 and length > 6.5:
					centre = length * (0.3 if seed % 2 == 0 else 0.7)
				_bay(Vector3(a.x, 0, a.y) + dir * centre, dir, out, base + floor_h - 0.1, eaves - 0.25, paint, Color(style, mat, 0.0, floor_h), base, roof_col)
		var escapes := (style == Style.BRICK and seed % 4 != 0) or (style == Style.APARTMENT and seed % 3 == 0) or (style == Style.STONE_OFFICE and wall_h < 24.0 and seed % 2 == 0)
		if escapes and not (bays_here and wall_h > floor_h + 2.6) and wall_h > floor_h * 2.5 and wall_h < 34.0 and length >= 6.0:
			_fire_escape(Vector3(a.x, base, a.y), dir, out, length, wall_h, floor_h, seed, paint.a)
		if ground == 2 and length > 2.6:
			# a little porch roof over the front door
			var spacing := 2.8 if style == Style.HOUSE_STUCCO else (2.6 if style == Style.APARTMENT else 2.3)
			var n := maxf(1.0, floorf((length - 0.25) / spacing))
			var cw := length / n
			var door := (fposmod(float(seed), n) + 0.5) * cw
			_slab(Vector3(a.x, base + 2.5, a.y) + dir * (door - 0.8), dir, out, 1.6, 0.55, 0.14, Color(0.9, 0.88, 0.82, paint.a))
		if ground == 1 and length > 5.0:
			# a sign hanging out over the pavement
			var tint := Color.from_hsv(fmod(seed * 0.291 + i * 0.17, 1.0), 0.7, 0.6, paint.a)
			var hang := Vector3(a.x, base + floor_h - 0.2, a.y) + dir * (0.7 + float(seed % 7) * 0.3)
			_box(hang + out * 0.55, out * 0.38, Vector3(0, 0.55, 0), dir * 0.06, tint)
			_box(hang + out * 0.12 + Vector3(0, 0.6, 0), out * 0.14, Vector3(0, 0.025, 0), dir * 0.025, IRON)
		if ground == 1 and seed % 3 != 0 and length > 3.0:
			# canvas awnings over the shopfronts
			var hue := Color.from_hsv(fmod(seed * 0.137 + i * 0.31, 1.0), 0.6, 0.55, paint.a)
			var y := base + floor_h - 0.95
			var p0 := Vector3(a.x, y, a.y) + dir * 0.4
			var p1 := Vector3(b.x, y, b.y) - dir * 0.4
			var drop := out * 1.05 - Vector3(0, 0.5, 0)
			# (v starts at 2 so that the grime near the ground is left out)
			var across := p0.distance_to(p1)
			var v2 := Vector2(0, 2)
			var v3 := Vector2(across, 2)
			var v4 := Vector2(across, 3)
			var v5 := Vector2(0, 3)
			walls.quad(p0 + drop, p1 + drop, p1, p0, v2, v3, v4, v5, size, hue, FABRIC)
			walls.quad(p1 + drop, p0 + drop, p0, p1, v2, v3, v4, v5, size, hue, FABRIC)
			var hem := Vector3(0, -0.24, 0)
			walls.quad(p0 + drop + hem, p1 + drop + hem, p1 + drop, p0 + drop, v2, v3, v4, v5, size, hue, FABRIC)
			walls.quad(p1 + drop + hem, p0 + drop + hem, p0 + drop, p1 + drop, v2, v3, v4, v5, size, hue, FABRIC)

	var indices := Geometry2D.triangulate_polygon(pts)
	if mh > 3.0 and not indices.is_empty():
		_cap(pts, indices, low, roof_col, true)
	if tower_taper:
		_revolve(pts, eaves, base + h, 8, 0.45, 2.2, true, paint, custom, base)
	elif not pitched:
		if not indices.is_empty():
			_cap(pts, indices, eaves, roof_col, false)
		if detail and h > 5.0 and h < 200.0 and mh < 0.05 and style != Style.PLAIN:
			_rooftop(pts, eaves, seed, style, paint)
	else:
		var apex := base + h
		var centre := Vector2.ZERO
		for q in pts:
			centre += q
		centre /= count
		if roof == 4 or roof == 6 or roof == 7:
			_revolve(pts, eaves, apex, 6 if detail else 3, 0.0, 0.0, false, paint, Color(Style.PLAIN, mat, 0, floor_h), base, roof_col)
		elif roof == 1 and count == 4:
			_gable(pts, eaves, apex, paint, custom, roof_col, base)
		elif roof == 5:
			_skillion(pts, indices, eaves, apex, paint, custom, roof_col, base)
		else:
			var spire := style == Style.PYRAMID or roof == 3 and (apex - eaves) > 12.0
			for i in count:
				var a := pts[(i + 1) % count]
				var b := pts[i]
				var length := a.distance_to(b)
				if length < 0.05:
					continue
				var pa := Vector3(a.x, eaves, a.y)
				var pb := Vector3(b.x, eaves, b.y)
				var pc := Vector3(centre.x, apex, centre.y)
				var normal := (pb - pa).cross(pc - pa).normalized()
				var tangent := (pb - pa).normalized()
				var mid_u := (pc - pa).dot(tangent)
				var up := apex - eaves
				if spire:
					var s := Vector2(length, apex - base)
					var i0 := walls.vert(pa, normal, tangent, Vector2(0, eaves - base), s, paint, custom)
					var i1 := walls.vert(pb, normal, tangent, Vector2(length, eaves - base), s, paint, custom)
					var i2 := walls.vert(pc, normal, tangent, Vector2(mid_u, apex - base), s, paint, custom)
					walls.tri(i0, i2, i1)
				else:
					var slope := Vector2(mid_u, sqrt(up * up + 4.0))
					var tile_uv := Vector2(8.0, 0.0)
					var i0 := roofs.vert(pa, normal, tangent, Vector2.ZERO, tile_uv, roof_col, Color())
					var i1 := roofs.vert(pb, normal, tangent, Vector2(length, 0), tile_uv, roof_col, Color())
					var i2 := roofs.vert(pc, normal, tangent, slope, tile_uv, roof_col, Color())
					roofs.tri(i0, i2, i1)
	return next


const IRON := Color(0.14, 0.13, 0.13, 0.5)


## A box given its centre and three half-axes.
func _box(c: Vector3, x: Vector3, y: Vector3, z: Vector3, colour: Color) -> void:
	if x.cross(y).dot(z) < 0.0:
		z = -z
	for face in [[z, x, y], [-z, -x, y], [x, -z, y], [-x, z, y], [y, x, -z], [-y, x, z]]:
		var o: Vector3 = c + face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var size := Vector2(u.length() * 2.0, v.length() * 2.0)
		trims.quad(o - u - v, o + u - v, o + u + v, o - u + v, Vector2(0, 2), Vector2(size.x, 2), Vector2(size.x, 2 + size.y), Vector2(0, 2 + size.y), size, colour, TRIM)


## A thin flat piece seen from both sides.
func _blade(a: Vector3, along: Vector3, up: Vector3, colour: Color) -> void:
	var size := Vector2(along.length(), up.length())
	trims.quad(a, a + along, a + along + up, a + up, Vector2(0, 2), Vector2(size.x, 2), Vector2(size.x, 2 + size.y), Vector2(0, 2 + size.y), size, colour, TRIM)
	trims.quad(a + along, a, a + up, a + along + up, Vector2(0, 2), Vector2(size.x, 2), Vector2(size.x, 2 + size.y), Vector2(0, 2 + size.y), size, colour, TRIM)


## Iron fire escapes: a landing with railings at every floor and stairs zig-zagging between them.
func _fire_escape(a: Vector3, dir: Vector3, out: Vector3, length: float, wall_h: float, floor_h: float, seed: int, alpha: float) -> void:
	var iron := Color(IRON.r, IRON.g, IRON.b, alpha) if seed % 3 != 0 else Color(0.42, 0.14, 0.1, alpha)
	var width := 3.4
	var depth := 1.0
	var centre := clampf(length * (0.3 if seed % 2 == 0 else 0.68), width * 0.5 + 0.4, length - width * 0.5 - 0.4)
	var left := a + dir * (centre - width * 0.5)
	var floors := int((wall_h - 0.4) / floor_h)
	for k in range(1, floors):
		var y := Vector3(0, k * floor_h + 0.1, 0)
		var deck := left + y
		_box(deck + dir * width * 0.5 + out * depth * 0.5, dir * width * 0.5, Vector3(0, 0.035, 0), out * depth * 0.5, iron)
		# hand rail, mid rail and balusters
		for h in [0.55, 1.02]:
			_blade(deck + out * depth + Vector3(0, h, 0), dir * width, Vector3(0, 0.045, 0), iron)
			for side in [0.0, width]:
				_blade(deck + dir * side + Vector3(0, h, 0), out * depth, Vector3(0, 0.045, 0), iron)
		var x := 0.0
		while x <= width + 0.01:
			_blade(deck + out * depth + dir * x, dir * 0.028, Vector3(0, 1.02, 0), iron)
			x += width / 16.0
		for side in [0.0, width]:
			for j in 4:
				_blade(deck + dir * side + out * depth * j / 4.0, out * 0.028, Vector3(0, 1.02, 0), iron)
		if k < floors - 1:
			var flip := k % 2 == 0
			var foot := deck + dir * (width - 0.35 if flip else 0.35) + out * 0.3
			var run := dir * (-2.3 if flip else 2.3) + Vector3(0, floor_h, 0)
			_blade(foot, run, Vector3(0, 0.14, 0), iron)
			_blade(foot + out * 0.55, run, Vector3(0, 0.14, 0), iron)
			for step_i in 9:
				var at := foot + run * ((step_i + 0.5) / 9.0)
				_blade(at - dir * 0.11, dir * 0.22, out * 0.55, iron)


## Air conditioners and a drain pipe on the walls that do not face the street.
func _wall_units(a: Vector3, dir: Vector3, out: Vector3, length: float, wall_h: float, floor_h: float, seed: int, alpha: float) -> void:
	var rng := (seed * 1103515245 + 12345) & 0x7fffffff
	if rng % 3 == 0:
		_box(a + dir * 0.35 + out * 0.07 + Vector3(0, wall_h * 0.5, 0), dir * 0.055, Vector3(0, wall_h * 0.5, 0), out * 0.055,
				Color(0.45, 0.46, 0.46, alpha))
	for k in (rng >> 3) % 4:
		rng = (rng * 1103515245 + 12345) & 0x7fffffff
		var x := 0.9 + float((rng >> 5) % 1000) / 1000.0 * (length - 1.8)
		var floor_n := 1 + (rng >> 16) % maxi(1, int(wall_h / floor_h) - 1)
		_box(a + dir * x + out * 0.17 + Vector3(0, floor_n * floor_h + 0.55, 0), dir * 0.36, Vector3(0, 0.22, 0), out * 0.17,
				Color(0.72, 0.72, 0.7, alpha))


## A horizontal moulding: front, underside and top.
func _slab(a: Vector3, dir: Vector3, out: Vector3, length: float, depth: float, height: float, colour: Color) -> void:
	var p0 := a + out * depth
	var p1 := p0 + dir * length
	var up := Vector3(0, height, 0)
	var size := Vector2(length, height)
	walls.quad(p0, p1, p1 + up, p0 + up, Vector2.ZERO, Vector2(length, 0), Vector2(length, height), Vector2(0, height), size, colour, TRIM)
	var q0 := a
	var q1 := a + dir * length
	walls.quad(q0, q1, p1, p0, Vector2.ZERO, Vector2(length, 0), Vector2(length, depth), Vector2(0, depth), size, colour, TRIM)
	walls.quad(p0 + up, p1 + up, q1 + up, q0 + up, Vector2.ZERO, Vector2(length, 0), Vector2(length, depth), Vector2(0, depth), size, colour, TRIM)


## The classic San Francisco bay window: a three-sided projection with its own windows and little roof.
func _bay(centre: Vector3, dir: Vector3, out: Vector3, from: float, to: float, paint: Color, custom: Color, base: float, roof_col: Color) -> void:
	var half := 1.45
	var front := 0.85
	var depth := 0.72
	var corners := [centre - dir * half, centre - dir * front + out * depth, centre + dir * front + out * depth, centre + dir * half]
	var trim_col := Color(0.93, 0.91, 0.85, paint.a)
	for i in 3:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[i + 1]
		var length := a.distance_to(b)
		var size := Vector2(length, to - base + 0.3)
		walls.quad(Vector3(a.x, from, a.z), Vector3(b.x, from, b.z), Vector3(b.x, to, b.z), Vector3(a.x, to, a.z),
				Vector2(0, from - base), Vector2(length, from - base), Vector2(length, to - base), Vector2(0, to - base), size, paint, custom)
		var face_out := Vector3(a.z - b.z, 0, b.x - a.x).normalized()
		var side := (b - a) / length
		_slab(Vector3(a.x, to - 0.05, a.z), side, face_out, length, 0.14, 0.26, trim_col)
		_slab(Vector3(a.x, from - 0.1, a.z), side, face_out, length, 0.1, 0.16, trim_col)
	# underside and roof of the bay
	for level in [[from - 0.1, false], [to + 0.21, true]]:
		var y: float = level[0]
		var p: Array = corners.map(func(c: Vector3) -> Vector3: return Vector3(c.x, y, c.z))
		var s := Vector2(2.9, 0.7)
		if level[1]:
			walls.quad(p[1], p[2], p[3], p[0], Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), s, roof_col, TRIM)
		else:
			walls.quad(p[0], p[3], p[2], p[1], Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), s, trim_col, TRIM)


func _cap(pts: PackedVector2Array, indices: PackedInt32Array, y: float, colour: Color, under: bool) -> void:
	var start := roofs.v.size()
	var layer := Vector2(7.0, 0.0)
	for q in pts:
		roofs.vert(Vector3(q.x, y, q.y), Vector3.DOWN if under else Vector3.UP, Vector3.RIGHT, q, layer, colour, Color())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var cross := (pts[b] - pts[a]).cross(pts[c] - pts[a])
		# clockwise seen from the visible side
		if (cross > 0.0) != under:
			roofs.tri(start + a, start + b, start + c)
		else:
			roofs.tri(start + a, start + c, start + b)


## Domes and tapering crowns: rings of the footprint shrinking towards the top.
func _revolve(pts: PackedVector2Array, from: float, to: float, steps: int, end_scale: float, power: float, windows: bool,
		paint: Color, custom: Color, base: float, roof_col := Color()) -> void:
	var count := pts.size()
	var centre := Vector2.ZERO
	for q in pts:
		centre += q
	centre /= count
	var previous := 1.0
	var previous_y := from
	for s in range(1, steps + 1):
		var f := float(s) / steps
		var scale: float
		var y: float
		if windows:
			scale = 1.0 - (1.0 - end_scale) * pow(f, power)
			y = lerpf(from, to, f)
		else:
			scale = maxf(cos(f * PI * 0.5), 0.02)
			y = from + (to - from) * sin(f * PI * 0.5)
		for i in count:
			var a := pts[(i + 1) % count]
			var b := pts[i]
			var p0 := centre + (a - centre) * previous
			var p1 := centre + (b - centre) * previous
			var p2 := centre + (b - centre) * scale
			var p3 := centre + (a - centre) * scale
			var length := p0.distance_to(p1)
			if length < 0.05:
				continue
			var v0 := Vector3(p0.x, previous_y, p0.y)
			var v1 := Vector3(p1.x, previous_y, p1.y)
			var v2 := Vector3(p2.x, y, p2.y)
			var v3 := Vector3(p3.x, y, p3.y)
			if windows:
				walls.quad(v0, v1, v2, v3, Vector2(0, previous_y - base), Vector2(length, previous_y - base),
						Vector2(length, y - base), Vector2(0, y - base), Vector2(length, to - base), paint, custom)
			else:
				walls.quad(v0, v1, v2, v3, Vector2(0, previous_y - base), Vector2(length, previous_y - base),
						Vector2(length, y - base), Vector2(0, y - base), Vector2(length, to - base), roof_col if roof_col.a > 0 else paint, TRIM)
		previous = scale
		previous_y = y


func _gable(pts: PackedVector2Array, eaves: float, apex: float, paint: Color, custom: Color, roof_col: Color, base: float) -> void:
	# ridge runs between the middles of the two short sides
	var first := 0 if pts[0].distance_to(pts[1]) + pts[2].distance_to(pts[3]) < pts[1].distance_to(pts[2]) + pts[3].distance_to(pts[0]) else 1
	var a := pts[(first + 1) % 4]
	var b := pts[first]
	var c := pts[(first + 3) % 4]
	var d := pts[(first + 2) % 4]
	var r0 := Vector3((a.x + b.x) * 0.5, apex, (a.y + b.y) * 0.5)
	var r1 := Vector3((c.x + d.x) * 0.5, apex, (c.y + d.y) * 0.5)
	var va := Vector3(a.x, eaves, a.y)
	var vb := Vector3(b.x, eaves, b.y)
	var vc := Vector3(c.x, eaves, c.y)
	var vd := Vector3(d.x, eaves, d.y)
	var layer := Vector2(8.0, 0.0)
	for face in [[vb, vc, r1, r0], [vd, va, r0, r1]]:
		var normal: Vector3 = (face[1] - face[0]).cross(face[3] - face[0]).normalized()
		var tangent: Vector3 = (face[1] - face[0]).normalized()
		var ids := []
		for q in face:
			var rel: Vector3 = q - face[0]
			var u := rel.dot(tangent)
			ids.append(roofs.vert(q, normal, tangent, Vector2(u, (rel - tangent * u).length()), layer, roof_col, Color()))
		roofs.tri(ids[0], ids[2], ids[1])
		roofs.tri(ids[0], ids[3], ids[2])
	custom.b = 4.0
	for face in [[va, vb, r0], [vc, vd, r1]]:
		var normal: Vector3 = (face[1] - face[0]).cross(face[2] - face[0]).normalized()
		var tangent: Vector3 = (face[1] - face[0]).normalized()
		var length: float = face[0].distance_to(face[1])
		var s := Vector2(length, apex - base)
		var i0 := walls.vert(face[0], normal, tangent, Vector2(0, eaves - base), s, paint, custom)
		var i1 := walls.vert(face[1], normal, tangent, Vector2(length, eaves - base), s, paint, custom)
		var i2 := walls.vert(face[2], normal, tangent, Vector2(length * 0.5, apex - base), s, paint, custom)
		walls.tri(i0, i2, i1)


func _skillion(pts: PackedVector2Array, indices: PackedInt32Array, eaves: float, apex: float, paint: Color, custom: Color,
		roof_col: Color, base: float) -> void:
	var lo := INF
	var hi := -INF
	for q in pts:
		lo = minf(lo, q.y)
		hi = maxf(hi, q.y)
	var rise := func(q: Vector2) -> float: return eaves + (apex - eaves) * (q.y - lo) / maxf(hi - lo, 0.1)
	var count := pts.size()
	for i in count:
		var a := pts[(i + 1) % count]
		var b := pts[i]
		var length := a.distance_to(b)
		if length < 0.05:
			continue
		walls.quad(Vector3(a.x, eaves, a.y), Vector3(b.x, eaves, b.y), Vector3(b.x, rise.call(b), b.y), Vector3(a.x, rise.call(a), a.y),
				Vector2(0, eaves - base), Vector2(length, eaves - base), Vector2(length, rise.call(b) - base), Vector2(0, rise.call(a) - base),
				Vector2(length, apex - base), paint, custom)
	var start := roofs.v.size()
	for q in pts:
		roofs.vert(Vector3(q.x, rise.call(q), q.y), Vector3.UP, Vector3.RIGHT, q, Vector2(7, 0), roof_col, Color())
	for i in range(0, indices.size(), 3):
		var cross := (pts[indices[i + 1]] - pts[indices[i]]).cross(pts[indices[i + 2]] - pts[indices[i]])
		if cross > 0.0:
			roofs.tri(start + indices[i], start + indices[i + 1], start + indices[i + 2])
		else:
			roofs.tri(start + indices[i], start + indices[i + 2], start + indices[i + 1])


## Stair heads, air handlers and water tanks, which make flat roofs read as real roofs.
func _rooftop(pts: PackedVector2Array, y: float, seed: int, style: int, paint: Color) -> void:
	var rect := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		rect = rect.expand(q)
	var area := rect.size.x * rect.size.y
	if area < 60.0:
		return
	var axis := (pts[1] - pts[0]).normalized()
	var want := clampi(int(area / 180.0) + 1, 1, 5)
	var rng := seed * 7919 + 17
	for k in want * 3:
		rng = (rng * 1103515245 + 12345) & 0x7fffffff
		var u := float((rng >> 4) % 1000) / 1000.0
		rng = (rng * 1103515245 + 12345) & 0x7fffffff
		var w := float((rng >> 4) % 1000) / 1000.0
		var q := rect.position + Vector2(u, w) * rect.size
		var stair := k == 0
		var half := Vector2(1.6, 1.3) if stair else Vector2(0.5 + u, 0.4 + w * 0.6)
		var height := 2.3 if stair else 0.6 + u * 0.7
		var ax := axis * half.x
		var az := Vector2(-axis.y, axis.x) * half.y
		var corners := [q - ax - az, q + ax - az, q + ax + az, q - ax + az]
		if not corners.all(func(c: Vector2) -> bool: return Geometry2D.is_point_in_polygon(c, pts)):
			continue
		var colour := paint if stair else Color(0.62, 0.63, 0.62, paint.a)
		for i in 4:
			var a: Vector2 = corners[(i + 1) % 4]
			var b: Vector2 = corners[i]
			var length := a.distance_to(b)
			walls.quad(Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b.x, y + height, b.y), Vector3(a.x, y + height, a.y),
					Vector2.ZERO, Vector2(length, 0), Vector2(length, height), Vector2(0, height), Vector2(length, height), colour, TRIM)
		var t: Array = corners.map(func(c: Vector2) -> Vector3: return Vector3(c.x, y + height, c.y))
		walls.quad(t[3], t[2], t[1], t[0], Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2.ONE, colour, TRIM)
		want -= 1
		if want <= 0:
			break
