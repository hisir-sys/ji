class_name SFVehicleSpecs
extends RefCounted
## The drivable fleet: every car is a real .glb asset. The same assets fill the streets too:
## STREET lists which ones are parked along the kerbs and driven as traffic, and how common each is.

const CARS := "res://assets/cars/"
const CONCEPT := "res://assets/cars/concept_gt.glb"

## "tint" names the body paint materials that take a per-car colour; cars without it keep their
## baked paintwork.
const LIST := [
	{"title": "Cobra", "glb": "res://assets/cars/Cobra.glb", "drifter": true, "mass": 1100.0, "accel": 11.5, "top_speed": 72.0, "grip": 1.15, "seat": Vector3(0.33, 0.28, -0.45),
		"tint": ["Paint Metallic Black #2", "Paint Metallic Cool Grey #1", "Paint Metallic Orange peel Grey #1"]},
	{"title": "Z28", "glb": "res://assets/cars/Z28.glb", "drifter": true, "mass": 1550.0, "accel": 10.0, "top_speed": 74.0, "grip": 1.15, "seat": Vector3(0.38, 0.36, -0.3),
		"tint": ["CarPaint"]},
	{"title": "Jaguar Mk2", "glb": "res://assets/cars/Jaguar_MK2.glb", "drifter": true, "mass": 1500.0, "accel": 6.5, "top_speed": 55.0, "grip": 1.0, "seat": Vector3(0.37, 0.46, -0.05),
		"tint": ["body_color_mk2"]},
	{"title": "R8", "glb": "res://assets/cars/R8.glb", "drive": "all", "mass": 1600.0, "accel": 11.0, "top_speed": 88.0, "grip": 1.35, "seat": Vector3(0.36, 0.28, -0.1),
		"tint": ["body_color"]},
	{"title": "Supra", "glb": "res://assets/cars/Supra.glb", "drifter": true, "mass": 1500.0, "accel": 11.0, "top_speed": 82.0, "grip": 1.2, "rhd": true, "seat": Vector3(-0.36, 0.28, -0.32),
		"tint": ["body_color"]},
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
	{"title": "Concept GT", "model": CONCEPT, "seat": Vector3(0.37, 0.3, -0.2), "mass": 1350.0, "accel": 10.0, "top_speed": 78.0, "grip": 1.2, "drifter": true,
		"length": 4.4, "half": 0.98, "axle": 1.35, "wheel": 0.35, "height": 1.25},
]

## Which real cars are parked and driving around: weights favour the hero cars (Cobra, Z28, Jaguar
## Mk2, R8, Supra), and fixed-colour variants carry the colour their baked paintwork has.
const STREET := [
	{"title": "Cobra", "weight": 20.0},
	{"title": "Z28", "weight": 19.0},
	{"title": "Jaguar Mk2", "weight": 15.0},
	{"title": "R8", "weight": 13.0},
	{"title": "Supra", "weight": 9.0},
	{"title": "Porsche 911 GTS", "weight": 5.0, "colour": Color(0.08, 0.2, 0.46)},
	{"title": "Mercedes Coupe Black", "weight": 2.4, "colour": Color(0.03, 0.03, 0.035)},
	{"title": "Mercedes Coupe Silver", "weight": 2.0, "colour": Color(0.6, 0.62, 0.65)},
	{"title": "Mercedes Coupe White", "weight": 1.6, "colour": Color(0.85, 0.85, 0.84)},
	{"title": "Mercedes Coupe Red", "weight": 1.2, "colour": Color(0.4, 0.03, 0.03)},
	{"title": "Range Rover Evoque Black", "weight": 2.0, "colour": Color(0.03, 0.03, 0.035)},
	{"title": "Range Rover Evoque White", "weight": 1.6, "colour": Color(0.84, 0.85, 0.84)},
	{"title": "Range Rover Evoque Blue", "weight": 1.0, "colour": Color(0.07, 0.16, 0.38)},
	{"title": "VW Beetle Yellow", "weight": 0.9, "colour": Color(0.78, 0.58, 0.08)},
	{"title": "VW Beetle White", "weight": 0.8, "colour": Color(0.84, 0.84, 0.8)},
	{"title": "VW Beetle Black", "weight": 0.5, "colour": Color(0.035, 0.035, 0.04)},
	{"title": "Cargo van", "weight": 0.5, "colour": Color(0.04, 0.12, 0.46)},
]

## Street paint colours for the cars whose body paint is tinted per car (the others keep the colour
## their model was built with - see STREET "colour").
const PAINT := [Color(0.85, 0.86, 0.87), Color(0.05, 0.05, 0.06), Color(0.42, 0.44, 0.47), Color(0.62, 0.64, 0.66),
		Color(0.55, 0.05, 0.05), Color(0.06, 0.16, 0.38), Color(0.9, 0.9, 0.88), Color(0.16, 0.17, 0.18),
		Color(0.04, 0.2, 0.14), Color(0.45, 0.3, 0.15), Color(0.7, 0.72, 0.74), Color(0.75, 0.55, 0.05)]


## Index into STREET for a deterministic roll in [0, 1), weighted so the hero cars (Cobra, Z28,
## Jaguar Mk2, R8, Supra) are the ones mostly parked and driving around.
static func street_pick(roll: float) -> int:
	var total := 0.0
	for entry: Dictionary in STREET:
		total += float(entry.weight)
	var r := fposmod(roll, 1.0) * total
	var last := 0
	for i in STREET.size():
		var entry: Dictionary = STREET[i]
		r -= float(entry.weight)
		last = i
		if r < 0.0:
			return i
	return last


## Body colour of a street car. Fixed-colour models (baked paintwork) return the colour they were
## built with; tinted models pick from PAINT with `roll` in [0, 1).
static func street_colour(model: int, roll: float) -> Color:
	var entry: Dictionary = STREET[clampi(model, 0, STREET.size() - 1)]
	if entry.has("colour"):
		var fixed: Color = entry.colour
		return fixed
	var i := clampi(int(floor(fposmod(roll, 1.0) * PAINT.size())), 0, PAINT.size() - 1)
	var colour: Color = PAINT[i]
	return colour


## Index of the LIST entry called `title`, or -1.
static func index_of(title: String) -> int:
	for i in LIST.size():
		var entry: Dictionary = LIST[i]
		if String(entry.title) == title:
			return i
	return -1


## Recolours the body paint of a freshly built [body, wheels] pair (see `build`). The shared cached
## materials are never changed: the body's MeshInstance3D nodes get per-surface overrides instead.
static func tint(parts: Array, spec: Dictionary, colour: Color) -> void:
	if parts.is_empty() or colour.a <= 0.0 or not spec.has("tint"):
		return
	var names: Array = spec.tint
	var body: Node3D = parts[0]
	var copies := {}
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var mat := m.get_active_material(i) as StandardMaterial3D
			if mat == null or not names.has(mat.resource_name):
				continue
			if not copies.has(mat):
				var copy: StandardMaterial3D = mat.duplicate()
				copy.albedo_color = colour
				copies[mat] = copy
			m.set_surface_override_material(i, copies[mat] as Material)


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
