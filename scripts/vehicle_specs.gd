class_name SFVehicleSpecs
extends RefCounted
## The drivable fleet and the meshes for it. All designs are generic, not real makes.
## Cars use the same body description as PropMeshes.CARS.

const LIST := [
	{"title": "Drift coupe", "drifter": true, "mass": 1250.0, "accel": 8.5, "top_speed": 66.0, "grip": 1.05, "paint": Color(0.55, 0.04, 0.04),
		"length": 4.4, "half": 0.92, "axle": 1.34, "wheel": 0.33, "height": 1.3,
		"top": [[-2.2, 0.82], [-2.1, 0.94], [-1.4, 0.98], [-0.8, 0.92], [0.6, 0.9], [1.5, 0.8], [2.05, 0.68], [2.2, 0.52]],
		"cabin": [[-1.4, 0.98, "rear"], [-0.62, 1.27, "body"], [-0.3, 1.3, "pillar"], [-0.2, 1.3, "body"], [0.12, 1.27, "wind"], [0.98, 0.89, ""]]},
	{"title": "Sport bike", "bike": true, "mass": 260.0, "accel": 11.0, "top_speed": 72.0, "grip": 1.2, "paint": Color(0.04, 0.2, 0.6),
		"length": 2.1, "axle": 0.72, "wheel": 0.32},
	{"title": "Saloon", "mass": 1500.0, "accel": 6.0, "top_speed": 55.0, "grip": 1.1, "paint": Color(0.7, 0.72, 0.74), "body": 0},
	{"title": "SUV", "mass": 1950.0, "accel": 5.5, "top_speed": 50.0, "grip": 1.05, "paint": Color(0.16, 0.17, 0.18), "body": 1, "drive": "all", "height": 1.8},
	{"title": "Hatchback", "mass": 1150.0, "accel": 5.8, "top_speed": 48.0, "grip": 1.1, "paint": Color(0.04, 0.2, 0.14), "body": 2, "height": 1.5},
	{"title": "Cruiser bike", "bike": true, "mass": 320.0, "accel": 7.5, "top_speed": 52.0, "grip": 1.15, "paint": Color(0.03, 0.03, 0.035),
		"length": 2.3, "axle": 0.82, "wheel": 0.33},
	{"title": "Pickup", "mass": 2200.0, "accel": 5.5, "top_speed": 46.0, "grip": 1.0, "paint": Color(0.9, 0.9, 0.88),
		"length": 5.3, "half": 0.99, "axle": 1.7, "wheel": 0.41, "height": 1.9,
		"top": [[-2.65, 1.0], [-2.55, 1.18], [-0.35, 1.18], [0.9, 1.18], [1.9, 1.12], [2.5, 1.0], [2.65, 0.75]],
		"cabin": [[-0.35, 1.2, "rear"], [-0.2, 1.88, "body"], [0.45, 1.9, "pillar"], [0.56, 1.9, "body"], [0.95, 1.82, "wind"], [1.6, 1.15, ""]]},
	{"title": "Van", "mass": 2100.0, "accel": 4.8, "top_speed": 42.0, "grip": 1.0, "paint": Color(0.75, 0.55, 0.05),
		"length": 4.9, "half": 0.98, "axle": 1.55, "wheel": 0.36, "height": 2.15,
		"top": [[-2.45, 0.95], [-2.35, 1.2], [1.6, 1.18], [2.2, 1.02], [2.45, 0.7]],
		"cabin": [[-2.4, 1.22, "rear"], [-2.3, 2.1, "body"], [0.5, 2.16, "pillar"], [0.62, 2.15, "body"], [1.3, 2.05, "wind"], [2.05, 1.08, ""]]},
]


## [body node, wheel entries] for one spec. Each wheel node holds a child that spins.
static func build(spec: Dictionary, props: PropMeshes, mats: Dictionary) -> Array:
	# `spec` is the vehicle's own copy: sizes borrowed from a traffic body are written into it
	var full: Dictionary = spec
	if spec.has("body"):
		full = PropMeshes.CARS[spec.body]
		for key in ["length", "half", "axle", "wheel"]:
			spec[key] = full[key]
	var paint: Color = spec.paint
	var wheels: Array = []
	var bike: bool = spec.get("bike", false)
	var width := 0.13 if bike else 0.25
	for front in [true, false]:
		for x in ([0.0] if bike else [-1.0, 1.0]):
			var steer := Node3D.new()
			var spin := Node3D.new()
			steer.add_child(spin)
			_wheel(spin, spec.wheel, width, mats)
			var px: float = 0.0 if bike else x * (float(spec.half) - 0.15)
			wheels.append({"node": steer, "front": front,
					"pos": Vector3(px, spec.wheel, float(spec.axle) * (1.0 if front else -1.0))})
	var body: Node3D
	if bike:
		body = _bike(spec, paint, mats)
	else:
		var mesh := MeshInstance3D.new()
		mesh.mesh = props.car_from_spec(full, true, mats, false)
		# the paint shader takes its colour from the vertex, so give this car its own copy
		var own: ShaderMaterial = mats.paint.duplicate()
		var code: String = own.shader.code.replace("COLOR.rgb", "paint.rgb").replace("varying vec3 local;", "varying vec3 local;\nuniform vec4 paint : source_color;")
		var shader := Shader.new()
		shader.code = code
		own.shader = shader
		own.set_shader_parameter("paint", paint.linear_to_srgb())
		mesh.mesh.surface_set_material(0, own)
		body = mesh
	return [body, wheels]


static func _mat(colour: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	return m


static func _part(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, turn := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.position = at
	m.rotation = turn
	parent.add_child(m)


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _rod(parent: Node3D, material: Material, from: Vector3, to: Vector3, radius: float) -> void:
	var c := CapsuleMesh.new()
	c.radius = radius
	c.height = from.distance_to(to) + radius * 2.0
	var up := (to - from).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var m := MeshInstance3D.new()
	m.mesh = c
	m.material_override = material
	m.transform = Transform3D(Basis(side, up, side.cross(up)), (from + to) * 0.5)
	parent.add_child(m)


static func _wheel(parent: Node3D, radius: float, width: float, mats: Dictionary) -> void:
	var across := Vector3(0, 0, PI * 0.5)
	var tyre := TorusMesh.new()
	tyre.inner_radius = radius * 0.66
	tyre.outer_radius = radius
	tyre.rings = 24
	var holder := Node3D.new()
	holder.rotation = across
	holder.scale = Vector3(1, 1, 1)
	parent.add_child(holder)
	_part(holder, tyre, mats.rubber, Vector3.ZERO)
	holder.get_child(0).scale = Vector3(1.0, width / (radius * 0.34), 1.0)
	var hub := CylinderMesh.new()
	hub.top_radius = radius * 0.15
	hub.bottom_radius = radius * 0.15
	hub.height = width * 0.9
	_part(holder, hub, mats.rim, Vector3.ZERO)
	for i in 5:
		var a := TAU * i / 5.0
		_part(parent, _box(width * 0.7, radius * 0.6, radius * 0.11), mats.rim,
				Vector3(0, cos(a), sin(a)) * radius * 0.38, Vector3(a, 0, 0))


static func _bike(spec: Dictionary, paint: Color, mats: Dictionary) -> Node3D:
	var root := Node3D.new()
	var cruiser: bool = spec.title == "Cruiser bike"
	var shiny := _mat(paint, 0.2, 0.6)
	var z: float = spec.axle
	var r: float = spec.wheel
	var seat_y := 0.7 if cruiser else 0.82
	_rod(root, mats.dark, Vector3(0, r, -z), Vector3(0, 0.5, -0.1), 0.05)
	_rod(root, mats.dark, Vector3(0, 0.5, -0.1), Vector3(0, 0.95, z - 0.25), 0.05)
	for x in [-0.09, 0.09]:
		_rod(root, mats.rim, Vector3(x, r, z), Vector3(x, 0.98, z - 0.25), 0.028)
	_part(root, _box(0.3, 0.28, 0.45), mats.rim if cruiser else mats.dark, Vector3(0, 0.45, 0.02))
	_rod(root, shiny, Vector3(0, seat_y + 0.06, 0.0), Vector3(0, seat_y + 0.14, 0.3), 0.15)
	_part(root, _box(0.24, 0.08, 0.6), mats.rubber, Vector3(0, seat_y, -0.32))
	_part(root, _box(0.2, 0.14, 0.34), shiny, Vector3(0, seat_y - 0.03, -0.7), Vector3(0.18, 0, 0))
	if not cruiser:
		_part(root, _box(0.34, 0.36, 0.3), shiny, Vector3(0, 0.85, z - 0.2), Vector3(0.45, 0, 0))
	var bar_y := 1.12 if cruiser else 0.98
	_rod(root, mats.dark, Vector3(-0.34, bar_y, z - 0.34), Vector3(0.34, bar_y, z - 0.34), 0.022)
	_part(root, _box(0.16, 0.12, 0.08), mats.head, Vector3(0, 0.95, z - 0.03))
	_part(root, _box(0.12, 0.07, 0.05), mats.tail, Vector3(0, seat_y, -0.89))
	_rod(root, mats.rim, Vector3(0.17, 0.36, 0.15), Vector3(0.17, 0.45 if cruiser else 0.6, -z - 0.05), 0.05)

	# the rider, visible only while someone is on the bike
	var rider := Node3D.new()
	rider.name = "Rider"
	rider.visible = false
	root.add_child(rider)
	var jacket := _mat(Color(0.05, 0.05, 0.06), 0.6)
	var jeans := _mat(Color(0.06, 0.09, 0.16), 0.85)
	var hip := Vector3(0, seat_y + 0.13, -0.3)
	var chest := Vector3(0, seat_y + 0.58, -0.1 if cruiser else 0.05)
	_rod(rider, jacket, hip, chest, 0.16)
	for x in [-1.0, 1.0]:
		var knee := Vector3(x * 0.2, seat_y - 0.04, 0.15)
		_rod(rider, jeans, hip + Vector3(x * 0.1, 0, 0), knee, 0.08)
		_rod(rider, jeans, knee, Vector3(x * 0.2, 0.36, 0.3 if cruiser else 0.0), 0.065)
		var elbow := Vector3(x * 0.29, chest.y - 0.2, 0.18)
		_rod(rider, jacket, chest + Vector3(x * 0.18, 0, 0), elbow, 0.055)
		_rod(rider, jacket, elbow, Vector3(x * 0.3, bar_y, z - 0.34), 0.047)
	var helmet := SphereMesh.new()
	helmet.radius = 0.15
	helmet.height = 0.3
	_part(rider, helmet, shiny, chest + Vector3(0, 0.3, 0.07))
	return root
