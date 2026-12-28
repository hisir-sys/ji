class_name SFVehicleSpecs
extends RefCounted
## The drivable fleet. The body shapes below are only for the traffic and parked cars.

const CARS := "res://assets/cars/"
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
# traffic and parked cars use these three, in this order
const TRAFFIC := [SALOON, SUV, HATCH]

const LIST := [
	{"title": "Cobra", "glb": "res://assets/cars/Cobra.glb", "drifter": true, "mass": 1100.0, "accel": 11.5, "top_speed": 72.0, "grip": 1.15, "seat": Vector3(0.33, 0.28, -0.45)},
	{"title": "R8", "glb": "res://assets/cars/R8.glb", "drive": "all", "mass": 1600.0, "accel": 11.0, "top_speed": 88.0, "grip": 1.35, "seat": Vector3(0.36, 0.28, -0.1)},
	{"title": "Jaguar Mk2", "glb": "res://assets/cars/Jaguar_MK2.glb", "drifter": true, "mass": 1500.0, "accel": 6.5, "top_speed": 55.0, "grip": 1.0, "seat": Vector3(0.37, 0.46, -0.05)},
	{"title": "Z28", "glb": "res://assets/cars/Z28.glb", "drifter": true, "mass": 1550.0, "accel": 10.0, "top_speed": 74.0, "grip": 1.15, "seat": Vector3(0.38, 0.36, -0.3)},
	{"title": "Porsche 911 GTS", "glb": CARS + "Porsche_911_Carrera_GTS.glb", "rig": true, "tyre": "", "mass": 1500.0, "accel": 11.5, "top_speed": 86.0, "grip": 1.35, "seat": Vector3(0.36, 0.3, -0.2), "drifter": true},
	{"title": "Mercedes Coupe Black", "glb": CARS + "Mercedes_Coupe_Black.glb", "rig": true, "tyre": "15 - Default", "mass": 1650.0, "accel": 9.0, "top_speed": 70.0, "grip": 1.2, "seat": Vector3(0.37, 0.32, -0.25)},
	{"title": "Mercedes Coupe Red", "glb": CARS + "Mercedes_Coupe_Red.glb", "rig": true, "tyre": "15 - Default", "mass": 1650.0, "accel": 9.0, "top_speed": 70.0, "grip": 1.2, "seat": Vector3(0.37, 0.32, -0.25)},
	{"title": "Mercedes Coupe Silver", "glb": CARS + "Mercedes_Coupe_Silver.glb", "rig": true, "tyre": "15 - Default", "mass": 1650.0, "accel": 9.0, "top_speed": 70.0, "grip": 1.2, "seat": Vector3(0.37, 0.32, -0.25)},
	{"title": "Mercedes Coupe White", "glb": CARS + "Mercedes_Coupe_White.glb", "rig": true, "tyre": "15 - Default", "mass": 1650.0, "accel": 9.0, "top_speed": 70.0, "grip": 1.2, "seat": Vector3(0.37, 0.32, -0.25)},
	{"title": "Range Rover Evoque Black", "glb": CARS + "Range_Rover_Evoque_Black.glb", "rig": true, "tyre": "15 - Default", "mass": 1850.0, "accel": 6.5, "top_speed": 58.0, "grip": 1.1, "seat": Vector3(0.38, 0.6, -0.1), "drive": "all"},
	{"title": "Range Rover Evoque Blue", "glb": CARS + "Range_Rover_Evoque_Blue.glb", "rig": true, "tyre": "15 - Default", "mass": 1850.0, "accel": 6.5, "top_speed": 58.0, "grip": 1.1, "seat": Vector3(0.38, 0.6, -0.1), "drive": "all"},
	{"title": "Range Rover Evoque White", "glb": CARS + "Range_Rover_Evoque_White.glb", "rig": true, "tyre": "15 - Default", "mass": 1850.0, "accel": 6.5, "top_speed": 58.0, "grip": 1.1, "seat": Vector3(0.38, 0.6, -0.1), "drive": "all"},
	{"title": "VW Beetle Black", "glb": CARS + "VW_Beetle_Black.glb", "rig": true, "tyre": "15 - Default", "mass": 1300.0, "accel": 5.5, "top_speed": 48.0, "grip": 1.1, "seat": Vector3(0.33, 0.42, -0.15)},
	{"title": "VW Beetle White", "glb": CARS + "VW_Beetle_White.glb", "rig": true, "tyre": "15 - Default", "mass": 1300.0, "accel": 5.5, "top_speed": 48.0, "grip": 1.1, "seat": Vector3(0.33, 0.42, -0.15)},
	{"title": "VW Beetle Yellow", "glb": CARS + "VW_Beetle_Yellow.glb", "rig": true, "tyre": "15 - Default", "mass": 1300.0, "accel": 5.5, "top_speed": 48.0, "grip": 1.1, "seat": Vector3(0.33, 0.42, -0.15)},
	{"title": "Cargo van", "glb": CARS + "Cargo_Van_Blue.glb", "rig": true, "tyre": "M_Tyre_Rubber", "mass": 2300.0, "accel": 4.6, "top_speed": 42.0, "grip": 1.0, "seat": Vector3(0.42, 1.1, 0.9)},
	{"title": "Motorcycle", "glb": CARS + "Motorcycle.glb", "rig": true, "bike": "sport", "hubs": [[0.73, 0.37, 0.36], [-0.73, 0.39, 0.36]],
		"paint_parts": {"paint": [AABB(Vector3(-0.16, 0.76, 0.0), Vector3(0.32, 0.22, 0.42)), AABB(Vector3(-0.14, 0.66, -0.86), Vector3(0.28, 0.24, 0.34))],
			"leather": [AABB(Vector3(-0.15, 0.73, -0.52), Vector3(0.3, 0.14, 0.45))]},
		"pose": {"hip": Vector3(0, 0.86, -0.3), "lean": 0.68, "hand": Vector3(0.27, 1.03, 0.24), "foot": Vector3(0.2, 0.46, 0.06)}, "mass": 280.0, "accel": 9.0, "top_speed": 60.0, "grip": 1.15},
	{"title": "Giant bicycle", "glb": CARS + "Bicycle_Giant.glb", "rig": true, "bike": "sport", "pedal": true, "scale": 1.15, "pedals": "Material.022", "crank": Vector3(0.0, 0.31, -0.1),
		"pose": {"hip": Vector3(0, 1.12, -0.36), "lean": 1.05, "hand": Vector3(0.21, 1.08, 0.49), "foot": Vector3(0.14, 0.31, -0.1)}, "mass": 90.0, "accel": 3.0, "top_speed": 12.0, "grip": 1.1},
	{"title": "Supra", "glb": "res://assets/cars/Supra.glb", "drifter": true, "mass": 1500.0, "accel": 11.0, "top_speed": 82.0, "grip": 1.2, "rhd": true, "seat": Vector3(-0.36, 0.28, -0.32)},
	{"title": "Concept GT", "model": CONCEPT, "seat": Vector3(0.37, 0.3, -0.2), "mass": 1350.0, "accel": 10.0, "top_speed": 78.0, "grip": 1.2, "drifter": true,
		"length": 4.4, "half": 0.98, "axle": 1.35, "wheel": 0.35, "height": 1.25},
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
static func build(spec: Dictionary, _mats: Dictionary) -> Array:
	if spec.has("rig"):
		return SFModelRig.build(spec)
	if spec.has("glb"):
		return _rigged(spec)
	if spec.has("model"):
		return _model(spec)
	push_error("vehicle has no model: " + str(spec.title))
	return []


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
