@tool
class_name SFKoiPond
extends Node3D
## The pond of the Japanese Tea Garden: clear water with caustics on the bed, schooling koi, lily pads,
## lotus flowers, a rim of rocks and stone lanterns.

const FISH := 40
const GRID := 0.5

var level := 0.0
var _data: CityData
var _from := Vector2.ZERO
var _size := Vector2i.ZERO
var _depth := PackedFloat32Array()      # metres of water, on a half metre grid
var _fish: Array[Dictionary] = []
var _school: MultiMesh
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _home := Vector2.ZERO


func _init(data: CityData = null, lake: Dictionary = {}) -> void:
	if data == null:
		return
	_data = data
	level = lake.level
	_from = Vector2(lake.x0, lake.z0)
	_size = Vector2i(int((lake.x1 - lake.x0) / GRID) + 1, int((lake.z1 - lake.z0) / GRID) + 1)


func _ready() -> void:
	if _data == null:
		return
	_rng.seed = 31
	_depth.resize(_size.x * _size.y)
	for j in _size.y:
		for i in _size.x:
			var p := _from + Vector2(i, j) * GRID
			_depth[j * _size.x + i] = level - _data.ground_height(p.x, p.y)
	_make_bed()
	_make_surface()
	_make_rocks()
	_make_lilies()
	_make_lanterns()
	_make_fish()


func depth_at(p: Vector2) -> float:
	var i := int(round((p.x - _from.x) / GRID))
	var j := int(round((p.y - _from.y) / GRID))
	if i < 0 or j < 0 or i >= _size.x or j >= _size.y:
		return -1.0
	return _depth[j * _size.x + i]


func _material(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	m.set_shader_parameter("level", level)
	return m


func _mesh(mesh: Mesh, shadows: bool, reach := 500.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = reach
	add_child(node)
	return node


func _scatter(mesh: Mesh, places: Array, shadows: bool, reach: float) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = reach
	add_child(node)


## Gravel over the bottom, lit by the moving net of light the ripples throw.
func _make_bed() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in _size.y - 1:
		for i in _size.x - 1:
			var corners := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			var deepest := -1.0
			for c in corners:
				deepest = maxf(deepest, _depth[c.y * _size.x + c.x])
			if deepest < -0.05:
				continue
			for k in [0, 1, 2, 0, 2, 3]:
				var c: Vector2i = corners[k]
				var p := _from + Vector2(c) * GRID
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(p.x, level - _depth[c.y * _size.x + c.x] + 0.03, p.y))
	var material := _material("res://shaders/pond_bed.gdshader")
	material.set_shader_parameter("gravel", load("res://assets/tex/w_brick_red_color.jpg"))
	st.set_material(material)
	_mesh(st.commit(), false, 300.0)


func _make_surface() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(_size - Vector2i.ONE) * GRID
	plane.material = _material("res://shaders/pond_water.gdshader")
	var map := Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RF, _depth.to_byte_array())
	plane.material.set_shader_parameter("depth_map", ImageTexture.create_from_image(map))
	plane.material.set_shader_parameter("map_from", _from - Vector2(GRID, GRID) * 0.5)
	plane.material.set_shader_parameter("map_size", Vector2(_size) * GRID)
	var node := _mesh(plane, false, 1500.0)
	node.position = Vector3(_from.x + plane.size.x * 0.5, level, _from.y + plane.size.y * 0.5)


## Points along the water's edge, about `spacing` apart.
func _shore(spacing: float, low: float, high: float) -> Array[Vector2]:
	var found: Array[Vector2] = []
	var order := range(_size.x * _size.y)
	for n in order:
		var i: int = (n * 7919) % (_size.x * _size.y)      # in a scattered order, so the gaps are even
		var d := _depth[i]
		if d < low or d > high:
			continue
		var p := _from + Vector2(i % _size.x, i / _size.x) * GRID
		if found.all(func(q: Vector2) -> bool: return q.distance_to(p) >= spacing):
			found.append(p)
	return found


func _make_rocks() -> void:
	var rock := SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 16
	rock.rings = 9
	var arrays := rock.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in index:
		var v := verts[i]
		# the same nudge for every copy of a corner keeps the stone closed
		var n := sin(v.x * 7.0 + v.y * 3.0) * sin(v.y * 9.0 - v.z * 5.0) + sin(v.z * 11.0 + v.x * 2.0) * 0.4
		st.add_vertex(v * (1.0 + 0.2 * n))
	st.index()
	st.generate_normals()
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = load("res://assets/tex/w_concrete_rough_color.jpg")
	stone.albedo_color = Color(0.27, 0.29, 0.22)
	stone.normal_enabled = true
	stone.normal_texture = load("res://assets/tex/w_concrete_rough_normal.jpg")
	stone.normal_scale = 1.4
	stone.uv1_triplanar = true
	stone.uv1_scale = Vector3(0.7, 0.7, 0.7)
	stone.roughness = 0.9
	st.set_material(stone)
	var mesh := st.commit()
	var places: Array = []
	for p in _shore(0.75, -0.12, 0.22):
		var s := _rng.randf_range(0.45, 1.15)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.4, 0.75), s * _rng.randf_range(0.6, 1.0)))
		places.append(Transform3D(basis, Vector3(p.x, level - maxf(depth_at(p), 0.0) * 0.5 + 0.02, p.y)))
	_scatter(mesh, places, true, 260.0)


func _make_lilies() -> void:
	var pad := SurfaceTool.new()
	pad.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 18
	for i in SIDES - 2:         # the missing wedge is the notch of the leaf
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		for v in [Vector3.ZERO, Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]:
			pad.set_normal(Vector3.UP)
			pad.set_color(Color(0.13, 0.27, 0.06) if v == Vector3.ZERO else Color(0.07, 0.19, 0.045))
			pad.add_vertex(v + Vector3(0, v.length() * 0.015, 0))
	var leaf := StandardMaterial3D.new()
	leaf.vertex_color_use_as_albedo = true
	leaf.roughness = 0.45
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaf.backlight_enabled = true
	leaf.backlight = Color(0.2, 0.3, 0.05)
	pad.set_material(leaf)

	var flower := SurfaceTool.new()
	flower.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 3:
		var petals := 11 - ring * 3
		var reach := 0.16 - ring * 0.035
		var rise := 0.03 + ring * 0.035
		for i in petals:
			var a := TAU * i / petals + ring * 0.4
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-out.z, 0, out.x) * reach * 0.3
			var root := Vector3(0, 0.02, 0)
			var mid := out * reach * 0.6 + Vector3(0, 0.02 + rise * 0.6, 0)
			var tip := out * reach + Vector3(0, 0.02 + rise * 1.5, 0)
			for tri in [[root, mid - side, mid + side], [mid - side, tip, mid + side]]:
				for v in tri:
					flower.set_normal((Vector3.UP - out * 0.5).normalized())
					flower.set_color(Color(0.95, 0.72, 0.8).lerp(Color(0.86, 0.3, 0.52), clampf((v - root).length() / reach - 0.3, 0.0, 1.0)))
					flower.add_vertex(v)
	var bloom := leaf.duplicate()
	bloom.backlight = Color(0.5, 0.25, 0.3)
	bloom.roughness = 0.6
	flower.set_material(bloom)

	var pads: Array = []
	var blooms: Array = []
	var seeds := _shore(5.5, 0.35, 0.8)
	for c in seeds.size():
		if c % 3 == 2:
			continue
		for i in _rng.randi_range(5, 13):
			var p := seeds[c] + Vector2(_rng.randfn(), _rng.randfn()) * 0.55
			var s := _rng.randf_range(0.13, 0.3)
			if depth_at(p) < 0.2:
				continue
			var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s)
			pads.append(Transform3D(basis, Vector3(p.x, level + 0.012 + _rng.randf() * 0.006, p.y)))
			if i % 6 == 0:
				blooms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(p.x, level + 0.02, p.y)))
	_scatter(pad.commit(), pads, false, 220.0)
	_scatter(flower.commit(), blooms, false, 160.0)


## Stone lanterns at the water's edge, lit after dark.
func _make_lanterns() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = load("res://assets/tex/w_concrete_color.jpg")
	stone.albedo_color = Color(0.42, 0.42, 0.38)
	stone.uv1_triplanar = true
	stone.roughness = 0.95
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.25, 0.18, 0.1)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.62, 0.25)
	glow.emission_energy_multiplier = 0.6
	# [bottom radius, top radius, height, sides, material], stacked from the ground
	var parts := [[0.34, 0.3, 0.14, 6, stone], [0.13, 0.11, 0.62, 8, stone], [0.22, 0.34, 0.12, 6, stone],
			[0.19, 0.19, 0.26, 6, glow], [0.5, 0.12, 0.24, 6, stone], [0.09, 0.02, 0.16, 8, stone]]
	var spots := _shore(14.0, -0.5, -0.28)
	for n in mini(spots.size(), 4):
		var p := spots[n]
		var y := level - depth_at(p)
		for part in parts:
			var c := CylinderMesh.new()
			c.bottom_radius = part[0]
			c.top_radius = part[1]
			c.height = part[2]
			c.radial_segments = part[3]
			c.rings = 1
			c.material = part[4]
			var node := _mesh(c, true, 200.0)
			node.position = Vector3(p.x, y + part[2] * 0.5, p.y)
			y += part[2]


# ------------------------------------------------------------------ the fish
func _fish_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	# [z along the body (nose +0.5), half width, half height]
	var rings := [[0.5, 0.012, 0.012], [0.44, 0.055, 0.05], [0.33, 0.085, 0.085], [0.18, 0.1, 0.11], [0.0, 0.095, 0.11],
			[-0.18, 0.068, 0.085], [-0.32, 0.036, 0.052], [-0.4, 0.014, 0.038]]
	const SIDES := 10
	for k in rings.size() - 1:
		for i in SIDES:
			var quad := [[k, i], [k + 1, i], [k, i + 1], [k, i + 1], [k + 1, i], [k + 1, i + 1]]
			for c in quad:
				var ring: Array = rings[c[0]]
				var a: float = TAU * c[1] / SIDES
				st.set_uv(Vector2(0.5 - ring[0], float(c[1]) / SIDES))
				st.set_color(Color(0, 0, 0, 1))      # alpha 1: body
				st.add_vertex(Vector3(cos(a) * ring[1], sin(a) * ring[2], ring[0]))
	var fins := [
		# tail, two lobes
		[Vector3(0, 0.0, -0.38), Vector3(0, 0.13, -0.6), Vector3(0, 0.01, -0.5)],
		[Vector3(0, 0.0, -0.38), Vector3(0, 0.01, -0.5), Vector3(0, -0.11, -0.58)],
		# back
		[Vector3(0, 0.1, 0.12), Vector3(0, 0.17, -0.02), Vector3(0, 0.08, -0.22)],
		# chest and belly fins
		[Vector3(0.08, -0.05, 0.24), Vector3(0.23, -0.09, 0.1), Vector3(0.08, -0.07, 0.13)],
		[Vector3(-0.08, -0.05, 0.24), Vector3(-0.08, -0.07, 0.13), Vector3(-0.23, -0.09, 0.1)],
		[Vector3(0.05, -0.08, -0.1), Vector3(0.14, -0.13, -0.2), Vector3(0.04, -0.09, -0.19)],
		[Vector3(-0.05, -0.08, -0.1), Vector3(-0.04, -0.09, -0.19), Vector3(-0.14, -0.13, -0.2)],
	]
	for fin in fins:
		for v in fin:
			st.set_uv(Vector2(0.5 - v.z, 0.0))
			st.set_color(Color(0, 0, 0, 0))          # alpha 0: fin
			st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, _material("res://shaders/koi.gdshader"))
	return mesh


func _make_fish() -> void:
	var deep: Array[Vector2] = []
	for i in _depth.size():
		if _depth[i] > 0.7:
			deep.append(_from + Vector2(i % _size.x, i / _size.x) * GRID)
	if deep.is_empty():
		return
	_school = MultiMesh.new()
	_school.transform_format = MultiMesh.TRANSFORM_3D
	_school.use_custom_data = true
	_school.mesh = _fish_mesh()
	_school.instance_count = FISH
	# they live near the western bank, where people stand to look
	var feeding := _data.latlon_to_world(37.76994, -122.47012) + Vector2(5.0, 0.0)
	var middle := deep[0]
	for p in deep:
		if p.distance_to(feeding) < middle.distance_to(feeding):
			middle = p
	_home = middle
	for i in FISH:
		# most of them keep together near the middle
		var p := middle + Vector2(_rng.randfn(), _rng.randfn()) * 3.0
		if i % 4 == 0 or depth_at(p) < 0.6:
			p = deep[_rng.randi() % deep.size()]
		_fish.append({"at": p, "way": Vector2.from_angle(_rng.randf() * TAU), "speed": _rng.randf_range(0.25, 0.6),
				"sink": _rng.randf_range(0.08, 0.34), "size": _rng.randf_range(0.55, 0.95), "phase": _rng.randf() * TAU,
				"seed": _rng.randf()})
	var node := MultiMeshInstance3D.new()
	node.multimesh = _school
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.visibility_range_end = 120.0
	node.custom_aabb = AABB(Vector3(_from.x, level - 2.0, _from.y), Vector3(_size.x * GRID, 2.5, _size.y * GRID))
	add_child(node)
	for i in FISH:
		_place(i)


func _place(i: int) -> void:
	var f := _fish[i]
	var p: Vector2 = f.at
	var y := level - minf(f.sink, maxf(depth_at(p) - 0.12, 0.08))
	var basis := Basis(Vector3.UP, atan2(f.way.x, f.way.y)).scaled(Vector3.ONE * f.size)
	_school.set_instance_transform(i, Transform3D(basis, Vector3(p.x, y, p.y)))
	_school.set_instance_custom_data(i, Color(f.phase, f.seed, 0, 0))


func _process(delta: float) -> void:
	if _school == null or Engine.is_editor_hint():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or Vector2(camera.global_position.x, camera.global_position.z).distance_to(_fish[0].at) > 90.0:
		return
	_time += delta
	delta = minf(delta, 0.05)
	var eye := Vector2(camera.global_position.x, camera.global_position.z)
	for i in FISH:
		var f := _fish[i]
		var at: Vector2 = f.at
		var way: Vector2 = f.way
		var steer := way.orthogonal() * sin(_time * 0.6 + f.seed * 40.0) * 0.5
		var heading := Vector2.ZERO
		var centre := Vector2.ZERO
		var near := 0
		for j in FISH:
			if j == i:
				continue
			var gap: Vector2 = _fish[j].at - at
			var d := gap.length()
			if d < 0.55:
				steer -= gap / maxf(d * d, 0.05) * 0.35
			elif d < 3.0:
				heading += _fish[j].way
				centre += _fish[j].at
				near += 1
		if near > 0:
			steer += heading.normalized() * 0.45 + (centre / near - at).limit_length(1.0) * 0.3
		# turn away from the shallows: feel ahead, to the left and to the right
		if depth_at(at + way * 1.1) < 0.55:
			var left := depth_at(at + way.rotated(-0.9) * 1.1)
			var right := depth_at(at + way.rotated(0.9) * 1.1)
			steer += way.rotated(-1.6 if left > right else 1.6) * 3.0
		# koi come to people on the bank hoping to be fed, and dart off from anyone right on top of them
		var from_eye := eye.distance_to(at)
		var fright := clampf(1.0 - from_eye / 1.4, 0.0, 1.0)
		if fright > 0.0:
			steer += (at - eye).normalized() * fright * 5.0
		elif from_eye > 2.5 and from_eye < 11.0:
			steer += (eye - at).normalized() * 0.35
		steer += (_home - at).limit_length(8.0) * (0.09 if f.seed < 0.75 else 0.0)
		way = (way + steer * delta * 1.4).normalized()
		var speed: float = f.speed * (1.0 + fright * 2.5)
		var next := at + way * speed * delta
		if depth_at(next) < 0.3:
			way = -way
			next = at
		f.at = next
		f.way = way
		f.phase = fmod(f.phase + delta * (3.0 + speed * 7.0), TAU)
		_place(i)
