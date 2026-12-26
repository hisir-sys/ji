@tool
class_name SFLandmarks
extends Node3D
## The structures that building footprints cannot describe: the two great bridges and Sutro Tower.
## Everything else (Transamerica, City Hall, Coit Tower...) comes from the real building shapes.

const GG_ORANGE := Color(0.62, 0.13, 0.06)

var _data: CityData
var _gg: Array = []       # [z, x, y] south to north
var _bay: Array = []      # [s, point] west to east


func build(data: CityData) -> void:
	_data = data
	for child in get_children():
		child.free()
	_golden_gate()
	_bay_bridge()
	_sutro()


static func _paint(colour: Color, rough := 0.55, metal := 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	return m


static func _box(st: SurfaceTool, centre: Vector3, size: Vector3, basis: Basis) -> void:
	var h := size * 0.5
	var faces := [[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
			[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
			[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c := n * h
		var p := [c - u * h - v * h, c + u * h - v * h, c + u * h + v * h, c - u * h + v * h]
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_normal(basis * n)
			st.add_vertex(centre + basis * p[i])


static func _tool() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _emit(st: SurfaceTool, material: Material, name_: String) -> void:
	var m := MeshInstance3D.new()
	m.name = name_
	st.set_material(material)
	m.mesh = st.commit()
	add_child(m)


func _solid(centre: Vector3, size: Vector3, basis: Basis) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.transform = Transform3D(basis, centre)
	add_child(body)


# ------------------------------------------------------------------ Golden Gate
func gg_deck(z: float) -> Vector3:
	var sum_x := 0.0
	var best_y := -INF
	var n := 0
	var reach := 30.0
	while n == 0 and reach < 2000.0:
		for p in _data.bridges.gg:
			if absf(p[2] - z) < reach:
				sum_x += p[0]
				best_y = maxf(best_y, p[1])
				n += 1
		reach *= 2.0
	return Vector3(sum_x / n, best_y, z) if n else Vector3(0, 65, z)


func _golden_gate() -> void:
	if _data.bridges.gg.is_empty():
		return
	var south := gg_deck(_data.latlon_to_world(37.81413, -122.47780).y)
	var north := gg_deck(_data.latlon_to_world(37.82550, -122.47915).y)
	var axis := Vector3(north.x - south.x, 0, north.z - south.z).normalized()
	var across := Vector3(-axis.z, 0, axis.x)
	var basis := Basis(across, Vector3.UP, -axis)
	var steel := _paint(GG_ORANGE)
	var towers := _tool()
	var top := 227.0
	for tower in [south, north]:
		var foot := Vector3(tower.x, 0, tower.z)
		for side in [-13.7, 13.7]:
			# the legs step in as they rise, the Art Deco setbacks
			for seg in [[-8.0, tower.y - 6.0, 9.6, 15.0], [tower.y - 6.0, 112.0, 8.4, 12.6], [112.0, 155.0, 7.4, 11.0],
					[155.0, 194.0, 6.4, 9.6], [194.0, top, 5.4, 8.4]]:
				var c: Vector3 = foot + across * side + Vector3(0, (seg[0] + seg[1]) * 0.5, 0)
				var size := Vector3(seg[2], seg[1] - seg[0], seg[3])
				_box(towers, c, size, basis)
				# raised ribs on the faces
				for rib in [-0.3, 0.0, 0.3]:
					_box(towers, c + across * rib * size.x, Vector3(0.5, size.y, size.z + 0.5), basis)
				_solid(c, size, basis)
		for brace in [[108.0, 11.0], [152.0, 9.0], [191.0, 8.0], [222.0, 10.0], [tower.y - 9.0, 6.0]]:
			_box(towers, foot + Vector3(0, brace[0], 0), Vector3(27.4, brace[1], 6.0), basis)
			_box(towers, foot + Vector3(0, brace[0] - brace[1] * 0.5 - 1.0, 0), Vector3(20.0, 2.0, 5.0), basis)
		# X bracing below the deck
		for k in 2:
			var y0: float = 4.0 + k * (tower.y - 14.0) * 0.5
			var y1: float = 4.0 + (k + 1) * (tower.y - 14.0) * 0.5
			var diag := Vector2(22.0, y1 - y0)
			for dir in [-1.0, 1.0]:
				_box(towers, foot + Vector3(0, (y0 + y1) * 0.5, 0), Vector3(diag.length(), 2.2, 2.2),
						basis * Basis(Vector3.BACK, dir * diag.angle()))
	_emit(towers, steel, "GoldenGateTowers")

	var piers := _tool()
	for tower in [south, north]:
		_box(piers, Vector3(tower.x, 1.0, tower.z), Vector3(48.0, 12.0, 34.0), basis)
	_emit(piers, _paint(Color(0.55, 0.53, 0.49), 0.9, 0.0), "GoldenGatePiers")

	var cables := _tool()
	for side in [-13.7, 13.7]:
		var offset: Vector3 = across * side
		var end_s := gg_deck(south.z - axis.z * 343.0)
		var end_n := gg_deck(north.z + axis.z * 343.0)
		var span := south.distance_to(north)
		var sag := (south.y + north.y) * 0.5 + 4.0
		_cable(cables, end_s + offset, Vector3(south.x, top, south.z) + offset, 14.0, south.y, offset)
		_cable_main(cables, south, north, offset, top, sag, int(span / 15.2))
		_cable(cables, Vector3(north.x, top, north.z) + offset, end_n + offset, 14.0, north.y, offset)
	_emit(cables, steel, "GoldenGateCables")


## A side span: from tower top down to the anchorage with a little sag, with hangers to the deck.
func _cable(st: SurfaceTool, a: Vector3, b: Vector3, sag: float, deck_y: float, _offset: Vector3) -> void:
	var steps := maxi(2, int(a.distance_to(b) / 15.2))
	var last := a
	for i in range(1, steps + 1):
		var u := float(i) / steps
		var p := a.lerp(b, u) - Vector3(0, sag * 4.0 * u * (1.0 - u), 0)
		PropMeshes._cylinder(st, last, p, 0.47, 0.47, 6)
		var low := lerpf(deck_y, minf(a.y, b.y), u if a.y > b.y else 1.0 - u)
		if i < steps and p.y - low > 1.5:
			PropMeshes._cylinder(st, p, Vector3(p.x, low, p.z), 0.09, 0.09, 4)
		last = p


func _cable_main(st: SurfaceTool, a: Vector3, b: Vector3, offset: Vector3, top: float, sag: float, steps: int) -> void:
	var last := Vector3(a.x, top, a.z) + offset
	for i in range(1, steps + 1):
		var u := float(i) / steps
		var x := lerpf(a.x, b.x, u)
		var z := lerpf(a.z, b.z, u)
		var p := Vector3(x, sag + (top - sag) * pow(2.0 * u - 1.0, 2.0), z) + offset
		PropMeshes._cylinder(st, last, p, 0.47, 0.47, 6)
		var deck := gg_deck(z).y
		if i < steps and p.y - deck > 1.0:
			PropMeshes._cylinder(st, p, Vector3(p.x, deck, p.z), 0.09, 0.09, 4)
		last = p


# ------------------------------------------------------------------ Bay Bridge, western suspension spans
func _bay_point(s: float) -> Vector3:
	for i in _bay.size() - 1:
		if s <= _bay[i + 1][0]:
			var f: float = clampf((s - _bay[i][0]) / maxf(_bay[i + 1][0] - _bay[i][0], 0.01), 0.0, 1.0)
			return _bay[i][1].lerp(_bay[i + 1][1], f)
	return _bay[-1][1]


func _bay_bridge() -> void:
	var raw: Array = _data.bridges.bay
	if raw.size() < 4:
		return
	var bins := {}
	for p in raw:
		var k := int(floor(p[0] / 90.0))
		if not bins.has(k):
			bins[k] = []
		bins[k].append(Vector3(p[0], p[1], p[2]))
	var keys := bins.keys()
	keys.sort()
	_bay = []
	var total := 0.0
	var previous := Vector3.ZERO
	for k in keys:
		var sum := Vector3.ZERO
		var high := -INF
		for p in bins[k]:
			sum += p
			high = maxf(high, p.y)
		var c: Vector3 = sum / bins[k].size()
		c.y = high
		if not _bay.is_empty():
			total += Vector2(c.x - previous.x, c.z - previous.z).length()
		_bay.append([total, c])
		previous = c

	var steel := _paint(Color(0.45, 0.5, 0.52), 0.5, 0.35)
	var st := _tool()
	var at := func(f: float) -> Vector3: return _bay_point(total * f / 2824.0)
	var axis_at := func(f: float) -> Vector3:
		var d: Vector3 = _bay_point(total * f / 2824.0 + 20.0) - _bay_point(total * f / 2824.0 - 20.0)
		return Vector3(d.x, 0, d.z).normalized()
	var top := 156.0
	for f in [354.0, 1058.0, 1766.0, 2470.0]:
		var foot: Vector3 = at.call(f)
		var axis: Vector3 = axis_at.call(f)
		var across := Vector3(-axis.z, 0, axis.x)
		var basis := Basis(across, Vector3.UP, -axis)
		for side in [-12.0, 12.0]:
			var c: Vector3 = Vector3(foot.x, top * 0.5 - 2.0, foot.z) + across * side
			_box(st, c, Vector3(4.6, top + 4.0, 7.0), basis)
			_solid(c, Vector3(4.6, top + 4.0, 7.0), basis)
		var y := 8.0
		while y < top - 20.0:
			var h := 26.0
			var diag := Vector2(20.0, h)
			if y + h < foot.y - 12.0 or y > foot.y + 8.0:
				for dir in [-1.0, 1.0]:
					_box(st, Vector3(foot.x, y + h * 0.5, foot.z), Vector3(diag.length(), 1.4, 1.4), basis * Basis(Vector3.BACK, dir * diag.angle()))
				_box(st, Vector3(foot.x, y + h, foot.z), Vector3(22.0, 1.8, 2.0), basis)
			y += h
		_box(st, Vector3(foot.x, top - 2.0, foot.z), Vector3(28.0, 6.0, 6.0), basis)
		_box(st, Vector3(foot.x, 1.0, foot.z), Vector3(34.0, 10.0, 20.0), basis)

	var mid: Vector3 = at.call(1412.0)
	var mid_axis: Vector3 = axis_at.call(1412.0)
	var mid_basis := Basis(Vector3(-mid_axis.z, 0, mid_axis.x), Vector3.UP, -mid_axis)
	_box(st, Vector3(mid.x, (mid.y + 14.0) * 0.5, mid.z), Vector3(30.0, mid.y + 14.0, 24.0), mid_basis)

	for side in [-12.0, 12.0]:
		for span in [[0.0, 354.0, 0], [354.0, 1058.0, 1], [1058.0, 1412.0, 2], [1412.0, 1766.0, 3], [1766.0, 2470.0, 1], [2470.0, 2824.0, 4]]:
			var steps := int((span[1] - span[0]) / 11.0)
			var last := Vector3.ZERO
			for i in steps + 1:
				var u := float(i) / steps
				var f: float = lerpf(span[0], span[1], u)
				var deck: Vector3 = at.call(f)
				var axis: Vector3 = axis_at.call(f)
				var y := 0.0
				match span[2]:
					0: y = lerpf(deck.y + 1.0, top, u * u)
					1: y = deck.y + 6.0 + (top - deck.y - 6.0) * pow(2.0 * u - 1.0, 2.0)
					2: y = lerpf(top, deck.y + 13.0, 1.0 - pow(1.0 - u, 2.0))
					3: y = lerpf(deck.y + 13.0, top, u * u)
					4: y = lerpf(top, deck.y + 1.0, 1.0 - pow(1.0 - u, 2.0))
				var p: Vector3 = Vector3(deck.x, y, deck.z) + Vector3(-axis.z, 0, axis.x) * side
				if i > 0:
					PropMeshes._cylinder(st, last, p, 0.36, 0.36, 5)
					if y - deck.y > 2.0:
						PropMeshes._cylinder(st, p, Vector3(p.x, deck.y, p.z), 0.08, 0.08, 4)
				last = p
	_emit(st, steel, "BayBridge")


# ------------------------------------------------------------------ Sutro Tower
func _sutro() -> void:
	var at := _data.latlon_to_world(37.7552, -122.4528)
	var ground := _data.ground_height(at.x, at.y)
	var red := _tool()
	var white := _tool()
	# [height, distance of the three legs from the centre]
	var profile := [[0.0, 27.0], [45.0, 22.0], [90.0, 16.5], [135.0, 11.5], [180.0, 9.0], [208.0, 10.5], [235.0, 15.0]]
	var corner := func(k: int, level: int) -> Vector3:
		var a := TAU * k / 3.0 + 0.5
		return Vector3(at.x + cos(a) * profile[level][1], ground + profile[level][0], at.y + sin(a) * profile[level][1])
	for level in profile.size() - 1:
		var st := red if level % 2 == 0 else white
		for k in 3:
			var a: Vector3 = corner.call(k, level)
			var b: Vector3 = corner.call(k, level + 1)
			PropMeshes._cylinder(st, a, b, 1.5, 1.4, 8)
			var next_a: Vector3 = corner.call((k + 1) % 3, level)
			var next_b: Vector3 = corner.call((k + 1) % 3, level + 1)
			PropMeshes._cylinder(st, a, next_b, 0.22, 0.22, 4)
			PropMeshes._cylinder(st, next_a, b, 0.22, 0.22, 4)
			PropMeshes._cylinder(st, b, next_b, 0.6, 0.6, 6)
	var last := profile.size() - 1
	for k in 3:
		var a: Vector3 = corner.call(k, last)
		var tip := a + Vector3(0, 62.0, 0)
		PropMeshes._cylinder(red, a, a + Vector3(0, 30.0, 0), 1.1, 0.9, 8)
		PropMeshes._cylinder(white, a + Vector3(0, 30.0, 0), tip, 0.9, 0.35, 8)
	_emit(red, _paint(Color(0.55, 0.07, 0.04)), "SutroRed")
	_emit(white, _paint(Color(0.82, 0.82, 0.8)), "SutroWhite")
