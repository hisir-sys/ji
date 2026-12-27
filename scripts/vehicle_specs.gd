class_name SFVehicleSpecs
extends RefCounted
## The drivable fleet. Bodies are generic designs, not real makes (see SFCarMesh for the format).

const CONCEPT := "res://assets/cars/concept_gt.glb"

# ------------------------------------------------ body shapes
const SALOON := {"length": 4.75, "half": 0.93, "axle": 1.43, "wheel": 0.34,
	"top": [[-2.37, 0.86], [-2.2, 0.99], [-1.55, 1.03], [-0.6, 0.97], [0.85, 0.95], [1.55, 0.87], [2.15, 0.76], [2.37, 0.6]],
	"roof": [[-1.6, 1.03], [-1.05, 1.34], [-0.45, 1.45], [0.15, 1.43], [0.55, 1.31], [1.15, 0.95]],
	"pillars": [-0.28], "doors": [-0.98, -0.28, 0.98], "handles": [-0.8, -0.1]}
const SUV := {"length": 4.65, "half": 0.97, "axle": 1.43, "wheel": 0.39, "clearance": 0.26, "cladding": true, "rack": true,
	"top": [[-2.32, 1.0], [-2.2, 1.14], [-1.3, 1.15], [0.8, 1.11], [1.55, 1.04], [2.1, 0.94], [2.32, 0.72]],
	"roof": [[-2.22, 1.16], [-1.98, 1.66], [-1.3, 1.77], [0.1, 1.76], [0.5, 1.66], [1.12, 1.11]],
	"pillars": [-1.3, -0.25], "doors": [-1.22, -0.25, 0.95], "handles": [-1.0, -0.05], "tumblehome": 0.16}
const HATCH := {"length": 4.15, "half": 0.9, "axle": 1.28, "wheel": 0.33,
	"top": [[-2.07, 0.9], [-1.95, 1.03], [-1.0, 1.02], [0.6, 0.98], [1.3, 0.89], [1.85, 0.77], [2.07, 0.6]],
	"roof": [[-1.98, 1.04], [-1.72, 1.38], [-1.05, 1.5], [0.0, 1.48], [0.4, 1.36], [1.02, 0.98]],
	"pillars": [-0.3], "doors": [-0.95, -0.3, 0.86], "handles": [-0.75, -0.12]}
const COUPE := {"length": 4.45, "half": 0.93, "axle": 1.35, "wheel": 0.33, "clearance": 0.17, "wing": true,
	"top": [[-2.22, 0.82], [-2.1, 0.93], [-1.4, 0.96], [-0.6, 0.9], [0.6, 0.89], [1.4, 0.8], [2.0, 0.68], [2.22, 0.52]],
	"roof": [[-1.45, 0.96], [-0.85, 1.2], [-0.35, 1.3], [0.05, 1.28], [0.4, 1.18], [1.0, 0.89]],
	"pillars": [-0.55], "doors": [-0.6, 0.85], "handles": [-0.4]}
const SUPER := {"length": 4.55, "half": 1.0, "axle": 1.36, "wheel": 0.34, "clearance": 0.13, "wing": true, "flare": 0.04,
	"nose_taper": 0.2, "tumblehome": 0.28, "grille": false, "tail_bar": 1.5,
	"top": [[-2.27, 0.84], [-2.1, 0.93], [-1.4, 0.95], [-0.4, 0.8], [0.7, 0.76], [1.4, 0.7], [2.0, 0.54], [2.27, 0.36]],
	"roof": [[-1.5, 0.95], [-0.75, 1.1], [-0.15, 1.17], [0.25, 1.14], [0.65, 1.03], [1.4, 0.71]],
	"pillars": [-0.5], "doors": [-0.55, 0.85], "handles": [], "seat_z": -0.1}
const SPORTS := {"length": 4.45, "half": 0.95, "axle": 1.3, "wheel": 0.34, "clearance": 0.16, "flare": 0.06, "grille": false,
	"nose_taper": 0.2, "tumblehome": 0.26, "tail_bar": 1.6,
	"top": [[-2.22, 0.66], [-2.05, 0.82], [-1.3, 0.95], [-0.5, 0.9], [0.7, 0.86], [1.4, 0.76], [2.0, 0.63], [2.22, 0.48]],
	"roof": [[-1.85, 0.86], [-1.1, 1.1], [-0.4, 1.3], [0.1, 1.28], [0.45, 1.16], [0.98, 0.87]],
	"pillars": [-0.62], "doors": [-0.65, 0.8], "handles": [-0.45]}
const MUSCLE := {"length": 4.9, "half": 0.97, "axle": 1.48, "wheel": 0.36, "clearance": 0.18, "flare": 0.045, "tail_bar": 1.4, "grille_w": 1.35,
	"nose_taper": 0.07,
	"top": [[-2.45, 0.9], [-2.3, 1.0], [-1.6, 1.03], [-0.9, 0.97], [0.5, 0.96], [1.6, 0.93], [2.25, 0.86], [2.45, 0.72]],
	"roof": [[-1.6, 1.01], [-0.95, 1.27], [-0.5, 1.36], [-0.05, 1.34], [0.25, 1.24], [0.78, 0.96]],
	"pillars": [-0.65], "doors": [-0.7, 0.75], "handles": [-0.5], "seat_z": -0.4}
const EV := {"length": 4.72, "half": 0.94, "axle": 1.45, "wheel": 0.35, "grille": false, "tail_bar": 1.6, "nose_taper": 0.19,
	"top": [[-2.36, 0.94], [-2.2, 1.07], [-1.5, 1.07], [-0.4, 0.97], [1.0, 0.93], [1.7, 0.82], [2.18, 0.7], [2.36, 0.54]],
	"roof": [[-2.0, 1.08], [-1.2, 1.34], [-0.4, 1.46], [0.25, 1.43], [0.7, 1.28], [1.4, 0.92]],
	"pillars": [-0.28], "doors": [-1.0, -0.28, 0.98], "handles": [-0.78, -0.08], "roof_key": "glass"}
const BIG_SUV := {"length": 5.3, "half": 1.03, "axle": 1.65, "wheel": 0.42, "clearance": 0.28, "rack": true, "grille_w": 1.2, "nose_taper": 0.06,
	"top": [[-2.65, 1.1], [-2.55, 1.22], [-1.4, 1.22], [0.9, 1.2], [1.8, 1.16], [2.5, 1.08], [2.65, 0.85]],
	"roof": [[-2.6, 1.24], [-2.45, 1.86], [-1.7, 1.94], [0.4, 1.93], [0.75, 1.83], [1.25, 1.2]],
	"pillars": [-1.45, -0.25], "doors": [-1.35, -0.25, 1.1], "handles": [-1.12, -0.02], "tumblehome": 0.11, "roof_drop": 0.14}
const OFFROAD := {"length": 4.3, "half": 0.95, "axle": 1.42, "wheel": 0.43, "clearance": 0.36, "cladding": true, "spare": true, "rack": true,
	"flare": 0.09, "nose_taper": 0.04, "tail_taper": 0.02, "tumblehome": 0.08, "roof_drop": 0.12,
	"top": [[-2.15, 1.15], [-2.05, 1.19], [0.5, 1.19], [1.9, 1.14], [2.15, 1.0]],
	"roof": [[-2.1, 1.2], [-2.04, 1.82], [-1.8, 1.89], [0.35, 1.89], [0.55, 1.82], [0.85, 1.2]],
	"pillars": [-1.1, -0.15], "doors": [-1.08, -0.15, 0.8], "handles": [-0.9, 0.05]}
const PICKUP := {"length": 5.45, "half": 1.0, "axle": 1.75, "wheel": 0.43, "clearance": 0.32, "bed": true, "cladding": true, "flare": 0.06,
	"nose_taper": 0.05, "grille_w": 1.2, "tumblehome": 0.15,
	"top": [[-2.72, 1.14], [-2.6, 1.2], [-0.4, 1.2], [0.9, 1.19], [1.9, 1.14], [2.55, 1.06], [2.72, 0.82]],
	"roof": [[-0.5, 1.22], [-0.38, 1.85], [0.1, 1.95], [0.8, 1.92], [1.1, 1.8], [1.65, 1.18]],
	"pillars": [0.45], "doors": [-0.3, 0.45, 1.4], "handles": [-0.05, 0.68], "seat_z": 0.45}
const VAN := {"length": 5.1, "half": 1.0, "axle": 1.62, "wheel": 0.36, "clearance": 0.25, "cladding": true, "blind_to": 0.55,
	"nose_taper": 0.1, "tumblehome": 0.09, "roof_drop": 0.14,
	"top": [[-2.55, 1.05], [-2.45, 1.2], [1.6, 1.18], [2.3, 0.98], [2.55, 0.7]],
	"roof": [[-2.52, 1.22], [-2.42, 2.22], [-1.9, 2.32], [0.9, 2.3], [1.4, 2.08], [2.12, 1.1]],
	"pillars": [0.65], "doors": [-0.4, 0.65, 1.6], "handles": [0.85], "seat_z": 0.95}
const STEP_VAN := {"length": 5.6, "half": 1.08, "axle": 1.85, "wheel": 0.42, "clearance": 0.34, "blind_to": 1.5, "flare": 0.02,
	"nose_taper": 0.02, "tail_taper": 0.0, "tumblehome": 0.02, "roof_drop": 0.1,
	"top": [[-2.8, 1.35], [-2.7, 1.42], [2.3, 1.42], [2.65, 1.3], [2.8, 1.0]],
	"roof": [[-2.78, 1.45], [-2.72, 2.6], [-2.5, 2.7], [1.95, 2.7], [2.2, 2.55], [2.55, 1.4]],
	"pillars": [1.55], "doors": [1.55, 2.3], "handles": [1.75], "seat_z": 1.7}
const CLASSIC := {"length": 5.0, "half": 0.97, "axle": 1.45, "wheel": 0.36, "clearance": 0.26, "roof_key": "white", "flare": 0.05, "grille_w": 1.4,
	"nose_taper": 0.1,
	"top": [[-2.5, 1.02], [-2.35, 1.14], [-1.7, 1.06], [-0.9, 0.99], [0.6, 1.02], [1.7, 1.0], [2.3, 0.94], [2.5, 0.72]],
	"roof": [[-1.35, 1.04], [-1.05, 1.42], [-0.55, 1.55], [0.3, 1.54], [0.6, 1.45], [0.92, 1.03]],
	"pillars": [-0.35], "doors": [-0.35, 0.85], "handles": [-0.15], "seat_z": -0.2}

# traffic and parked cars use these three, in this order
const TRAFFIC := [SALOON, SUV, HATCH]

const LIST := [
	{"title": "Supra", "glb": "res://assets/cars/Supra.glb", "drifter": true, "mass": 1500.0, "accel": 11.0, "top_speed": 82.0, "grip": 1.2, "rhd": true, "seat": Vector3(-0.36, 0.28, -0.32)},
	{"title": "Cobra", "glb": "res://assets/cars/Cobra.glb", "drifter": true, "mass": 1100.0, "accel": 11.5, "top_speed": 72.0, "grip": 1.15, "seat": Vector3(0.33, 0.28, -0.45)},
	{"title": "R8", "glb": "res://assets/cars/R8.glb", "drive": "all", "mass": 1600.0, "accel": 11.0, "top_speed": 88.0, "grip": 1.35, "seat": Vector3(0.36, 0.28, -0.1)},
	{"title": "Jaguar Mk2", "glb": "res://assets/cars/Jaguar_MK2.glb", "drifter": true, "mass": 1500.0, "accel": 6.5, "top_speed": 55.0, "grip": 1.0, "seat": Vector3(0.37, 0.46, -0.05)},
	{"title": "Z28", "glb": "res://assets/cars/Z28.glb", "drifter": true, "mass": 1550.0, "accel": 10.0, "top_speed": 74.0, "grip": 1.15, "seat": Vector3(0.38, 0.36, -0.3)},
	{"title": "Concept GT", "model": CONCEPT, "seat": Vector3(0.37, 0.3, -0.2), "mass": 1350.0, "accel": 10.0, "top_speed": 78.0, "grip": 1.2, "drifter": true,
		"length": 4.4, "half": 0.98, "axle": 1.35, "wheel": 0.35, "height": 1.25},
	{"title": "Sport bike", "bike": "sport", "mass": 260.0, "accel": 11.0, "top_speed": 72.0, "grip": 1.2, "paint": Color(0.02, 0.1, 0.5),
		"length": 2.1, "axle": 0.72, "wheel": 0.32},
	{"title": "Drift coupe", "drifter": true, "body": COUPE, "mass": 1250.0, "accel": 8.5, "top_speed": 66.0, "grip": 1.05, "paint": Color(0.55, 0.03, 0.03)},
	{"title": "Supercar", "body": SUPER, "mass": 1400.0, "accel": 11.0, "top_speed": 85.0, "grip": 1.3, "paint": Color(0.9, 0.55, 0.01)},
	{"title": "Sports fastback", "body": SPORTS, "mass": 1420.0, "accel": 9.5, "top_speed": 76.0, "grip": 1.25, "paint": Color(0.08, 0.45, 0.05)},
	{"title": "Muscle car", "body": MUSCLE, "drifter": true, "mass": 1750.0, "accel": 9.0, "top_speed": 68.0, "grip": 1.05, "paint": Color(0.02, 0.09, 0.4)},
	{"title": "Cruiser bike", "bike": "cruiser", "mass": 320.0, "accel": 7.5, "top_speed": 52.0, "grip": 1.15, "paint": Color(0.25, 0.01, 0.01),
		"length": 2.3, "axle": 0.82, "wheel": 0.33},
	{"title": "Electric sedan", "body": EV, "drive": "all", "mass": 1850.0, "accel": 9.0, "top_speed": 66.0, "grip": 1.15, "paint": Color(0.42, 0.02, 0.02)},
	{"title": "Saloon", "body": SALOON, "mass": 1500.0, "accel": 6.0, "top_speed": 55.0, "grip": 1.1, "paint": Color(0.5, 0.52, 0.55)},
	{"title": "Hatchback", "body": HATCH, "mass": 1150.0, "accel": 5.8, "top_speed": 48.0, "grip": 1.1, "paint": Color(0.04, 0.2, 0.14)},
	{"title": "SUV", "body": SUV, "drive": "all", "mass": 1950.0, "accel": 5.5, "top_speed": 50.0, "grip": 1.05, "paint": Color(0.16, 0.17, 0.18)},
	{"title": "Adventure bike", "bike": "adventure", "mass": 300.0, "accel": 8.5, "top_speed": 58.0, "grip": 1.15, "paint": Color(0.6, 0.62, 0.64),
		"length": 2.2, "axle": 0.76, "wheel": 0.35},
	{"title": "Large SUV", "body": BIG_SUV, "drive": "all", "mass": 2600.0, "accel": 5.5, "top_speed": 50.0, "grip": 1.0, "paint": Color(0.78, 0.78, 0.76)},
	{"title": "Off-roader", "body": OFFROAD, "drive": "all", "mass": 1900.0, "accel": 5.0, "top_speed": 42.0, "grip": 1.05, "paint": Color(0.12, 0.17, 0.08)},
	{"title": "Pickup", "body": PICKUP, "mass": 2300.0, "accel": 5.5, "top_speed": 46.0, "grip": 1.0, "paint": Color(0.03, 0.14, 0.4)},
	{"title": "Cargo van", "body": VAN, "mass": 2200.0, "accel": 4.6, "top_speed": 42.0, "grip": 1.0, "paint": Color(0.85, 0.86, 0.86)},
	{"title": "Step van", "body": STEP_VAN, "mass": 3200.0, "accel": 3.8, "top_speed": 34.0, "grip": 0.95, "paint": Color(0.86, 0.85, 0.8)},
	{"title": "Classic '50s", "body": CLASSIC, "mass": 1700.0, "accel": 5.0, "top_speed": 42.0, "grip": 0.95, "paint": Color(0.03, 0.35, 0.42)},
	{"title": "Scooter", "bike": "scooter", "mass": 180.0, "accel": 4.0, "top_speed": 26.0, "grip": 1.1, "paint": Color(0.1, 0.12, 0.16),
		"length": 1.8, "axle": 0.65, "wheel": 0.24},
]


## Fills in a vehicle's own copy of its spec with the sizes of its body.
static func resolve(spec: Dictionary) -> Dictionary:
	if spec.has("body"):
		var body: Dictionary = spec.body
		for key in ["length", "half", "axle", "wheel"]:
			spec[key] = body[key]
		var high := 0.0
		for p in body.roof:
			high = maxf(high, p[1])
		spec.height = high
	return spec


## [body node, wheel entries] for one resolved spec. Each wheel node holds a child that spins.
static func build(spec: Dictionary, mats: Dictionary) -> Array:
	if spec.has("glb"):
		return _rigged(spec)
	if spec.has("model"):
		return _model(spec)
	var bike: String = spec.get("bike", "")
	var own := mats.duplicate()
	own.paint = _paint(spec.paint)
	var body := MeshInstance3D.new()
	if bike != "":
		body.mesh = SFBikeMesh.build(spec, own)
	else:
		own.glass = _clear_glass()
		body.mesh = SFCarMesh.build(spec.body, 0, own, false, true)
	var wheels: Array = []
	for front in [true, false]:
		var s := SFCarMesh.Surfaces.new(mats)
		var width := 0.25
		if bike != "":
			width = 0.11 if front else (0.21 if bike == "cruiser" or bike == "sport" else 0.15)
		for x in ([0.0] if bike != "" else [-1.0, 1.0]):
			var steer := Node3D.new()
			var spin := MeshInstance3D.new()
			steer.add_child(spin)
			var w := SFCarMesh.Surfaces.new(mats)
			if bike != "":
				SFBikeMesh.wheel(w, spec.wheel, width, bike)
			else:
				SFCarMesh.wheel(w, Vector3.ZERO, x, spec.wheel, width, 0)
			spin.mesh = w.commit()
			var px: float = x * (float(spec.half) - 0.14) if bike == "" else 0.0
			wheels.append({"node": steer, "front": front,
					"pos": Vector3(px, spec.wheel, float(spec.axle) * (1.0 if front else -1.0))})
	return [body, wheels]


static func _paint(colour: Color) -> ShaderMaterial:
	var own := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = load("res://shaders/car_paint.gdshader").code.replace("COLOR.rgb", "paint.rgb").replace("varying vec3 local;", "varying vec3 local;\nuniform vec4 paint : source_color;")
	own.shader = shader
	own.set_shader_parameter("paint", colour.linear_to_srgb())
	return own


static func _clear_glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.12, 0.15, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.02
	m.metallic = 0.9
	return m


## The detailed concept car (see assets/cars/LICENSE.txt). Its wheels are re-hung so they steer and spin.
static func _model(spec: Dictionary) -> Array:
	var root: Node3D = load(spec.model).instantiate()
	# the logo and number plate are trademarks that the model's licence does not cover
	for hidden in ["License Plate", "InteriorSteeringEmblem"]:
		var n := root.find_child(hidden.replace(" ", "_"), true, false)
		if not n:
			n = root.find_child(hidden, true, false)
		if n:
			n.free()
	# Godot has no light transmission, so the model's windows come out solid white: use our own glass
	var glass := _clear_glass()
	for mesh_node in root.find_children("*", "MeshInstance3D", true, false):
		for i in mesh_node.mesh.get_surface_count():
			var material: Material = mesh_node.mesh.surface_get_material(i)
			if material and material.resource_name == "Glass":
				mesh_node.set_surface_override_material(i, glass)
	var holder := Node3D.new()
	holder.add_child(root)
	var parts := {}
	for name_ in ["WheelFrontL", "WheelFrontR", "WheelRearL", "WheelRearR"]:
		parts[name_] = root.find_child(name_, true, false)
	var at := func(n: Node3D) -> Transform3D:
		var t := n.transform
		var p := n.get_parent()
		while p != holder:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		return t
	var front: Vector3 = at.call(parts.WheelFrontL).origin
	var rear: Vector3 = at.call(parts.WheelRearL).origin
	# turn and shift the model so it faces +Z with its wheels on the road
	var yaw := atan2(-(front - rear).x, (front - rear).z)
	# the middle of all four wheels, not just of one side
	var middle: Vector3 = (front + rear + at.call(parts.WheelFrontR).origin + at.call(parts.WheelRearR).origin) * 0.25
	root.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -Vector3(middle.x, 0, middle.z)) * root.transform
	front = at.call(parts.WheelFrontL).origin
	spec.axle = absf(front.z)
	spec.wheel = front.y
	spec.half = absf(front.x) + 0.14
	var wheels: Array = []
	for name_ in parts:
		var node: Node3D = parts[name_]
		var t: Transform3D = at.call(node)
		for part in [node] + node.find_children("*", "", true, false):
			part.owner = null
		node.get_parent().remove_child(node)
		var steer := Node3D.new()
		var spin := Node3D.new()
		steer.add_child(spin)
		spin.add_child(node)
		node.transform = Transform3D(t.basis, Vector3.ZERO)
		wheels.append({"node": steer, "front": name_.begins_with("WheelFront"), "pos": t.origin})
	return [holder, wheels]


## False for a model that has not been added to the project yet, so the garage can skip it.
static func present(spec: Dictionary) -> bool:
	return not spec.has("glb") or ResourceLoader.exists(spec.glb)


## Cars rigged with Wheel_XX (holding Spin_XX and Caliper_XX) and Door_X nodes, facing +Z.
static func _rigged(spec: Dictionary) -> Array:
	var root: Node3D = load(spec.glb).instantiate()
	_add_grain(root)
	var box := AABB()
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.name == "Body":
			box = m.transform * m.get_aabb()
	var front: Node3D = root.find_child("Wheel_FL", true, false)
	var rear: Node3D = root.find_child("Wheel_RL", true, false)
	# centre the axles on the origin so the weight sits evenly on both
	var shift := -(front.position.z + rear.position.z) * 0.5
	spec.axle = (front.position.z - rear.position.z) * 0.5
	spec.wheel = front.position.y
	spec.half = absf(front.position.x) + 0.14
	spec.length = box.size.z
	spec.height = box.end.y
	var wheels: Array = []
	for corner in ["FL", "FR", "RL", "RR"]:
		var node: Node3D = root.find_child("Wheel_" + corner, true, false)
		for part in [node] + node.find_children("*", "", true, false):
			part.owner = null
		node.get_parent().remove_child(node)
		wheels.append({"node": node, "front": corner.begins_with("F"), "pos": node.position + Vector3(0, 0, shift)})
	root.position.z += shift
	return [root, wheels]


## Fine surface grain for leather and rubber, which the model files give only as flat colours.
static func _add_grain(root: Node) -> void:
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			if not mat or mat.normal_enabled or not (mat.resource_name == "leather" or mat.resource_name == "tyre"):
				continue
			var noise := FastNoiseLite.new()
			noise.noise_type = FastNoiseLite.TYPE_CELLULAR
			noise.frequency = 0.09
			var grain := NoiseTexture2D.new()
			grain.noise = noise
			grain.seamless = true
			grain.as_normal_map = true
			grain.bump_strength = 3.0
			mat.normal_enabled = true
			mat.normal_texture = grain
			mat.normal_scale = 0.5
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3.ONE * 7.0
