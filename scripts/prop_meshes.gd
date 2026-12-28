@tool
class_name PropMeshes
extends RefCounted
## Meshes for the things repeated all over the city: trees, parked cars, street lamps, traffic lights.

const LEAF_TEXTURES := ["leaf_broad", "leaf_broad", "leaf_pine", "leaf_scrub", "leaf_palm", "blossom"]
const TREE_KINDS := 6

var trees: Array[ArrayMesh] = []
var trees_far: Array[ArrayMesh] = []
## One mesh per body shape, close up and far away.
var cars: Array[ArrayMesh] = []
var cars_far: Array[ArrayMesh] = []
var car_mats: Dictionary
var lamp: ArrayMesh
var hydrant: ArrayMesh
var bin: ArrayMesh
var meter: ArrayMesh
var weed: ArrayMesh
var lantern: ArrayMesh
var petals: ArrayMesh
var utility_material: StandardMaterial3D
var signal_pole: ArrayMesh
var lamp_glass: StandardMaterial3D


func _init() -> void:
	var bark := _flat(Color(0.2, 0.15, 0.11), 0.95)
	var foliage_shader: Shader = load("res://shaders/foliage.gdshader")
	var leaves: Array[ShaderMaterial] = []
	for k in TREE_KINDS:
		var m := ShaderMaterial.new()
		m.shader = foliage_shader
		m.set_shader_parameter("leaf", load("res://assets/tex/%s.png" % LEAF_TEXTURES[k]))
		m.set_shader_parameter("sway", 0.08 if k == 4 else 0.035)
		if k == 5:
			# blossom keeps its colour and glows pink against the light
			m.set_shader_parameter("colour_keep", 1.0)
			m.set_shader_parameter("through", Vector3(0.36, 0.17, 0.21))
			m.set_shader_parameter("gain", 0.74)
		leaves.append(m)
	for k in TREE_KINDS:
		# scrub and palms keep their simple shapes; the others are grown branch by branch
		var grown := k != 3 and k != 4
		trees.append(SFTreeMeshes.grown(k, bark, leaves[k]) if grown else _tree(k, bark, leaves[k], false))
		trees_far.append(_tree(k, bark, leaves[k], true))
	car_mats = SFCarMesh.materials()
	for k in SFCarMesh.TRAFFIC_COUNT:
		var shape: String = ["saloon", "suv", "hatch"][k]
		cars.append(_traffic_car("res://assets/traffic/%s_near.glb" % shape))
		cars_far.append(_traffic_car("res://assets/traffic/%s_far.glb" % shape))
	lamp = _lamp()
	utility_material = _tinted(0.9)
	utility_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	hydrant = _hydrant()
	bin = _bin()
	meter = _meter()
	weed = _weed()
	lantern = _lantern()
	signal_pole = _signal()
	petals = SFTreeMeshes.petals()


static func _flat(colour: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	return m


## A material that takes its colour from the vertices and from the instance.
static func _tinted(rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := _flat(Color.WHITE, rough, metal)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


func _hydrant() -> ArrayMesh:
	# San Francisco hydrants are white with a coloured cap
	var mesh := ArrayMesh.new()
	var body := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cylinder(body, Vector3.ZERO, Vector3(0, 0.08, 0), 0.19, 0.19, 10)
	_cylinder(body, Vector3(0, 0.08, 0), Vector3(0, 0.55, 0), 0.13, 0.12, 10)
	_cylinder(body, Vector3(-0.2, 0.38, 0), Vector3(0.2, 0.38, 0), 0.055, 0.055, 8)
	_cylinder(body, Vector3(0, 0.34, 0), Vector3(0, 0.34, 0.2), 0.075, 0.075, 8)
	_surface(body, mesh, _flat(Color(0.86, 0.85, 0.8), 0.45, 0.3))
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cylinder(cap, Vector3(0, 0.55, 0), Vector3(0, 0.6, 0), 0.155, 0.14, 10)
	_cylinder(cap, Vector3(0, 0.6, 0), Vector3(0, 0.72, 0), 0.13, 0.02, 10)
	_surface(cap, mesh, _flat(Color(0.12, 0.3, 0.6), 0.45, 0.3))
	return mesh


func _bin() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := _tool(false)
	_block(st, Vector3(0, 0.55, 0), Vector3(0.6, 0.92, 0.68))
	_block(st, Vector3(0, 1.05, 0.02), Vector3(0.66, 0.09, 0.76))
	_block(st, Vector3(0, 0.98, -0.42), Vector3(0.5, 0.05, 0.06))
	st.generate_normals()
	_surface(st, mesh, _tinted(0.55))
	var wheels := SurfaceTool.new()
	wheels.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-0.26, 0.26]:
		_cylinder(wheels, Vector3(x - 0.04, 0.12, -0.3), Vector3(x + 0.04, 0.12, -0.3), 0.12, 0.12, 8)
	_surface(wheels, mesh, _flat(Color(0.04, 0.04, 0.04), 0.9))
	return mesh


func _meter() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cylinder(st, Vector3.ZERO, Vector3(0, 1.05, 0), 0.035, 0.035, 7)
	_cylinder(st, Vector3(-0.07, 1.2, 0), Vector3(0.07, 1.2, 0), 0.15, 0.15, 10)
	_surface(st, mesh, _flat(Color(0.3, 0.32, 0.34), 0.4, 0.7))
	return mesh


func _weed() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var side := Vector3(cos(i * PI / 3.0), 0, sin(i * PI / 3.0)) * 0.2
		var lean := Vector3(-side.z, 0, side.x) * 0.25
		var q := [-side, side, side + lean + Vector3(0, 0.24, 0), -side + lean + Vector3(0, 0.24, 0)]
		var uv := [Vector2(0.1, 0.75), Vector2(0.9, 0.75), Vector2(0.9, 0.2), Vector2(0.1, 0.2)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[k])
			st.add_vertex(q[k])
	var m := _tinted(0.9)
	m.albedo_texture = load("res://assets/tex/leaf_scrub.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_surface(st, mesh, m)
	return mesh


## A red paper lantern hanging from y = 0. Vertex alpha marks the paper, which the light comes through.
func _lantern() -> ArrayMesh:
	var st := _tool()
	var paper := Color(0.72, 0.035, 0.02, 1.0)
	var gold := Color(0.83, 0.6, 0.16, 0.0)
	# [radius, height, colour] from the hook to the foot of the tassel
	var profile := [[0.008, 0.0, gold], [0.008, -0.08, gold], [0.11, -0.08, gold], [0.11, -0.14, gold],
			[0.11, -0.14, paper], [0.23, -0.2, paper], [0.3, -0.33, paper], [0.23, -0.46, paper], [0.11, -0.52, paper],
			[0.11, -0.52, gold], [0.11, -0.58, gold], [0.015, -0.58, gold], [0.012, -0.64, gold],
			[0.035, -0.66, paper * Color(1, 1, 1, 0)], [0.05, -0.9, paper * Color(1, 1, 1, 0)]]
	const SIDES := 12
	for k in profile.size() - 1:
		var lower: Array = profile[k + 1]
		var upper: Array = profile[k]
		var rise: float = upper[1] - lower[1]
		var flare: float = lower[0] - upper[0]
		for i in SIDES:
			var t0 := TAU * i / SIDES
			var t1 := TAU * (i + 1) / SIDES
			var corners := [[upper, t0], [lower, t0], [upper, t1], [upper, t1], [lower, t0], [lower, t1]]
			for c in corners:
				var ring: Array = c[0]
				var round_ := Vector3(cos(c[1]), 0, sin(c[1]))
				st.set_color(ring[2])
				st.set_uv(Vector2(c[1] / TAU, -ring[1]))
				st.set_normal((round_ * rise + Vector3.UP * flare).normalized() if absf(rise) > 0.001 else Vector3.UP * signf(flare))
				st.add_vertex(round_ * ring[0] + Vector3(0, ring[1], 0))
	var mesh := ArrayMesh.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/lantern.gdshader")
	_surface(st, mesh, material)
	return mesh


static func _cylinder(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var other := axis.cross(side)
	for i in sides:
		var t0 := TAU * i / sides
		var t1 := TAU * (i + 1) / sides
		var n0 := side * cos(t0) + other * sin(t0)
		var n1 := side * cos(t1) + other * sin(t1)
		for v in [[a + n0 * ra, n0], [b + n0 * rb, n0], [a + n1 * ra, n1], [a + n1 * ra, n1], [b + n0 * rb, n0], [b + n1 * rb, n1]]:
			st.set_normal(v[1])
			st.add_vertex(v[0])


static func _surface(st: SurfaceTool, mesh: ArrayMesh, material: Material) -> void:
	st.set_material(material)
	st.commit(mesh)


func _tree(kind: int, bark: Material, leaf: Material, low: bool) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + kind
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown := Vector3(0, 6.0, 0)
	var radius := Vector3(3.0, 2.6, 3.0)
	var cards := 46
	var card := 2.3
	match kind:
		0:
			crown = Vector3(0, 5.2, 0); radius = Vector3(2.4, 2.1, 2.4); cards = 40; card = 1.9
		1:
			crown = Vector3(0, 7.2, 0); radius = Vector3(4.4, 3.4, 4.4); cards = 64; card = 2.7
		5:
			crown = Vector3(0, 4.0, 0); radius = Vector3(3.4, 1.9, 3.4); cards = 48; card = 1.8
		2:
			crown = Vector3(0, 9.0, 0); radius = Vector3(2.9, 6.2, 2.9); cards = 76; card = 2.4
		3:
			crown = Vector3(0, 1.0, 0); radius = Vector3(1.6, 1.0, 1.6); cards = 20; card = 1.3
		4:
			crown = Vector3(0, 11.0, 0)
	if kind == 4:
		_cylinder(trunk, Vector3.ZERO, Vector3(0.15, 11.0, 0), 0.32, 0.2, 8)
	elif kind != 3:
		_cylinder(trunk, Vector3.ZERO, crown * Vector3(1, 0.75, 1), 0.24 if kind == 0 else 0.4, 0.1, 5 if low else 8)
		if not low:
			for i in 5:
				var from := Vector3(0, crown.y * rng.randf_range(0.35, 0.65), 0)
				var to := crown + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.4, 0.5), rng.randf_range(-1, 1)) * radius * 0.65
				_cylinder(trunk, from, to, 0.11, 0.04, 5)
	if kind != 3:
		_surface(trunk, mesh, bark)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == 4:
		var fronds := 7 if low else 14
		for i in fronds:
			var yaw := TAU * i / fronds + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(yaw), 0, sin(yaw))
			var side := Vector3(-out.z, 0, out.x) * 0.75
			var p0 := crown
			var p1 := crown + out * 2.0 + Vector3(0, rng.randf_range(0.3, 1.0), 0)
			var p2 := crown + out * 4.0 + Vector3(0, rng.randf_range(-1.4, -0.4), 0)
			_leaf_quad(st, p0 - side, p0 + side, p1 + side, p1 - side, 1.0, 0.5, crown - Vector3(0, 1, 0), 1.0)
			_leaf_quad(st, p1 - side, p1 + side, p2 + side, p2 - side, 0.5, 0.0, crown - Vector3(0, 1, 0), 1.0)
	else:
		var n := cards / 4 if low else cards
		var size := card * (1.9 if low else 1.0)
		for i in n:
			var dir := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var reach := rng.randf_range(0.45, 0.92)
			if kind == 2:
				# cypress and pine: wide at the foot of the crown, pointed at the top
				var taper := clampf(0.65 - dir.y * 0.5, 0.15, 1.0)
				dir = Vector3(dir.x * taper * 1.3, dir.y, dir.z * taper * 1.3)
			var centre := crown + dir * radius * reach
			var normal := (dir + Vector3(rng.randfn(), 0.6, rng.randfn()) * 0.5).normalized()
			var u := normal.cross(Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT).normalized()
			u = u.rotated(normal, rng.randf() * TAU)
			var v := normal.cross(u)
			u *= size * 0.5
			v *= size * 0.5
			var shade := lerpf(0.55, 1.1, clampf((centre.y - crown.y) / radius.y * 0.5 + 0.5, 0.0, 1.0))
			_leaf_quad(st, centre - u - v, centre + u - v, centre + u + v, centre - u + v, 1.0, 0.0, crown - Vector3(0, radius.y * 0.4, 0), shade)
	_surface(st, mesh, leaf)
	return mesh


static func _leaf_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, v_low: float, v_high: float, heart: Vector3, shade: float) -> void:
	var uvs := [Vector2(0, v_low), Vector2(1, v_low), Vector2(1, v_high), Vector2(0, v_high)]
	var pts := [a, b, c, d]
	for i in [0, 2, 1, 0, 3, 2]:
		var p: Vector3 = pts[i]
		st.set_normal(((p - heart).normalized() + Vector3.UP * 0.35).normalized())
		st.set_uv(uvs[i])
		st.set_color(Color(shade, shade, shade))
		st.add_vertex(p)


# ------------------------------------------------------------------ cars
## Body shapes. "top" is the bonnet / waist / boot line, "cabin" rows are [z, roof height, what the piece is].
## Cars face +Z, the ground is y = 0.
static func _tool(smooth := true) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0 if smooth else -1)
	st.set_color(Color.WHITE)
	return st


static func _block(st: SurfaceTool, c: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	var p := []
	for y in [-h.y, h.y]:
		p.append_array([c + Vector3(-h.x, y, h.z), c + Vector3(h.x, y, h.z), c + Vector3(h.x, y, -h.z), c + Vector3(-h.x, y, -h.z)])
	_face(st, p[4], p[5], p[6], p[7])
	_face(st, p[3], p[2], p[1], p[0])
	for i in 4:
		var j := (i + 1) % 4
		_face(st, p[i], p[j], p[j + 4], p[i + 4])


## Adds a flat quad whose corners run anticlockwise seen from outside.
static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, c, b, a, d, c]:
		st.add_vertex(v)


func _lamp() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var metal := _flat(Color(0.2, 0.23, 0.22), 0.55, 0.6)
	lamp_glass = _flat(Color(0.85, 0.83, 0.75), 0.3)
	lamp_glass.emission = Color(1.0, 0.72, 0.38)
	lamp_glass.emission_energy_multiplier = 5.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cylinder(st, Vector3.ZERO, Vector3(0, 0.5, 0), 0.17, 0.13, 8)
	_cylinder(st, Vector3(0, 0.5, 0), Vector3(0, 6.6, 0), 0.1, 0.065, 8)
	var last := Vector3(0, 6.6, 0)
	for p in [Vector3(0, 7.15, 0.25), Vector3(0, 7.4, 0.75), Vector3(0, 7.35, 1.35)]:
		_cylinder(st, last, p, 0.055, 0.045, 6)
		last = p
	_surface(st, mesh, metal)
	var head := SurfaceTool.new()
	head.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cylinder(head, Vector3(0, 7.38, 1.45), Vector3(0, 7.1, 1.45), 0.09, 0.26, 10)
	_surface(head, mesh, lamp_glass)
	return mesh


func _signal() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cylinder(st, Vector3.ZERO, Vector3(0, 3.9, 0), 0.11, 0.08, 8)
	_cylinder(st, Vector3(0, 3.2, 0.13), Vector3(0, 4.25, 0.13), 0.2, 0.2, 8)
	_surface(st, mesh, _flat(Color(0.12, 0.12, 0.1), 0.6, 0.4))
	var colours := [Color(0.9, 0.08, 0.04), Color(0.25, 0.17, 0.02), Color(0.02, 0.2, 0.08)]
	for i in 3:
		var light := SurfaceTool.new()
		light.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c := Vector3(0, 4.05 - i * 0.32, 0.34)
		for k in 10:
			var a := TAU * k / 10.0
			var b := TAU * (k + 1) / 10.0
			for v in [c, c + Vector3(cos(b), sin(b), 0) * 0.11, c + Vector3(cos(a), sin(a), 0) * 0.11]:
				light.set_normal(Vector3(0, 0, 1))
				light.add_vertex(v)
		var m := _flat(colours[i], 0.25)
		if i == 0:
			m.emission_enabled = true
			m.emission = colours[i]
			m.emission_energy_multiplier = 2.0
		_surface(light, mesh, m)
	return mesh


## A light copy of a real car model, one surface per material. Only the paint takes each car's colour.
func _traffic_car(path: String) -> ArrayMesh:
	var looks := {
		"paint": _tinted(0.22, 0.6), "glass": _flat(Color(0.03, 0.04, 0.05), 0.04, 0.8),
		"black": _flat(Color(0.015, 0.015, 0.017), 0.45), "tyre": _flat(Color(0.012, 0.012, 0.012), 0.85),
		"metal": _flat(Color(0.6, 0.61, 0.63), 0.3, 0.9), "red": _flat(Color(0.35, 0.0, 0.0), 0.2),
	}
	var mesh := ArrayMesh.new()
	var root: Node3D = load(path).instantiate()
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var name_ := part.mesh.surface_get_material(i).resource_name
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.mesh.surface_get_arrays(i))
			mesh.surface_set_material(mesh.get_surface_count() - 1, looks[name_])
	root.free()
	return mesh
