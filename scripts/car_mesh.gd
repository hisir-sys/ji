class_name SFCarMesh
extends RefCounted
## Builds smooth bodies, wheels and cabins from a short description (the motorbike and bicycle meshes
## still use these builders; every car is now a real .glb asset - see SFVehicleSpecs).
## A vehicle faces +Z, stands on y = 0 and is described by side-profile curves:
##   top   [z, y] bonnet, belt line and boot, tail to nose
##   roof  [z, y] glasshouse outline, from the foot of the rear window to the foot of the windscreen

# cross-section of the lower body: [share of half width, share of height from sill to belt, lift in metres]
const SECTION := [[0.0, 0.0, 0.0], [0.80, 0.0, 0.0], [0.93, 0.05, 0.0], [0.985, 0.20, 0.0], [1.0, 0.46, 0.0],
		[0.995, 0.70, 0.0], [0.965, 0.88, 0.0], [0.90, 1.0, -0.012], [0.73, 1.0, 0.012], [0.40, 1.0, 0.03], [0.0, 1.0, 0.038]]


class Surfaces:
	var tools := {}
	var mats: Dictionary

	func _init(mats_: Dictionary) -> void:
		mats = mats_

	func tool_(key: String) -> SurfaceTool:
		if not tools.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[key] = st
		return tools[key]

	func vert(st: SurfaceTool, p: Vector3) -> void:
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(p.x, p.z))
		st.add_vertex(p)

	## Corners clockwise as seen from outside.
	func quad(key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, group := 0) -> void:
		var st := tool_(key)
		st.set_smooth_group(group)
		for tri in [[a, b, c], [a, c, d]]:
			if (tri[1] - tri[0]).cross(tri[2] - tri[0]).length_squared() < 1e-10:
				continue
			for p in tri:
				vert(st, p)

	func commit() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for key in tools:
			var st: SurfaceTool = tools[key]
			st.generate_normals()
			st.set_material(mats[key])
			st.commit(mesh)
		return mesh


## Smooth curve through [z, y] points (Catmull-Rom, clamped so it does not overshoot).
static func curve(points: Array, z: float) -> float:
	var n := points.size()
	if z <= points[0][0]:
		return points[0][1]
	for i in n - 1:
		if z <= points[i + 1][0]:
			var p1: Array = points[i]
			var p2: Array = points[i + 1]
			var p0: Array = points[maxi(i - 1, 0)]
			var p3: Array = points[mini(i + 2, n - 1)]
			var h: float = maxf(p2[0] - p1[0], 0.001)
			var t: float = (z - p1[0]) / h
			var m1: float = (p2[1] - p0[1]) / maxf(p2[0] - p0[0], 0.001) * h
			var m2: float = (p3[1] - p1[1]) / maxf(p3[0] - p1[0], 0.001) * h
			var t2 := t * t
			var t3 := t2 * t
			var y: float = (2 * t3 - 3 * t2 + 1) * p1[1] + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * p2[1] + (t3 - t2) * m2
			return clampf(y, minf(p1[1], p2[1]) - 0.02, maxf(p1[1], p2[1]) + 0.02)
	return points[-1][1]


static func _stations(spec: Dictionary, lod: int, extra: Array, from: float, to: float) -> Array:
	var zs: Array = [from, to]
	zs.append_array(extra)
	var step: float = [0.07, 0.16, 0.55][lod]
	var z := from + step
	while z < to:
		zs.append(z)
		z += step
	zs.sort()
	var out: Array = []
	for v in zs:
		if v >= from and v <= to and (out.is_empty() or v - out[-1] > 0.018):
			out.append(v)
	out[-1] = to
	return out


## [ring of right-hand points, belt height] at station z.
static func _ring(spec: Dictionary, z: float) -> Array:
	var long: float = spec.length * 0.5
	var wheel: float = spec.wheel
	var arch := wheel + 0.065
	var nose: float = clampf((long - z) / 0.5, 0.0, 1.0)
	var tail: float = clampf((long + z) / 0.5, 0.0, 1.0)
	var w: float = spec.half
	w *= 1.0 - float(spec.get("nose_taper", 0.14)) * pow(1.0 - nose, 2.2)
	w *= 1.0 - float(spec.get("tail_taper", 0.09)) * pow(1.0 - tail, 2.2)
	var belt := curve(spec.top, z)
	var low: float = spec.get("clearance", 0.2)
	low += 0.14 * pow(1.0 - minf(nose, tail), 2.0)
	var flare := 0.0
	for a in [-float(spec.axle), float(spec.axle)]:
		var d := absf(z - a)
		if d < arch:
			low = maxf(low, wheel + sqrt(arch * arch - d * d))
		var near := clampf(1.0 - d / (arch + 0.25), 0.0, 1.0)
		flare = maxf(flare, near)
	belt = maxf(belt, low + 0.09)
	w += float(spec.get("flare", 0.025)) * sqrt(flare)
	var ring: Array = []
	for s in SECTION:
		# the sides pull in a little towards the sill and the shoulder
		ring.append(Vector3(w * s[0], lerpf(low, belt, s[1]) + s[2], z))
	return [ring, belt]


static func _mirror(p: Vector3) -> Vector3:
	return Vector3(-p.x, p.y, p.z)


## One strip between two rings, on both sides of the car.
static func _band(s: Surfaces, key: String, a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, group: int) -> void:
	s.quad(key, a0, b0, b1, a1, group)
	s.quad(key, _mirror(a0), _mirror(a1), _mirror(b1), _mirror(b0), group)


static func build(spec: Dictionary, lod: int, mats: Dictionary, wheels: bool, open_cabin := false) -> ArrayMesh:
	var s := Surfaces.new(mats)
	var long: float = spec.length * 0.5
	var roof: Array = spec.roof
	var cab_from: float = roof[0][0]
	var cab_to: float = roof[-1][0]
	var arch: float = spec.wheel + 0.065
	var extra: Array = [cab_from, cab_to, -long + 0.3, long - 0.32]
	for a in [-float(spec.axle), float(spec.axle)]:
		for i in [13, 7, 3][lod]:
			extra.append(a - arch * cos(PI * i / ([13, 7, 3][lod] - 1)))
	for p in spec.top:
		extra.append(p[0])
	var zs := _stations(spec, lod, extra, -long + 0.09, long - 0.09)
	var rings: Array = []
	for z in zs:
		rings.append(_ring(spec, z)[0])
	var cladding: bool = spec.get("cladding", false)

	for k in rings.size() - 1:
		var a: Array = rings[k]
		var b: Array = rings[k + 1]
		var zm: float = (zs[k] + zs[k + 1]) * 0.5
		var in_cab := zm > cab_from + 0.05 and zm < cab_to - 0.02
		for i in SECTION.size() - 1:
			if i == 0:
				_band(s, "dark", a[0], a[1], b[0], b[1], 1)
				continue
			if i >= 7 and in_cab and open_cabin:
				continue
			var key := "paint"
			if i == 1 or i == 2 and cladding:
				key = "dark"
			if (i == 5 or i == 6) and zm > long - 0.27:
				key = "head"
			elif (i == 5 or i == 6) and zm < -long + 0.24:
				key = "tail"
			if spec.get("bed", false) and i >= 8 and zm < cab_from - 0.1 and zm > -long + 0.16:
				continue
			_band(s, key, a[i], a[i + 1], b[i], b[i + 1], 0 if i < 6 else 2)

	# rounded nose and tail: the end ring drawn in towards its middle
	for end in [0, rings.size() - 1]:
		var dir := -1.0 if end == 0 else 1.0
		var ring: Array = rings[end]
		var centre := Vector3(0, (ring[0].y + ring[-1].y) * 0.5, ring[0].z)
		var prev: Array = ring
		for step in [[0.92, 0.055], [0.72, 0.085], [0.4, 0.09], [0.0, 0.09]]:
			var next: Array = []
			for p in ring:
				next.append(Vector3(p.x * (step[0] * 0.55 + 0.45 if step[0] > 0.0 else 0.0), centre.y + (p.y - centre.y) * step[0], centre.z + dir * step[1]))
			for i in ring.size() - 1:
				var key := "paint"
				if dir > 0.0 and step[0] < 0.8 and step[0] > 0.0 and spec.get("grille", true) and i >= 3 and i <= 4:
					key = "dark"
				# the lower lip of the bumper, the same all the way across
				if i < 3:
					key = "dark"
				if end == 0:
					_band(s, key, next[i], next[i + 1], prev[i], prev[i + 1], 0)
				else:
					_band(s, key, prev[i], prev[i + 1], next[i], next[i + 1], 0)
			prev = next

	_glasshouse(s, spec, lod)

	for a in [-float(spec.axle), float(spec.axle)]:
		_arch(s, spec, a, lod)
	if lod < 2:
		_details(s, spec, lod)
	if open_cabin:
		_interior(s, spec)
	if wheels:
		for x in [-1.0, 1.0]:
			for a in [-float(spec.axle), float(spec.axle)]:
				wheel(s, Vector3(x * (float(spec.half) - 0.14), spec.wheel, a), x, spec.wheel, 0.25, lod)
	return s.commit()


static func _glasshouse(s: Surfaces, spec: Dictionary, lod: int) -> void:
	var roof: Array = spec.roof
	var from: float = roof[0][0]
	var to: float = roof[-1][0]
	var high := 0.0
	for p in roof:
		high = maxf(high, p[1])
	# where the roof panel starts and ends; glass runs outside this
	var panel_from := to
	var panel_to := from
	for p in roof:
		if p[1] > high - float(spec.get("roof_drop", 0.09)):
			panel_from = minf(panel_from, p[0])
			panel_to = maxf(panel_to, p[0])
	var pillars: Array = spec.get("pillars", [-0.2])
	var extra: Array = [panel_from, panel_to]
	for p in pillars:
		extra.append_array([p - 0.05, p + 0.05])
	var zs := _stations(spec, lod, extra, from, to)
	var rows: Array = []
	for z in zs:
		var belt: float = _ring(spec, z)[1]
		var top: float = maxf(curve(roof, z), belt + 0.012)
		var lean := clampf((top - belt) / 0.55, 0.0, 1.0)
		var w: float = spec.half
		var low_w := w * 0.895
		var top_w := w * (0.895 - float(spec.get("tumblehome", 0.2)) * lean)
		rows.append([Vector3(low_w, belt - 0.015, z), Vector3(lerpf(low_w, top_w, 0.55) + 0.012 * lean, lerpf(belt, top, 0.55), z),
				Vector3(top_w, top - 0.055 * lean, z), Vector3(top_w - 0.07 * lean, top, z), Vector3(w * 0.34, top + 0.028 * lean, z), Vector3(0, top + 0.035 * lean, z)])
	var roof_key: String = spec.get("roof_key", "paint")
	for k in rows.size() - 1:
		var a: Array = rows[k]
		var b: Array = rows[k + 1]
		var zm: float = (zs[k] + zs[k + 1]) * 0.5
		var pillar := false
		for p in pillars:
			pillar = pillar or absf(zm - p) < 0.05
		var blind: bool = spec.has("blind_to") and zm < float(spec.blind_to)
		var side := "paint" if blind else ("dark" if pillar else "glass")
		var screen := zm > panel_to or zm < panel_from and not blind
		for i in 2:
			_band(s, side, a[i], a[i + 1], b[i], b[i + 1], 3)
		# the painted rail that makes the front and rear pillars
		_band(s, roof_key, a[2], a[3], b[2], b[3], 4)
		for i in [3, 4]:
			_band(s, "glass" if screen else roof_key, a[i], a[i + 1], b[i], b[i + 1], 5 if screen else 4)


## The dark wheel well and the lip round the arch.
static func _arch(s: Surfaces, spec: Dictionary, z: float, lod: int) -> void:
	var r: float = spec.wheel + 0.065
	var n: int = [18, 10, 5][lod]
	var half: float = spec.half
	var lip := 0.05 if spec.get("cladding", false) else 0.022
	for i in n:
		var t0 := PI * i / n
		var t1 := PI * (i + 1) / n
		var d0 := Vector3(0, sin(t0), cos(t0))
		var d1 := Vector3(0, sin(t1), cos(t1))
		var centre := Vector3(0, spec.wheel, z)
		var o := half + float(spec.get("flare", 0.025)) * 0.9
		for x in [-1.0, 1.0]:
			var outer := Vector3(x * o, 0, 0)
			var inner := Vector3(x * (half - 0.42), 0, 0)
			var a := outer + centre + d0 * r
			var b := outer + centre + d1 * r
			var c := inner + centre + d1 * r
			var d := inner + centre + d0 * r
			var e := outer + centre + d0 * (r + lip)
			var f := outer + centre + d1 * (r + lip)
			if x > 0.0:
				s.quad("dark", a, b, c, d, 1)
				s.quad("dark", e, f, b, a, 1)
				s.quad("dark", d, c, inner + centre, inner + centre, -1)
			else:
				s.quad("dark", a, d, c, b, 1)
				s.quad("dark", e, a, b, f, 1)
				s.quad("dark", c, d, inner + centre, inner + centre, -1)


static func _details(s: Surfaces, spec: Dictionary, lod: int) -> void:
	var long: float = spec.length * 0.5
	var half: float = spec.half
	var roof: Array = spec.roof
	var mirror_z: float = roof[-1][0] - 0.2
	var mirror_ring: Array = _ring(spec, mirror_z)
	var y: float = mirror_ring[1] + 0.09
	for x in [-1.0, 1.0]:
		ellipsoid(s, "paint", Vector3(x * (half + 0.1), y, mirror_z), Vector3(0.11, 0.075, 0.065))
		tube(s, "dark", Vector3(x * (half - 0.1), y - 0.07, mirror_z + 0.02), Vector3(x * (half + 0.06), y - 0.025, mirror_z), 0.022, 6)
		# door shut lines and handles
		for z in spec.get("doors", [-0.95, 0.1, 1.0]):
			var ring: Array = _ring(spec, z)[0]
			for i in range(3, 7):
				var p: Vector3 = ring[i] + Vector3(0.004, 0, 0)
				var q: Vector3 = ring[i + 1] + Vector3(0.004, 0, 0)
				p.x *= x
				q.x *= x
				tube(s, "dark", p, q, 0.005, 3)
		for z in spec.get("handles", [-0.72, 0.3]):
			var ring: Array = _ring(spec, z)[0]
			box(s, "chrome", Vector3(x * (ring[6].x + 0.008), ring[6].y - 0.035, z), Vector3(0.022, 0.03, 0.15))
	var front: float = curve(spec.top, long - 0.1)
	var back: float = curve(spec.top, -long + 0.1)
	var low: float = spec.get("clearance", 0.2)
	box(s, "plate", Vector3(0, low + 0.25, long + 0.012), Vector3(0.34, 0.11, 0.012))
	box(s, "plate", Vector3(0, back - 0.24, -long - 0.012), Vector3(0.34, 0.12, 0.012))
	box(s, "tail", Vector3(0, back - 0.07, -long - 0.004), Vector3(half * spec.get("tail_bar", 0.5), 0.028, 0.02))
	if spec.get("grille", true):
		for i in 3:
			box(s, "chrome", Vector3(0, front - 0.13 - i * 0.05, long + 0.004), Vector3(half * spec.get("grille_w", 0.75), 0.012, 0.012))
		for x in [-1.0, 1.0]:
			tube(s, "chrome", Vector3(x * half * 0.45, low + 0.17, -long - 0.06), Vector3(x * half * 0.45, low + 0.17, -long + 0.12), 0.05, 10)
	for x in [-1.0, 1.0]:
		tube(s, "dark", Vector3(x * 0.1, curve(spec.top, roof[-1][0]) + 0.05, roof[-1][0] + 0.02),
				Vector3(x * 0.55, curve(spec.top, roof[-1][0]) + 0.07, roof[-1][0] - 0.06), 0.008, 4)
	if spec.get("wing", false):
		var wy := back + 0.16
		box(s, "dark", Vector3(0, wy, -long + 0.14), Vector3(half * 1.8, 0.035, 0.24))
		for x in [-1.0, 1.0]:
			box(s, "dark", Vector3(x * half * 0.6, wy - 0.09, -long + 0.17), Vector3(0.05, 0.17, 0.09))
			box(s, "dark", Vector3(x * half * 0.9, wy + 0.02, -long + 0.14), Vector3(0.02, 0.1, 0.27))
	if spec.get("rack", false):
		var top: float = curve(roof, -0.6)
		for x in [-1.0, 1.0]:
			tube(s, "dark", Vector3(x * half * 0.55, top + 0.09, -1.3), Vector3(x * half * 0.55, top + 0.09, 0.0), 0.022, 6)
	if spec.get("spare", false):
		wheel(s, Vector3(0, back - 0.12, -long - 0.14), 0.0, spec.wheel * 0.95, 0.24, lod)
	if spec.get("bed", false):
		var cab_from: float = roof[0][0]
		var floor_y := 0.72
		box(s, "dark", Vector3(0, floor_y, (-long + 0.16 + cab_from - 0.1) * 0.5), Vector3(half * 1.55, 0.04, cab_from - 0.1 + long - 0.16))
		for x in [-1.0, 1.0]:
			box(s, "dark", Vector3(x * half * 0.74, (floor_y + back) * 0.5, (-long + cab_from) * 0.5), Vector3(0.05, back - floor_y, cab_from + long - 0.3))


static func _interior(s: Surfaces, spec: Dictionary) -> void:
	var roof: Array = spec.roof
	var from: float = roof[0][0]
	var to: float = roof[-1][0]
	var half: float = spec.half
	var belt: float = curve(spec.top, (from + to) * 0.5)
	var floor_y: float = spec.get("clearance", 0.2) + 0.12
	var long_ := to - from
	box(s, "seat", Vector3(0, floor_y, (from + to) * 0.5), Vector3(half * 1.7, 0.04, long_))
	for x in [-1.0, 1.0]:
		box(s, "seat", Vector3(x * (half - 0.1), (floor_y + belt) * 0.5, (from + to) * 0.5), Vector3(0.05, belt - floor_y - 0.04, long_))
	var seat: Vector3 = driver_hip(spec)
	for x in [-1.0, 1.0]:
		box(s, "seat", Vector3(x * seat.x, seat.y - 0.12, seat.z + 0.08), Vector3(0.48, 0.14, 0.5))
		box(s, "seat", Vector3(x * seat.x, seat.y + 0.22, seat.z - 0.24), Vector3(0.46, 0.66, 0.13))
	box(s, "dark", Vector3(0, belt - 0.1, to - 0.22), Vector3(half * 1.72, 0.2, 0.3))
	var centre := Vector3(seat.x, seat.y + 0.3, seat.z + 0.46)
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		tube(s, "rubber", centre + Vector3(cos(a), sin(a), -0.3 * sin(a)) * 0.17, centre + Vector3(cos(b), sin(b), -0.3 * sin(b)) * 0.17, 0.018, 5)
	box(s, "dark", centre, Vector3(0.3, 0.035, 0.03))


## Where the driver's hips are: left-hand drive, so +x.
static func driver_hip(spec: Dictionary) -> Vector3:
	var roof: Array = spec.roof
	var high := 0.0
	for p in roof:
		high = maxf(high, p[1])
	var y := minf(high - 0.96, curve(spec.top, 0.0) - 0.32)
	return Vector3(float(spec.half) * 0.4, maxf(y, spec.get("clearance", 0.2) + 0.12), spec.get("seat_z", -0.25))


# ------------------------------------------------------------------ wheels and small shapes
## A wheel on the x axis. `side` is +1 or -1 for the outer face, 0 for one facing backwards (spare).
static func wheel(s: Surfaces, at: Vector3, side: float, r: float, width: float, lod: int, spokes := 5) -> void:
	var n: int = [36, 18, 9][lod]
	var out := Vector3(side, 0, 0) if side != 0.0 else Vector3(0, 0, -1)
	var u := Vector3(0, 1, 0)
	var v := out.cross(u)
	var h := width * 0.5
	# tyre from the inner bead, over the grooved tread, to the outer bead: [along axle, radius]
	var tyre := [[-h * 0.8, r * 0.68], [-h, r * 0.8], [-h * 0.96, r * 0.93], [-h * 0.78, r * 0.99], [-h * 0.42, r], [-h * 0.36, r * 0.975],
			[-h * 0.3, r], [h * 0.3, r], [h * 0.36, r * 0.975], [h * 0.42, r], [h * 0.78, r * 0.99], [h * 0.96, r * 0.93], [h, r * 0.8], [h * 0.82, r * 0.68]]
	if lod == 2:
		tyre = [[-h, r * 0.7], [-h * 0.8, r], [h * 0.8, r], [h, r * 0.7]]
	lathe(s, "rubber", at, out, u, v, tyre, n, 6)
	lathe(s, "rim", at, out, u, v, [[h * 0.82, r * 0.685], [h * 0.9, r * 0.66], [h * 0.82, r * 0.625], [h * 0.2, r * 0.6]], n, 7)
	lathe(s, "dark", at, out, u, v, [[h * 0.2, r * 0.6], [h * 0.05, r * 0.3], [h * 0.05, 0.0]], n, 8)
	if lod == 2:
		lathe(s, "rim", at, out, u, v, [[h * 0.75, r * 0.6], [h * 0.8, 0.0]], n, 9)
		return
	lathe(s, "chrome", at, out, u, v, [[h * 0.3, r * 0.46], [h * 0.3, r * 0.18]], n, 9)
	box(s, "caliper", at + out * h * 0.38 + u * r * 0.2 - v * r * 0.34, Vector3(0.05, r * 0.22, r * 0.22))
	lathe(s, "rim", at, out, u, v, [[h * 0.6, r * 0.19], [h * 0.84, r * 0.15], [h * 0.9, r * 0.07], [h * 0.9, 0.0]], n, 10)
	for i in spokes:
		for twin in [-0.11, 0.11]:
			var a: float = TAU * i / spokes + twin
			var d := u * cos(a) + v * sin(a)
			var t := u * -sin(a) + v * cos(a)
			var p0 := at + out * h * 0.8 + d * r * 0.15
			var p1 := at + out * h * 0.74 + d * r * 0.63
			var w0 := t * r * 0.045
			var w1 := t * r * 0.03
			var back := out * -h * 0.22
			var a0 := p0 - w0
			var b0 := p0 + w0
			var a1 := p1 - w1
			var b1 := p1 + w1
			_facing(s, "rim", [a0, a1, b1, b0], out)
			_facing(s, "rim", [a0, a1, a1 + back, a0 + back], -t)
			_facing(s, "rim", [b0, b1, b1 + back, b0 + back], t)
	for i in 5:
		var a := TAU * i / 5.0
		box(s, "chrome", at + out * h * 0.92 + (u * cos(a) + v * sin(a)) * r * 0.09, Vector3(0.02, 0.02, 0.02))


## A flat quad turned so that it can be seen from `towards`.
static func _facing(s: Surfaces, key: String, p: Array, towards: Vector3, group := -1) -> void:
	# front faces in Godot are clockwise, so their cross product points away from the viewer
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(towards) > 0.0:
		p.reverse()
	s.quad(key, p[0], p[1], p[2], p[3], group)


## Surface of revolution round `axis`; profile is [distance along axis, radius].
static func lathe(s: Surfaces, key: String, at: Vector3, axis: Vector3, u: Vector3, v: Vector3, profile: Array, n: int, group: int) -> void:
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var da := u * cos(a) + v * sin(a)
		var db := u * cos(b) + v * sin(b)
		for k in profile.size() - 1:
			var p: Vector3 = at + axis * profile[k][0]
			var q: Vector3 = at + axis * profile[k + 1][0]
			var r0: float = profile[k][1]
			var r1: float = profile[k + 1][1]
			var quad_ := [p + da * r0, p + db * r0, q + db * r1, q + da * r1]
			# orientation follows the profile's own direction, so tubes, faces and dishes all face out
			if u.cross(v).dot(axis) > 0.0:
				quad_.reverse()
			s.quad(key, quad_[0], quad_[1], quad_[2], quad_[3], group)


static func tube(s: Surfaces, key: String, from: Vector3, to: Vector3, radius: float, n := 8, radius2 := -1.0) -> void:
	var axis := to - from
	var length := axis.length()
	if length < 0.001:
		return
	axis /= length
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	var v := axis.cross(u)
	var r2 := radius if radius2 < 0.0 else radius2
	lathe(s, key, from, axis, u, v, [[0.0, 0.0], [0.0, radius], [length, r2], [length, 0.0]], n, -1 if n < 6 else 11)


## A curved mudguard over a wheel at (y = centre.y, z = centre.z), from angle `from` to `to` (0 is straight up).
static func guard(s: Surfaces, key: String, centre: Vector3, radius: float, width: float, from: float, to: float) -> void:
	var across := [-1.0, -0.7, -0.25, 0.25, 0.7, 1.0]
	var at := func(a: float, x: float, lift: float) -> Vector3:
		var r := radius + lift - x * x * width * 0.35
		return centre + Vector3(x * width, cos(a) * r, sin(a) * r)
	for i in 16:
		var a := lerpf(from, to, i / 16.0)
		var b := lerpf(from, to, (i + 1) / 16.0)
		for k in across.size() - 1:
			var x0: float = across[k]
			var x1: float = across[k + 1]
			var mid: Vector3 = at.call((a + b) * 0.5, (x0 + x1) * 0.5, 0.0)
			var out := (mid - centre - Vector3((x0 + x1) * 0.5 * width, 0, 0)).normalized()
			for side in [1.0, -1.0]:
				var lift: float = 0.0 if side > 0.0 else -0.012
				_facing(s, key, [at.call(a, x0, lift), at.call(b, x0, lift), at.call(b, x1, lift), at.call(a, x1, lift)], out * side, 14 if side > 0.0 else 15)


static func box(s: Surfaces, key: String, c: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	for axis in 3:
		for sign_ in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sign_
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := n.cross(u)
			var o := c + n * h[axis]
			var du := u * h[(axis + 1) % 3]
			var dv := v * h[(axis + 2) % 3]
			_facing(s, key, [o - du - dv, o + du - dv, o + du + dv, o - du + dv], n)


static func ellipsoid(s: Surfaces, key: String, c: Vector3, r: Vector3, n := 14) -> void:
	for j in n / 2:
		var a := PI * j / (n / 2) - PI * 0.5
		var b := PI * (j + 1) / (n / 2) - PI * 0.5
		for i in n:
			var t := TAU * i / n
			var t2 := TAU * (i + 1) / n
			var p := func(lat: float, lon: float) -> Vector3:
				return c + Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon)) * r
			s.quad(key, p.call(a, t), p.call(b, t), p.call(b, t2), p.call(a, t2), 12)


## A smooth body through sections [z, centre height, half width, half height]; `square` near 1 is round.
static func loft(s: Surfaces, key: String, sections: Array, square := 0.8, n := 20) -> void:
	var rings: Array = []
	for sec in sections:
		var ring: Array = []
		for i in n:
			var t := TAU * i / n
			ring.append(Vector3(signf(sin(t)) * pow(absf(sin(t)), square) * sec[2], sec[1] + signf(cos(t)) * pow(absf(cos(t)), square) * sec[3], sec[0]))
		rings.append(ring)
	for k in rings.size() - 1:
		for i in n:
			var j := (i + 1) % n
			s.quad(key, rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], 13)
	for end in [0, rings.size() - 1]:
		var centre := Vector3(0, sections[end][1], sections[end][0])
		for i in n:
			var j := (i + 1) % n
			if end == 0:
				s.quad(key, centre, rings[end][j], rings[end][i], centre, -1)
			else:
				s.quad(key, centre, rings[end][i], rings[end][j], centre, -1)


static func materials() -> Dictionary:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/car_paint.gdshader")
	var m := {"paint": paint}
	var flat := func(colour: Color, rough: float, metal: float) -> StandardMaterial3D:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = colour
		mat.roughness = rough
		mat.metallic = metal
		return mat
	m.glass = flat.call(Color(0.14, 0.18, 0.22), 0.02, 0.9)
	m.dark = flat.call(Color(0.022, 0.022, 0.025), 0.55, 0.0)
	m.rubber = flat.call(Color(0.016, 0.016, 0.016), 0.85, 0.0)
	m.rim = flat.call(Color(0.62, 0.64, 0.67), 0.25, 0.9)
	m.chrome = flat.call(Color(0.85, 0.86, 0.88), 0.08, 1.0)
	m.caliper = flat.call(Color(0.5, 0.03, 0.02), 0.35, 0.2)
	m.seat = flat.call(Color(0.06, 0.05, 0.045), 0.8, 0.0)
	m.plate = flat.call(Color(0.75, 0.76, 0.74), 0.4, 0.0)
	m.white = flat.call(Color(0.88, 0.88, 0.85), 0.22, 0.2)
	m.head = flat.call(Color(0.9, 0.93, 0.96), 0.05, 0.7)
	m.head.emission_enabled = true
	m.head.emission = Color(0.9, 0.92, 1.0)
	m.head.emission_energy_multiplier = 0.35
	m.tail = flat.call(Color(0.45, 0.01, 0.008), 0.08, 0.3)
	m.tail.emission_enabled = true
	m.tail.emission = Color(0.8, 0.02, 0.01)
	m.tail.emission_energy_multiplier = 0.5
	return m
