class_name SFModelRig
extends RefCounted
## Gets any downloaded model ready to drive: finds its wheels and cuts them away from the body,
## so they can steer and spin. The model's own materials and textures are kept.

static var _cache := {}   # file path -> the finished parts, so each model is only cut up once


## [body node, wheel entries], and fills in the sizes in `spec`.
static func build(spec: Dictionary) -> Array:
	if not _cache.has(spec.glb):
		_cache[spec.glb] = _prepare(spec)
	var done: Dictionary = _cache[spec.glb]
	for key in ["axle", "wheel", "half", "length", "height"]:
		spec[key] = done[key]
	var body := Node3D.new()
	for mesh: ArrayMesh in done.body:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		body.add_child(m)
	for side in 2:
		if done.pedals[side].is_empty():
			continue
		var pedal := Node3D.new()
		pedal.name = "PedalL" if side == 0 else "PedalR"
		for entry: Array in done.pedals[side]:
			var m := MeshInstance3D.new()
			m.mesh = entry[0]
			pedal.add_child(m)
		pedal.position.x = done.pedals[side][0][1]
		body.add_child(pedal)
	var wheels: Array = []
	for w: Dictionary in done.wheels:
		var steer := Node3D.new()
		var spin := Node3D.new()
		steer.add_child(spin)
		for mesh: ArrayMesh in w.meshes:
			var m := MeshInstance3D.new()
			m.mesh = mesh
			spin.add_child(m)
		wheels.append({"node": steer, "front": w.front, "pos": w.pos})
	return [body, wheels]


## The transform of a node inside the model, worked out without adding it to the scene.
static func _place(node: Node3D, root: Node3D) -> Transform3D:
	var t := node.transform
	var p := node.get_parent()
	while p != root:
		t = (p as Node3D).transform * t
		p = p.get_parent()
	return root.transform * t


static func _prepare(spec: Dictionary) -> Dictionary:
	var root: Node3D = load(spec.glb).instantiate()
	root.scale = Vector3.ONE * float(spec.get("scale", 1.0))
	var surfaces: Array = []   # {arrays (in vehicle space), material, wheel (-1 = not known yet)}
	var hubs: Array = []       # {pos, radius, width, inner}
	var named: Array = root.find_children("Wheel_*", "Node3D", true, false)
	var box := AABB()
	var first := true
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var t := _place(m, root)
		var whole: AABB = t * m.get_aabb()
		box = whole if first else box.merge(whole)
		first = false
		var owner_wheel := -1
		for k in named.size():
			if m == named[k] or named[k].is_ancestor_of(m):
				owner_wheel = k
		for i in m.mesh.get_surface_count():
			var arrays := m.mesh.surface_get_arrays(i)
			_move(arrays, t)
			var material := m.get_active_material(i)
			# Godot has no light transmission, so these windows would come out solid white
			if material and material.resource_name in ["M_Clear_Glass", "M_Window_Glass"]:
				material = SFVehicleSpecs._clear_glass()
			surfaces.append({"arrays": arrays, "material": material, "wheel": owner_wheel})

	if not named.is_empty():
		for node: Node3D in named:
			var at := _place(node, root).origin
			hubs.append({"pos": at, "radius": at.y, "width": 0.25, "inner": 0.0})
	elif spec.has("hubs"):
		# written down by hand for models that have no separate tyre material: [z, height, radius]
		for h: Array in spec.hubs:
			hubs.append({"pos": Vector3(0, h[1], h[0]), "radius": h[2], "width": 0.24, "inner": 0.62})
	else:
		hubs = _find_tyres(surfaces, spec.tyre)

	var pedals: Array = [[], []]
	if spec.has("pedals"):
		for s: Dictionary in surfaces.duplicate():
			if s.material and s.material.resource_name == spec.pedals:
				surfaces.erase(s)
				var index := _indices(s.arrays)
				var v: PackedVector3Array = s.arrays[Mesh.ARRAY_VERTEX]
				for side in 2:
					var mine := PackedInt32Array()
					var middle := AABB()
					for i in range(0, index.size(), 3):
						if (v[index[i]].x < 0.0) == (side == 1):
							middle = AABB(v[index[i]], Vector3.ZERO) if mine.is_empty() else middle.expand(v[index[i]])
							mine.append_array(index.slice(i, i + 3))
					if not mine.is_empty():
						pedals[side].append([_mesh(s, mine, middle.get_center()), middle.get_center().x])

	var buckets: Array = []
	for k in hubs.size() + 1:
		buckets.append([])
	for s: Dictionary in surfaces:
		if s.wheel >= 0 or not named.is_empty():
			var k: int = s.wheel
			var mesh := _mesh(s, _indices(s.arrays), hubs[k].pos if k >= 0 else Vector3.ZERO)
			buckets[k + 1].append(mesh)
			continue
		var split := _split(s.arrays, hubs)
		for k in split.size():
			if not split[k].is_empty():
				buckets[k].append(_mesh(s, split[k], hubs[k - 1].pos if k > 0 else Vector3.ZERO))
	root.free()
	if spec.has("paint_parts"):
		buckets = _paint(buckets, spec.paint_parts)

	var front_z := -INF
	var rear_z := INF
	for h: Dictionary in hubs:
		front_z = maxf(front_z, h.pos.z)
		rear_z = minf(rear_z, h.pos.z)
	# centre the axles on the origin so the weight sits evenly on both
	var shift := Vector3(0, 0, -(front_z + rear_z) * 0.5)
	var wheels: Array = []
	for k in hubs.size():
		wheels.append({"meshes": buckets[k + 1], "front": hubs[k].pos.z + shift.z > 0.0, "pos": hubs[k].pos + shift})
	var body: Array = []
	for mesh: ArrayMesh in buckets[0]:
		body.append(_shifted(mesh, shift))
	return {"pedals": pedals, "shift": shift, "body": body, "wheels": wheels, "axle": (front_z - rear_z) * 0.5, "wheel": hubs[0].radius,
			"half": absf(hubs[0].pos.x) + 0.14, "length": box.size.z, "height": box.end.y}


static func _move(arrays: Array, t: Transform3D) -> void:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	arrays[Mesh.ARRAY_VERTEX] = t * v
	var turn := t.basis.orthonormalized()
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		arrays[Mesh.ARRAY_NORMAL] = Transform3D(turn) * n
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var g: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in range(0, g.size(), 4):
			var d := turn * Vector3(g[i], g[i + 1], g[i + 2])
			g[i] = d.x
			g[i + 1] = d.y
			g[i + 2] = d.z
		arrays[Mesh.ARRAY_TANGENT] = g


## The four hubs, measured from the triangles that use the tyre material: one in each corner.
static func _find_tyres(surfaces: Array, tyre: String) -> Array:
	var boxes := {}
	for s: Dictionary in surfaces:
		if not s.material or s.material.resource_name != tyre:
			continue
		for p: Vector3 in s.arrays[Mesh.ARRAY_VERTEX]:
			var corner := Vector2i(1 if p.x > 0.0 else -1, 1 if p.z > 0.0 else -1)
			boxes[corner] = boxes[corner].expand(p) if boxes.has(corner) else AABB(p, Vector3.ZERO)
	var hubs: Array = []
	for corner in boxes:
		var b: AABB = boxes[corner]
		hubs.append({"pos": b.get_center(), "radius": b.size.y * 0.5, "width": b.size.x, "inner": 0.0})
	assert(hubs.size() == 4, "no tyres found: " + tyre)
	return hubs


static func _indices(arrays: Array) -> PackedInt32Array:
	if arrays[Mesh.ARRAY_INDEX] != null:
		return arrays[Mesh.ARRAY_INDEX]
	return PackedInt32Array(range(arrays[Mesh.ARRAY_VERTEX].size()))


## Sorts the triangles: [body, wheel 0, wheel 1, ...]. A triangle belongs to a wheel when all of it
## lies inside that wheel's cylinder.
static func _split(arrays: Array, hubs: Array) -> Array:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var which := PackedByteArray()
	which.resize(v.size())
	for k in hubs.size():
		var h: Dictionary = hubs[k]
		var at: Vector3 = h.pos
		var far: float = pow(h.radius * 1.03, 2.0)
		var near: float = pow(h.radius * h.inner, 2.0)
		var side: float = h.width * 0.5 + 0.05
		for i in v.size():
			var p := v[i]
			if absf(p.x - at.x) > side:
				continue
			var d := (p.y - at.y) * (p.y - at.y) + (p.z - at.z) * (p.z - at.z)
			if d <= far and d >= near:
				which[i] = k + 1
	var index := _indices(arrays)
	var out: Array = []
	for k in hubs.size() + 1:
		out.append(PackedInt32Array())
	for i in range(0, index.size(), 3):
		var a := which[index[i]]
		var k: int = a if which[index[i + 1]] == a and which[index[i + 2]] == a else 0
		out[k].append(index[i])
		out[k].append(index[i + 1])
		out[k].append(index[i + 2])
	return out


## A mesh holding only these triangles, measured from `origin`.
static func _mesh(s: Dictionary, triangles: PackedInt32Array, origin: Vector3) -> ArrayMesh:
	var source: Array = s.arrays
	var slot := PackedInt32Array()
	slot.resize(source[Mesh.ARRAY_VERTEX].size())
	slot.fill(-1)
	var keep := PackedInt32Array()
	var index := PackedInt32Array()
	index.resize(triangles.size())
	for i in triangles.size():
		var old := triangles[i]
		if slot[old] < 0:
			slot[old] = keep.size()
			keep.append(old)
		index[i] = slot[old]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	for kind in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		if source[kind] == null:
			continue
		var from = source[kind]
		var per := 4 if kind == Mesh.ARRAY_TANGENT else 1
		var to = from.duplicate()
		to.resize(keep.size() * per)
		for i in keep.size():
			for j in per:
				to[i * per + j] = from[keep[i] * per + j]
		if kind == Mesh.ARRAY_VERTEX and origin != Vector3.ZERO:
			to = Transform3D(Basis.IDENTITY, -origin) * (to as PackedVector3Array)
		arrays[kind] = to
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, s.material)
	return mesh


static func _shifted(mesh: ArrayMesh, shift: Vector3) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, shift) * v
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, mesh.surface_get_material(0))
	return out


## For a model that came with no materials: give it tyres, metal, paintwork and a leather seat.
static func _paint(buckets: Array, parts: Dictionary) -> Array:
	var metal := _material(Color(0.24, 0.245, 0.255), 0.75, 0.34)
	var looks := {"paint": _material(Color(0.33, 0.004, 0.008), 0.55, 0.14), "leather": _material(Color(0.035, 0.018, 0.01), 0.0, 0.6)}
	var rubber := _material(Color(0.012, 0.012, 0.012), 0.0, 0.85)
	var out: Array = []
	for k in buckets.size():
		var meshes: Array = []
		for mesh: ArrayMesh in buckets[k]:
			var arrays := mesh.surface_get_arrays(0)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index := _indices(arrays)
			var split := {}
			for i in range(0, index.size(), 3):
				var c := (v[index[i]] + v[index[i + 1]] + v[index[i + 2]]) / 3.0
				var key := "metal"
				if k > 0:
					# wheels are measured from their hub
					if Vector2(c.y, c.z).length() > 0.295:
						key = "tyre"
				else:
					for part: String in parts:
						for box: AABB in parts[part]:
							if box.has_point(c):
								key = part
				if not split.has(key):
					split[key] = PackedInt32Array()
				split[key].append_array(index.slice(i, i + 3))
			for key: String in split:
				var material: Material = rubber if key == "tyre" else looks.get(key, metal)
				meshes.append(_mesh({"arrays": arrays, "material": material}, split[key], Vector3.ZERO))
		out.append(meshes)
	return out


static func _material(colour: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.metallic = metallic
	m.roughness = rough
	return m
