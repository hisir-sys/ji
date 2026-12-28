@tool
class_name TileBuilder
extends RefCounted
## Builds all vertex data for one tile at one level of detail. Runs on worker threads.
## lod 0 = everything near the player, 1 = buildings and streets, 2 = building shapes, 3 = ground only.
## detail_level 0 (low graphics) skips the fine LOD 0 fittings and thins trees and parked cars.

const PAVED_PATH := 1
const BAKE := 65             # baked ambient occlusion grid per tile (8 m spacing)
const BAKE_STEP := 8.0


static func build(data: CityData, t: Vector2i, lod: int, detail_level := 1) -> Dictionary:
	var out := {"t": t, "lod": lod, "detail": detail_level}
	var origin := data.tile_origin(t)
	if lod == 3:
		out.terrain = _terrain_coarse(data, origin)
		return out
	var sections := data.read_tile(t)
	var heights := CityData.decode_heights(sections[0])
	data.remember_heights(t, heights)
	out.heights = heights
	var step: int = [1, 2, 8][lod]
	out.terrain = _terrain(heights, origin, step)
	if lod < 2:
		out.surf = Image.create_from_data(129, 129, false, Image.FORMAT_L8, sections[1])

	var walls := MeshData.new()
	var roofs := MeshData.new()
	# low graphics build the near walls without fire escapes, bays, cornices and rooftop clutter
	var builder := BuildingBuilder.new(walls, roofs, lod == 0 and detail_level > 0)
	var bytes: PackedByteArray = sections[2]
	var at := 4
	for i in bytes.decode_u32(0):
		# records are sorted tallest first, so the far level can stop at the sheds
		if lod == 2 and bytes.decode_float(at + 4) < 6.5:
			break
		at = builder.add_far(bytes, at) if lod == 2 else builder.add(bytes, at)
	out.walls = walls
	out.trims = builder.trims
	out.roofs = roofs

	var roads := MeshData.new()
	var solid := PackedVector3Array()
	var streets: Array = []
	var wires := MeshData.new()
	var clutter := {}
	_roads(data, sections[3], lod, roads, roofs, solid, streets, heights, origin, wires, clutter)
	out.wires = wires
	out.clutter = clutter
	out.roads = roads
	out.streets = streets

	if lod < 2:
		# Light baking: sample the building massing into a per-tile ambient light map once, on the
		# worker thread. The terrain and road shaders read it as AO, so ground near walls never
		# relies on screen-space occlusion alone. The same boxes feed the occlusion culler.
		var boxes := _massing(bytes, origin)
		out.occluders = _occluders(boxes, origin)
		out.ao = _bake_ambient(boxes, heights, origin)

	if lod == 0:
		var faces := walls.faces()
		faces.append_array(solid)
		out.solid = faces
		_paths(sections[9], roads, roofs)
		out.cars = _cars(sections[5], origin, detail_level)
		out.lamps = _instances(sections[6], 4, 1.0)
		out.signals = _instances(sections[7], 5, 1.0)
		_crossings(sections[8], roads)
		# Draw call batching / trim sheet: ironwork and fittings (trims) are painted by the same
		# facade shader as the walls, so they are merged into the wall surface after the collision
		# triangles have been read. One material, one surface, one draw call per tile.
		if not builder.trims.idx.is_empty():
			walls.append(builder.trims)
			builder.trims = MeshData.new()
			out.trims = builder.trims
	if lod < 2:
		out.trees = _trees(data, sections[4], lod, origin, detail_level)
	return out


# ------------------------------------------------------------------ building massing, baked light and occluders
## Reads every building record once for its massing box: [x0, z0, x1, z1, bottom, top, footprint].
static func _massing(bytes: PackedByteArray, origin: Vector2) -> Array:
	var out: Array = []
	var at := 4
	for i in bytes.decode_u32(0):
		var base := bytes.decode_float(at)
		var h := bytes.decode_float(at + 4)
		var mh := bytes.decode_float(at + 8)
		var count := bytes.decode_u16(at + 27)
		var start := at + 29
		at = start + count * 9
		if count < 3:
			continue
		var ring := bytes.slice(start, start + count * 8).to_float32_array()
		var pts := PackedVector2Array()
		pts.resize(count)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for k in count:
			var q := Vector2(ring[k * 2], ring[k * 2 + 1])
			pts[k] = q
			lo = lo.min(q)
			hi = hi.max(q)
		var bottom := base + mh if mh > 0.05 else base - 0.5
		var top := base + h
		# only sizeable blocks cast baked occlusion; sheds, signs and spires are left out
		if top - bottom < 7.0 or (hi.x - lo.x) * (hi.y - lo.y) < 36.0:
			continue
		out.append([lo.x, lo.y, hi.x, hi.y, bottom, top, pts])
	return out


## One closed prism per tall, sizeable building, following the real footprint polygon (local to the
## tile origin). Exact footprints mean occluders never over-cover a street the building does not hide.
static func _occluders(boxes: Array, origin: Vector2) -> Array:
	var verts := PackedVector3Array()
	var index := PackedInt32Array()
	for b in boxes:
		var top: float = b[5]
		var bottom: float = b[4]
		# only tall, sizeable blocks are worth rasterizing as occluders; sheds and signs are left out
		if top - bottom < 12.0 or (float(b[2]) - float(b[0])) * (float(b[3]) - float(b[1])) < 80.0:
			continue
		var src: PackedVector2Array = b[6]
		var ring := PackedVector2Array()
		for q in src:
			var p := Vector2(q.x - origin.x, q.y - origin.y)
			if ring.is_empty() or ring[ring.size() - 1].distance_squared_to(p) > 0.0004:
				ring.append(p)
		if ring.size() > 1 and ring[0].distance_squared_to(ring[ring.size() - 1]) <= 0.0004:
			ring.resize(ring.size() - 1)
		var count := ring.size()
		if count < 3:
			continue
		var area := 0.0
		for i in count:
			area += ring[i].x * ring[(i + 1) % count].y - ring[(i + 1) % count].x * ring[i].y
		if absf(area) < 2.0:
			continue
		var y0 := bottom - 0.5
		var y1 := top + 0.25
		var base := verts.size()
		for p in ring:
			verts.append(Vector3(p.x, y0, p.y))
		for p in ring:
			verts.append(Vector3(p.x, y1, p.y))
		var sgn := 1.0 if area > 0.0 else -1.0
		for i in count:
			var j := (i + 1) % count
			var d := ring[j] - ring[i]
			var out := Vector3(d.y, 0.0, -d.x) * sgn
			_face(index, verts, base + i, base + j, base + count + j, out)
			_face(index, verts, base + i, base + count + j, base + count + i, out)
		# top and bottom caps from the ear-clipping triangulator; fall back to a box cap if it fails
		var tris := Geometry2D.triangulate_polygon(ring)
		if not tris.is_empty():
			for k in tris.size() / 3:
				var a := tris[k * 3]
				var c := tris[k * 3 + 1]
				var e := tris[k * 3 + 2]
				_face(index, verts, base + count + a, base + count + c, base + count + e, Vector3.UP)
				_face(index, verts, base + a, base + c, base + e, Vector3.DOWN)
		else:
			var x0: float = float(b[0]) - origin.x
			var z0: float = float(b[1]) - origin.y
			var x1: float = float(b[2]) - origin.x
			var z1: float = float(b[3]) - origin.y
			var extra := verts.size()
			for y in [y1, y0]:
				verts.append(Vector3(x0, y, z0))
				verts.append(Vector3(x1, y, z0))
				verts.append(Vector3(x1, y, z1))
				verts.append(Vector3(x0, y, z1))
			_face(index, verts, extra, extra + 1, extra + 2, Vector3.UP)
			_face(index, verts, extra, extra + 2, extra + 3, Vector3.UP)
			_face(index, verts, extra + 4, extra + 5, extra + 6, Vector3.DOWN)
			_face(index, verts, extra + 4, extra + 6, extra + 7, Vector3.DOWN)
	if verts.is_empty():
		return []
	return [verts, index]


## Appends one triangle wound so its front face looks along `out`. Godot's front faces are clockwise
## seen from outside, so the right-hand-rule normal (v1-v0)x(v2-v0) has to point the other way.
static func _face(index: PackedInt32Array, verts: PackedVector3Array, a: int, b: int, c: int, out: Vector3) -> void:
	var n := (verts[b] - verts[a]).cross(verts[c] - verts[a])
	if n.dot(out) > 0.0:
		index.append(a); index.append(c); index.append(b)
	else:
		index.append(a); index.append(b); index.append(c)


## Bakes a 65 x 65 ambient occlusion map for the tile from the ground heights and building roofs.
## Each sample looks along eight compass directions for the highest horizon within 48 m.
static func _bake_ambient(boxes: Array, heights: PackedFloat32Array, origin: Vector2) -> Image:
	var n := BAKE
	var top := PackedFloat32Array()
	top.resize(n * n)
	var ground := PackedFloat32Array()
	ground.resize(n * n)
	for j in n:
		for i in n:
			var g := _height(heights, origin, origin.x + i * BAKE_STEP, origin.y + j * BAKE_STEP)
			ground[j * n + i] = g
			top[j * n + i] = g
	for b in boxes:
		var y: float = b[5]
		var pts: PackedVector2Array = b[6]
		var i0 := clampi(int(floor((float(b[0]) - origin.x) / BAKE_STEP)), 0, n - 1)
		var i1 := clampi(int(ceil((float(b[2]) - origin.x) / BAKE_STEP)), 0, n - 1)
		var j0 := clampi(int(floor((float(b[1]) - origin.y) / BAKE_STEP)), 0, n - 1)
		var j1 := clampi(int(ceil((float(b[3]) - origin.y) / BAKE_STEP)), 0, n - 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				if Geometry2D.is_point_in_polygon(Vector2(origin.x + i * BAKE_STEP, origin.y + j * BAKE_STEP), pts):
					var k := j * n + i
					if y > top[k]:
						top[k] = y
	const S := 0.70710678
	var dirs := [Vector2(1, 0), Vector2(S, S), Vector2(0, 1), Vector2(-S, S), Vector2(-1, 0), Vector2(-S, -S), Vector2(0, -1), Vector2(S, -S)]
	var ao := PackedFloat32Array()
	ao.resize(n * n)
	for j in n:
		for i in n:
			var g := ground[j * n + i]
			var occluded := 0.0
			for d in dirs:
				var horizon := 0.0
				for s in range(1, 7):
					var qx := i + roundi(d.x * s)
					var qz := j + roundi(d.y * s)
					if qx < 0 or qz < 0 or qx >= n or qz >= n:
						break
					var rise := top[qz * n + qx] - g
					if rise > 0.0:
						var slope := rise / (s * BAKE_STEP)
						if slope > horizon:
							horizon = slope
				occluded += clampf(horizon * 0.85, 0.0, 1.0)
			ao[j * n + i] = 1.0 - 0.78 * occluded / 8.0
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	for j in n:
		for i in n:
			var sum := 0.0
			var cnt := 0
			for dj in [-1, 0, 1]:
				for di in [-1, 0, 1]:
					var x: int = i + int(di)
					var z: int = j + int(dj)
					if x >= 0 and z >= 0 and x < n and z < n:
						sum += ao[z * n + x]
						cnt += 1
			var v := sum / cnt
			img.set_pixel(i, j, Color(v, v, v, 1.0))
	return img


# ------------------------------------------------------------------ ground
static func _grid(heights: PackedFloat32Array, side: int, stride: int, origin: Vector2, spacing: float, skirt: float) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var index := PackedInt32Array()
	var last := side - 1
	for j in side:
		for i in side:
			var h := heights[j * stride * ((last * stride) + 1) + i * stride]
			verts.append(Vector3(origin.x + i * spacing, h, origin.y + j * spacing))
	for j in side:
		for i in side:
			var l := verts[j * side + maxi(i - 1, 0)].y
			var r := verts[j * side + mini(i + 1, last)].y
			var u := verts[maxi(j - 1, 0) * side + i].y
			var d := verts[mini(j + 1, last) * side + i].y
			var n := Vector3(l - r, 2.0 * spacing, u - d).normalized()
			normals.append(n)
			tangents.append(1.0); tangents.append(0.0); tangents.append(0.0); tangents.append(1.0)
	for j in last:
		for i in last:
			var a := j * side + i
			index.append(a); index.append(a + 1); index.append(a + side)
			index.append(a + 1); index.append(a + side + 1); index.append(a + side)
	# a short wall around the edge hides hairline gaps between levels of detail
	var rim: Array = []
	for i in side:
		rim.append(i)
	for j in range(1, side):
		rim.append(j * side + last)
	for i in range(last - 1, -1, -1):
		rim.append(last * side + i)
	for j in range(last - 1, -1, -1):
		rim.append(j * side)
	var base := verts.size()
	for k in rim:
		verts.append(verts[k] - Vector3(0, skirt, 0))
		normals.append(normals[k])
		tangents.append(1.0); tangents.append(0.0); tangents.append(0.0); tangents.append(1.0)
	for k in rim.size() - 1:
		var a: int = rim[k]
		var b: int = rim[k + 1]
		index.append(a); index.append(base + k); index.append(b)
		index.append(b); index.append(base + k); index.append(base + k + 1)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_INDEX] = index
	return arrays


static func _terrain(heights: PackedFloat32Array, origin: Vector2, step: int) -> Array:
	return _grid(heights, 128 / step + 1, step, origin, 4.0 * step, 6.0)


static func _terrain_coarse(data: CityData, origin: Vector2) -> Array:
	var block := PackedFloat32Array()
	block.resize(17 * 17)
	var i0 := int((origin.x - data.x0) / 16.0)
	var j0 := int((origin.y - data.z0) / 16.0)
	for j in 17:
		for i in 17:
			block[j * 17 + i] = data.coarse[mini(j0 + j * 2, data.coarse_h - 1) * data.coarse_w + mini(i0 + i * 2, data.coarse_w - 1)]
	return _grid(block, 17, 1, origin, 32.0, 18.0)


# ------------------------------------------------------------------ streets
static func _point(pts: PackedVector3Array, dist: PackedFloat32Array, s: float) -> Vector3:
	var k := clampi(dist.bsearch(s) - 1, 0, pts.size() - 2)
	var span := dist[k + 1] - dist[k]
	return pts[k].lerp(pts[k + 1], clampf((s - dist[k]) / maxf(span, 0.001), 0.0, 1.0))


## Cross-section positions along a street: its own vertices, at least every `gap` metres.
static func _stations(dist: PackedFloat32Array, from: float, to: float, gap: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([from])
	for d in dist:
		if d <= out[-1] + 0.3 or d >= to - 0.3:
			continue
		while d - out[-1] > gap:
			out.append(out[-1] + gap)
		out.append(d)
	while to - out[-1] > gap:
		out.append(out[-1] + gap)
	out.append(to)
	return out


## Points and the sideways direction (to the right of travel) at each station, mitred at bends.
static func _frames(pts: PackedVector3Array, dist: PackedFloat32Array, stations: PackedFloat32Array) -> Array:
	var centre := PackedVector3Array()
	var right := PackedVector3Array()
	var total := dist[-1]
	for s in stations:
		var p := _point(pts, dist, s)
		var before := p - _point(pts, dist, maxf(s - 0.6, 0.0))
		var after := _point(pts, dist, minf(s + 0.6, total)) - p
		before.y = 0.0
		after.y = 0.0
		var a := before.normalized() if before.length_squared() > 1e-6 else after.normalized()
		var b := after.normalized() if after.length_squared() > 1e-6 else a
		var dir := (a + b).normalized()
		if dir.length_squared() < 0.5:
			dir = b
		var side := Vector3(-dir.z, 0.0, dir.x)
		var widen := 1.0 / maxf(dir.dot(b), 0.6)
		centre.append(p)
		right.append(side * widen)
	return [centre, right]


## A flat strip between offsets `left` and `right_` from the centre line.
static func _ribbon(mesh: MeshData, frames: Array, stations: PackedFloat32Array, left: float, right_: float, lift: float,
		size: Vector2, colour: Color, custom: Color) -> void:
	var c: PackedVector3Array = frames[0]
	var r: PackedVector3Array = frames[1]
	var up := Vector3(0, lift, 0)
	for i in c.size() - 1:
		var a := c[i] + r[i] * left + up
		var b := c[i] + r[i] * right_ + up
		var d := c[i + 1] + r[i + 1] * right_ + up
		var e := c[i + 1] + r[i + 1] * left + up
		mesh.quad(a, b, d, e, Vector2(left, stations[i]), Vector2(right_, stations[i]), Vector2(right_, stations[i + 1]),
				Vector2(left, stations[i + 1]), size, colour, custom)


## An upright strip at `offset` from the centre line, facing towards +right or -right.
static func _upright(mesh: MeshData, frames: Array, stations: PackedFloat32Array, offset: float, low: float, high: float,
		faces_right: bool, size: Vector2, colour: Color, custom: Color) -> void:
	var c: PackedVector3Array = frames[0]
	var r: PackedVector3Array = frames[1]
	for i in c.size() - 1:
		var a := c[i] + r[i] * offset
		var b := c[i + 1] + r[i + 1] * offset
		var ua := stations[i]
		var ub := stations[i + 1]
		if not faces_right:
			var swap := a
			a = b
			b = swap
			ua = stations[i + 1]
			ub = stations[i]
		mesh.quad(a + Vector3(0, low, 0), b + Vector3(0, low, 0), b + Vector3(0, high, 0), a + Vector3(0, high, 0),
				Vector2(ua, low), Vector2(ub, low), Vector2(ub, high), Vector2(ua, high), size, colour, custom)


static func _roads(data: CityData, bytes: PackedByteArray, lod: int, roads: MeshData, roofs: MeshData,
		solid: PackedVector3Array, streets: Array, heights: PackedFloat32Array, origin: Vector2, wires: MeshData,
		clutter: Dictionary) -> void:
	var at := 4
	var classes := data.classes
	for n in bytes.decode_u32(0):
		var cls := bytes[at]
		var flags := bytes[at + 1]
		var lanes := bytes[at + 2]
		var blocked := bytes[at + 3]
		var name_id := bytes.decode_u16(at + 4)
		var width := bytes.decode_float(at + 8)
		var walk := bytes.decode_float(at + 12)
		var trim_a := bytes.decode_float(at + 16)
		var trim_b := bytes.decode_float(at + 20)
		var count := bytes.decode_u16(at + 24)
		at += 26
		var raw := bytes.slice(at, at + count * 12).to_float32_array()
		at += count * 12
		var pts := PackedVector3Array()
		var dist := PackedFloat32Array()
		var total := 0.0
		for i in count:
			var p := Vector3(raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2])
			if not pts.is_empty():
				var d := Vector2(p.x - pts[-1].x, p.z - pts[-1].z).length()
				if d < 0.05:
					continue
				total += d
			pts.append(p)
			dist.append(total)
		if pts.size() < 2:
			continue
		var kind_name: String = classes[cls]
		var bridge := flags & 1 != 0
		var street_name: String = data.names[name_id]
		if lod == 2 and not bridge:
			continue
		var hw := width * 0.5
		var lift := 0.06 + (20 - cls) * 0.0015
		var major := 1.0 if kind_name in ["primary", "secondary", "trunk", "motorway"] else 0.0
		var colour := Color(1.0 if flags & 2 else 0.0, major, 0.0)
		var custom := Color(total, trim_a, trim_b, 0.0)
		var stations := _stations(dist, 0.0, total, 8.0 if lod == 0 else 24.0)
		var frames := _frames(pts, dist, stations)
		if flags & 4:
			_ribbon(roofs, frames, stations, -hw, hw, lift, Vector2(3.0, 0), Color(0.48, 0.4, 0.3), Color())
		else:
			_ribbon(roads, frames, stations, -hw, hw, lift, Vector2(hw, lanes), colour, custom)
		if lod == 0 and not bridge:
			# the carriageway is solid, so feet stay on the asphalt where it runs above the terrain
			var deck := MeshData.new()
			_ribbon(deck, frames, stations, -hw, hw, lift, Vector2.ZERO, Color(), Color())
			if walk >= 0.8 and not flags & 4:
				# pavements meet it with a short ramp that can be walked up
				var near_stations := _stations(dist, minf(trim_a, total), maxf(total - trim_b, minf(trim_a, total)), 6.0)
				var near_frames := _frames(pts, dist, near_stations)
				for side in [-1.0, 1.0]:
					if blocked & (2 if side > 0.0 else 1):
						continue
					_ramp(deck, near_frames, side * hw, side * (hw + 0.45), lift, 0.17)
					_ribbon(deck, near_frames, near_stations, minf(side * (hw + 0.45), side * (hw + walk)),
							maxf(side * (hw + 0.45), side * (hw + walk)), 0.17, Vector2.ZERO, Color(), Color())
			solid.append_array(deck.faces())
		if lod < 2:
			streets.append([street_name, pts, width, flags & 2 != 0, kind_name, walk, blocked, bridge])
		if lod == 0 and not flags & 4:
			StreetKit.dress(data, origin, streets[-1], dist, trim_a, trim_b, wires, clutter)

		if bridge:
			var orange := street_name == "Golden Gate Bridge"
			var concrete := Color(0.72, 0.2, 0.11) if orange else Color(0.66, 0.65, 0.62)
			var edge := hw + 0.35
			var layer := Vector2(1.0, 0.0)
			var deep := -5.0 if orange else -1.4
			_upright(roofs, frames, stations, -edge, deep, 0.06, false, layer, concrete, Color())
			_upright(roofs, frames, stations, edge, deep, 0.06, true, layer, concrete, Color())
			# underside: the same strip with left and right swapped faces downwards
			_ribbon(roofs, frames, stations, edge, -edge, deep, layer, concrete, Color())
			if lod < 2:
				for side in [-edge, edge]:
					# between the two directions of a divided road: a low concrete barrier, no railing
					if flags & 2 and side < 0.0:
						var grey := Color(0.55, 0.54, 0.5)
						_upright(roofs, frames, stations, side + 0.2, 0.0, 0.75, true, layer, grey, Color())
						_upright(roofs, frames, stations, side, 0.0, 0.75, false, layer, grey, Color())
						_ribbon(roofs, frames, stations, side, side + 0.2, 0.75, layer, grey, Color())
						continue
					_upright(roofs, frames, stations, side, 1.05, 1.18, true, layer, concrete, Color())
					_upright(roofs, frames, stations, side, 1.05, 1.18, false, layer, concrete, Color())
					var s := 0.0
					var gap := 0.55 if lod == 0 else 3.0
					while s < total:
						var thick := 0.07 if lod == 0 else 0.18
						var f := _frames(pts, dist, PackedFloat32Array([s, minf(s + thick, total)]))
						var posts := PackedFloat32Array([s, s + thick])
						_upright(roofs, f, posts, side, 0.0, 1.05, true, layer, concrete, Color())
						_upright(roofs, f, posts, side, 0.0, 1.05, false, layer, concrete, Color())
						s += gap
			# piers down to the ground (bridges over water have their own towers)
			var s := 16.0
			while s < total:
				var p := _point(pts, dist, s)
				var ground := _height(heights, origin, p.x, p.z)
				if ground > -1.0 and p.y - ground > 5.0:
					_box(roofs, Vector3(p.x, (ground + p.y + deep) * 0.5, p.z), Vector3(1.8, p.y + deep - ground + 1.0, 1.8), concrete)
					if lod == 0:
						_box_faces(solid, Vector3(p.x, (ground + p.y) * 0.5, p.z), Vector3(1.8, p.y - ground, 1.8))
				s += 34.0
			if lod == 0:
				var deck := MeshData.new()
				_ribbon(deck, frames, stations, -edge, edge, lift, Vector2.ZERO, Color(), Color())
				_upright(deck, frames, stations, -edge, 0.0, 1.2, true, Vector2.ZERO, Color(), Color())
				_upright(deck, frames, stations, edge, 0.0, 1.2, false, Vector2.ZERO, Color(), Color())
				solid.append_array(deck.faces())
			continue

		if lod != 0 or walk < 0.8 or flags & 4:
			continue
		var from := trim_a
		var to := total - trim_b
		if to - from < 1.5:
			continue
		var inner := _stations(dist, from, to, 6.0)
		var f2 := _frames(pts, dist, inner)
		var paving := Color(total, 0.0, 0.0, 2.0)
		var kerb := Color(total, 0.0, 0.0, 3.0)
		for side in [-1.0, 1.0]:
			if blocked & (2 if side > 0.0 else 1):
				continue
			var a: float = side * hw
			var b: float = side * (hw + walk)
			_ribbon(roads, f2, inner, minf(a, b), maxf(a, b), 0.17, Vector2.ZERO, Color.BLACK, paving)
			_upright(roads, f2, inner, a, 0.0, 0.17, side < 0.0, Vector2.ZERO, Color.BLACK, kerb)
			_upright(roads, f2, inner, b, -0.3, 0.17, side > 0.0, Vector2.ZERO, Color.BLACK, kerb)


## A sloping strip from offset `inner` (height `low`) to offset `outer` (height `high`).
static func _ramp(mesh: MeshData, frames: Array, inner: float, outer: float, low: float, high: float) -> void:
	var c: PackedVector3Array = frames[0]
	var r: PackedVector3Array = frames[1]
	for i in c.size() - 1:
		var a := c[i] + r[i] * inner + Vector3(0, low, 0)
		var b := c[i] + r[i] * outer + Vector3(0, high, 0)
		var d := c[i + 1] + r[i + 1] * outer + Vector3(0, high, 0)
		var e := c[i + 1] + r[i + 1] * inner + Vector3(0, low, 0)
		if inner > outer:
			var swap := a
			a = b
			b = swap
			swap = e
			e = d
			d = swap
		mesh.quad(a, b, d, e, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color(), Color())


static func _height(h: PackedFloat32Array, origin: Vector2, x: float, z: float) -> float:
	var i := clampi(int((x - origin.x) / 4.0), 0, 128)
	var j := clampi(int((z - origin.y) / 4.0), 0, 128)
	return h[j * 129 + i]


static func _box(mesh: MeshData, c: Vector3, size: Vector3, colour: Color) -> void:
	var h := size * 0.5
	var corners := [Vector2(-h.x, h.z), Vector2(h.x, h.z), Vector2(h.x, -h.z), Vector2(-h.x, -h.z)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var w := a.distance_to(b)
		mesh.quad(c + Vector3(a.x, -h.y, a.y), c + Vector3(b.x, -h.y, b.y), c + Vector3(b.x, h.y, b.y), c + Vector3(a.x, h.y, a.y),
				Vector2.ZERO, Vector2(w, 0), Vector2(w, size.y), Vector2(0, size.y), Vector2(1, 0), colour, Color())


static func _box_faces(out: PackedVector3Array, c: Vector3, size: Vector3) -> void:
	var m := MeshData.new()
	_box(m, c, size, Color())
	out.append_array(m.faces())


static func _paths(bytes: PackedByteArray, roads: MeshData, roofs: MeshData) -> void:
	var at := 4
	for n in bytes.decode_u32(0):
		var paved := bytes[at]
		var count := bytes.decode_u16(at + 2)
		var width := bytes.decode_float(at + 4)
		at += 8
		var raw := bytes.slice(at, at + count * 12).to_float32_array()
		at += count * 12
		var pts := PackedVector3Array()
		var dist := PackedFloat32Array()
		var total := 0.0
		for i in count:
			var p := Vector3(raw[i * 3], raw[i * 3 + 1], raw[i * 3 + 2])
			if not pts.is_empty():
				var d := Vector2(p.x - pts[-1].x, p.z - pts[-1].z).length()
				if d < 0.05:
					continue
				total += d
			pts.append(p)
			dist.append(total)
		if pts.size() < 2:
			continue
		var stations := _stations(dist, 0.0, total, 4.0)
		var frames := _frames(pts, dist, stations)
		if paved >= 2:
			# rails: two steel strips, plus the cable slot on cable car lines
			var steel := Color(0.38, 0.37, 0.36)
			for offset in ([-width * 0.5, width * 0.5, 0.0] if paved == 2 else [-width * 0.5, width * 0.5]):
				_ribbon(roofs, frames, stations, offset - 0.045, offset + 0.045, 0.19, Vector2(9.0, 0),
						steel if offset != 0.0 else Color(0.08, 0.08, 0.08), Color())
		elif paved == PAVED_PATH:
			_ribbon(roads, frames, stations, -width * 0.5, width * 0.5, 0.13, Vector2.ZERO, Color.BLACK, Color(total, 0, 0, 2.0))
		else:
			_ribbon(roofs, frames, stations, -width * 0.5, width * 0.5, 0.12, Vector2(3.0, 0), Color(0.5, 0.41, 0.3), Color())


static func _crossings(bytes: PackedByteArray, roads: MeshData) -> void:
	var f := bytes.to_float32_array()
	for i in f.size() / 5:
		var p := Vector3(f[i * 5], f[i * 5 + 1], f[i * 5 + 2])
		var yaw := f[i * 5 + 3]
		var hw := f[i * 5 + 4] * 0.5 - 0.3
		var along := Vector3(sin(yaw), 0, cos(yaw)) * 1.5
		var side := Vector3(-along.z, 0, along.x).normalized() * hw
		var up := Vector3(0, 0.1, 0)
		roads.quad(p - side - along + up, p + side - along + up, p + side + along + up, p - side + along + up,
				Vector2(-hw, 0), Vector2(hw, 0), Vector2(hw, 3), Vector2(-hw, 3), Vector2(hw, 0), Color.BLACK, Color(3, 0, 0, 1))


# ------------------------------------------------------------------ street furniture as instance buffers
static func _push(buffer: PackedFloat32Array, basis: Basis, origin: Vector3, colour: Color, use_colour: bool) -> void:
	buffer.append(basis.x.x); buffer.append(basis.y.x); buffer.append(basis.z.x); buffer.append(origin.x)
	buffer.append(basis.x.y); buffer.append(basis.y.y); buffer.append(basis.z.y); buffer.append(origin.y)
	buffer.append(basis.x.z); buffer.append(basis.y.z); buffer.append(basis.z.z); buffer.append(origin.z)
	if use_colour:
		buffer.append(colour.r); buffer.append(colour.g); buffer.append(colour.b); buffer.append(colour.a)


static func _instances(bytes: PackedByteArray, stride: int, scale: float) -> PackedFloat32Array:
	var f := bytes.to_float32_array()
	var out := PackedFloat32Array()
	for i in f.size() / stride:
		var k := i * stride
		# signals store their kind (lights or stop sign) after the yaw
		if stride == 5 and f[k + 4] > 0.5:
			continue
		var basis := Basis(Vector3.UP, f[k + 3]).scaled(Vector3.ONE * scale)
		_push(out, basis, Vector3(f[k], f[k + 1], f[k + 2]), Color(), false)
	return out


const CAR_PAINT := [Color(0.85, 0.86, 0.87), Color(0.05, 0.05, 0.06), Color(0.42, 0.44, 0.47), Color(0.62, 0.64, 0.66),
		Color(0.55, 0.05, 0.05), Color(0.06, 0.16, 0.38), Color(0.9, 0.9, 0.88), Color(0.16, 0.17, 0.18),
		Color(0.04, 0.2, 0.14), Color(0.45, 0.3, 0.15), Color(0.7, 0.72, 0.74), Color(0.75, 0.55, 0.05)]


## Instance buffers for parked cars: [cell][body shape], cells being 128 m squares so detail can change with distance.
## Low graphics keep every second car (instance thinning, a cheap density LOD).
static func _cars(bytes: PackedByteArray, origin: Vector2, detail_level := 1) -> Dictionary:
	var f := bytes.to_float32_array()
	var out := {}
	for i in f.size() / 6:
		var k := i * 6
		if detail_level == 0 and i % 2 == 1:
			continue
		var basis := Basis(Vector3.UP, f[k + 3]) * Basis(Vector3.RIGHT, -f[k + 4])
		var size := 0.96 + 0.08 * fposmod(f[k] * 0.713, 1.0)
		var shape := int(fposmod(f[k] * 1.37 + f[k + 2] * 2.11, 1.0) * 100.0)
		shape = 0 if shape < 45 else (1 if shape < 75 else 2)
		var cell := _cell(origin, f[k], f[k + 2])
		if not out.has(cell):
			out[cell] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
		var buffer: PackedFloat32Array = out[cell][shape]
		_push(buffer, basis * Basis.from_scale(Vector3(1.0, size, size)), Vector3(f[k], f[k + 1], f[k + 2]), CAR_PAINT[int(f[k + 5]) % 12], true)
		out[cell][shape] = buffer
	return out


static func _cell(origin: Vector2, x: float, z: float) -> int:
	return clampi(int((x - origin.x) / 128.0), 0, 3) + 4 * clampi(int((z - origin.y) / 128.0), 0, 3)


## Instance buffers for trees: [cell][species]; only the near level is split into cells.
## Low graphics halve the near trees and keep a quarter of the middle-distance ones.
static func _trees(data: CityData, bytes: PackedByteArray, lod: int, origin: Vector2, detail_level := 1) -> Dictionary:
	var f := bytes.to_float32_array()
	var out := {}
	var tea_garden := data.latlon_to_world(37.7701, -122.4704)
	var japantown := data.latlon_to_world(37.7852, -122.4300)
	for i in f.size() / 5:
		var k := i * 5
		# thin out the woods in the middle distance
		if lod == 1 and i % 2 == 1:
			continue
		if detail_level == 0 and ((lod == 1 and i % 4 == 2) or (lod == 0 and i % 2 == 1)):
			continue
		var kind := int(f[k + 4])
		var scale := f[k + 3] * (1.25 if lod == 1 else 1.0)
		var basis := Basis(Vector3.UP, fposmod(f[k] * 2.3 + f[k + 2], TAU)).scaled(Vector3.ONE * scale)
		var cell := _cell(origin, f[k], f[k + 2]) if lod == 0 else 0
		if not out.has(cell):
			var fresh: Array = []
			for n in PropMeshes.TREE_KINDS:
				fresh.append(PackedFloat32Array())
			out[cell] = fresh
		# cherry trees: the Japanese Tea Garden and the streets of Japantown
		var spot := Vector2(f[k], f[k + 2])
		if kind != 4 and ((spot.distance_squared_to(tea_garden) < 130.0 * 130.0 and i % 5 < 3)
				or spot.distance_squared_to(japantown) < 230.0 * 230.0):
			kind = 5
			scale = 0.75 + 0.35 * fposmod(f[k] * 0.37, 1.0)
			basis = Basis(Vector3.UP, fposmod(f[k] * 2.3 + f[k + 2], TAU)).scaled(Vector3.ONE * scale)
		var buffer: PackedFloat32Array = out[cell][kind]
		_push(buffer, basis, Vector3(f[k], f[k + 1] - 0.15, f[k + 2]), Color(), false)
		out[cell][kind] = buffer
	return out
