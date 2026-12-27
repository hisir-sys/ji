@tool
class_name SFTreeMeshes
extends RefCounted
## Full-detail trees grown with SFTreeGrower, and the petals that fall from the cherries.


# trunk height to the first fork, crown centre, crown half size, attraction points, leaf card size, cards per twig,
# thickness of the finest twigs
const GROWN := {
	0: [2.4, Vector3(0, 5.2, 0), Vector3(2.4, 2.1, 2.4), 150, 0.85, 3, 0.022],
	1: [2.6, Vector3(0, 7.2, 0), Vector3(4.4, 3.3, 4.4), 260, 1.25, 3, 0.03],
	2: [3.0, Vector3(0, 8.8, 0), Vector3(3.0, 6.0, 3.0), 230, 1.15, 3, 0.03],
	5: [1.5, Vector3(0, 3.9, 0), Vector3(3.5, 1.7, 3.5), 210, 0.78, 3, 0.022],
}


static func grown(kind: int, bark: Material, leaf: Material) -> ArrayMesh:
	var spec: Array = GROWN[kind]
	var fork: float = spec[0]
	var crown: Vector3 = spec[1]
	var half: Vector3 = spec[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + kind
	var points := PackedVector3Array()
	while points.size() < spec[3]:
		var q := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var width := 1.0 if kind != 2 else clampf(0.62 - q.y * 0.55, 0.1, 1.0) * 1.25      # conifers narrow upwards
		if Vector2(q.x, q.z).length() > width or (kind != 2 and q.length() > 1.0):
			continue
		points.append(crown + q * half)
	var step: float = maxf(half.x, half.y) / 8.5
	var skeleton := SFTreeGrower.grow(points, fork, step, step * 1.7, step * 4.5, spec[6])
	var pos: PackedVector3Array = skeleton.pos
	var parent: PackedInt32Array = skeleton.parent
	var radius: PackedFloat32Array = skeleton.radius

	var mesh := ArrayMesh.new()
	var wood := PropMeshes._tool()
	for i in range(1, pos.size()):
		var r := radius[i]
		if r < spec[6] * 1.3:
			continue          # the finest twigs are hidden in the leaves
		var below := minf(radius[parent[i]], r * 1.3)
		PropMeshes._cylinder(wood, pos[parent[i]], pos[i], below, r, 8 if r > 0.12 else (5 if r > 0.05 else 3))
	# a flare where the trunk meets the ground
	PropMeshes._cylinder(wood, Vector3.ZERO, Vector3(0, 0.5, 0), radius[0] * 1.5, radius[0], 8)
	PropMeshes._surface(wood, mesh, bark)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size: float = spec[4]
	for i in pos.size():
		if radius[i] > spec[6] * 1.75 or pos[i].y < fork + 0.3:
			continue
		for n in spec[5]:
			var centre := pos[i] + Vector3(rng.randfn(), rng.randfn() * 0.7, rng.randfn()) * size * 0.38
			var out := (centre - crown) / half
			var normal := (out.normalized() + Vector3(rng.randfn(), 0.7, rng.randfn()) * 0.6).normalized()
			var u := normal.cross(Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT).normalized()
			u = u.rotated(normal, rng.randf() * TAU)
			var v := normal.cross(u)
			u *= size * 0.5
			v *= size * 0.5
			# leaves deep in the crown and low down get less light
			var shade := clampf(0.5 + out.length() * 0.38 + out.y * 0.18, 0.45, 1.12)
			PropMeshes._leaf_quad(st, centre - u - v, centre + u - v, centre + u + v, centre - u + v, 1.0, 0.0,
					crown - Vector3(0, half.y * 0.4, 0), shade)
	PropMeshes._surface(st, mesh, leaf)
	return mesh


## Petals drifting down from a cherry tree. Each one is four corners at the same point; the shader
## moves them.
static func petals() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		var around := rng.randf() * TAU
		var out := sqrt(rng.randf()) * 3.8
		var at := Vector3(cos(around) * out, rng.randf() * 4.6, sin(around) * out)
		var random := Color(rng.randf(), rng.randf(), rng.randf())
		for corner in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			st.set_color(random)
			st.set_uv(corner)
			st.add_vertex(at)
	var mesh := ArrayMesh.new()
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/petal.gdshader")
	PropMeshes._surface(st, mesh, material)
	mesh.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 8, 12))
	return mesh
