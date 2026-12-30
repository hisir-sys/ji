extends SceneTree
## Offline proxy-mesh builder for the parked / AI-traffic cars.
##
## Run from the project folder:
##   godot --headless --path <project> -s tools/car_proxy_builder.gd
##
## For every target car this loads the real GLB from res://assets/cars/, places it exactly where the
## drivable version sits (z shifted so the axle midpoint is at z = 0, y = 0 on the ground, +Z facing),
## classifies every source material into a small set of proxy material classes, decimates each class
## separately with vertex-cluster decimation (one near and one far cell size) and writes:
##   res://assets/cars/proxy/<key>_near.res, res://assets/cars/proxy/<key>_far.res
##   res://assets/cars/proxy/manifest.json
## Deterministic and re-runnable.

const OUT_DIR := "res://assets/cars/proxy"
const MANIFEST_PATH := "res://assets/cars/proxy/manifest.json"
const DEFAULT_NEAR_CELL := 0.07
const DEFAULT_FAR_CELL := 0.24
const BASE_CLASSES: Array[String] = ["paint", "glass", "chrome", "metal", "dark", "rubber", "light", "tail"]

# Exact titles and paint material names follow SFVehicleSpecs.LIST. "tyre" is only used for cars
# without Wheel_* nodes (the same rule as SFModelRig._prepare); "near_cell"/"far_cell" are optional
# per-car overrides of the decimation grid size in metres.
const CARS: Array[Dictionary] = [
	{"title": "Cobra", "key": "cobra", "glb": "res://assets/cars/Cobra.glb", "tyre": "", "near_cell": 0.083, "far_cell": 0.272,
		"paint": ["Paint Metallic Black #2", "Paint Metallic Cool Grey #1", "Paint Metallic Orange peel Grey #1"]},
	{"title": "Z28", "key": "z28", "glb": "res://assets/cars/Z28.glb", "tyre": "", "near_cell": 0.106, "far_cell": 0.347, "paint": ["CarPaint"]},
	{"title": "Jaguar Mk2", "key": "jaguar_mk2", "glb": "res://assets/cars/Jaguar_MK2.glb", "tyre": "", "near_cell": 0.112, "far_cell": 0.369, "paint": ["body_color_mk2"]},
	{"title": "R8", "key": "r8", "glb": "res://assets/cars/R8.glb", "tyre": "", "near_cell": 0.088, "far_cell": 0.324, "paint": ["body_color"]},
	{"title": "Supra", "key": "supra", "glb": "res://assets/cars/Supra.glb", "tyre": "", "near_cell": 0.113, "far_cell": 0.355, "paint": ["body_color"]},
	{"title": "Porsche 911 GTS", "key": "porsche_911_gts", "glb": "res://assets/cars/Porsche_911_Carrera_GTS.glb", "tyre": "Tire.001", "near_cell": 0.110, "far_cell": 0.356,
		"paint": ["Blue Car Paint", "Blue Car Paint.001", "Blue Car Paint.004"]},
	{"title": "Mercedes Coupe Black", "key": "mercedes_coupe_black", "glb": "res://assets/cars/Mercedes_Coupe_Black.glb", "tyre": "15 - Default", "near_cell": 0.095, "far_cell": 0.337, "paint": ["Main Color Black"]},
	{"title": "Mercedes Coupe Red", "key": "mercedes_coupe_red", "glb": "res://assets/cars/Mercedes_Coupe_Red.glb", "tyre": "15 - Default", "near_cell": 0.095, "far_cell": 0.337, "paint": ["Main Color Red"]},
	{"title": "Mercedes Coupe Silver", "key": "mercedes_coupe_silver", "glb": "res://assets/cars/Mercedes_Coupe_Silver.glb", "tyre": "15 - Default", "near_cell": 0.095, "far_cell": 0.337, "paint": ["Main Color Red"]},
	{"title": "Mercedes Coupe White", "key": "mercedes_coupe_white", "glb": "res://assets/cars/Mercedes_Coupe_White.glb", "tyre": "15 - Default", "near_cell": 0.095, "far_cell": 0.337, "paint": ["Main Color White"]},
	{"title": "Range Rover Evoque Black", "key": "range_rover_evoque_black", "glb": "res://assets/cars/Range_Rover_Evoque_Black.glb", "tyre": "15 - Default", "near_cell": 0.1085, "far_cell": 0.377, "paint": ["Main Color Black"]},
	{"title": "Range Rover Evoque Blue", "key": "range_rover_evoque_blue", "glb": "res://assets/cars/Range_Rover_Evoque_Blue.glb", "tyre": "15 - Default", "near_cell": 0.1085, "far_cell": 0.377, "paint": ["Main Color Black"]},
	{"title": "Range Rover Evoque White", "key": "range_rover_evoque_white", "glb": "res://assets/cars/Range_Rover_Evoque_White.glb", "tyre": "15 - Default", "near_cell": 0.1085, "far_cell": 0.377, "paint": ["Main Color White"]},
	{"title": "VW Beetle Black", "key": "vw_beetle_black", "glb": "res://assets/cars/VW_Beetle_Black.glb", "tyre": "15 - Default", "near_cell": 0.097, "far_cell": 0.341, "paint": ["Main Color Black"]},
	{"title": "VW Beetle White", "key": "vw_beetle_white", "glb": "res://assets/cars/VW_Beetle_White.glb", "tyre": "15 - Default", "near_cell": 0.097, "far_cell": 0.341, "paint": ["Main Color White"]},
	{"title": "VW Beetle Yellow", "key": "vw_beetle_yellow", "glb": "res://assets/cars/VW_Beetle_Yellow.glb", "tyre": "15 - Default", "near_cell": 0.097, "far_cell": 0.341, "paint": ["Material #159"]},
	{"title": "Cargo van", "key": "cargo_van", "glb": "res://assets/cars/Cargo_Van_Blue.glb", "tyre": "M_Tyre_Rubber", "near_cell": 0.123, "far_cell": 0.433, "paint": ["M_Cobalt_Paint"]},
]

var _materials: Dictionary = {}
var _failed := false


func _initialize() -> void:
	_init_materials()
	var out_abs := ProjectSettings.globalize_path(OUT_DIR)
	var dir_err := DirAccess.make_dir_recursive_absolute(out_abs)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("car_proxy_builder: cannot create %s (error %d)" % [OUT_DIR, dir_err])
		quit(1)
		return
	var manifest: Dictionary = {}
	for car: Dictionary in CARS:
		var entry := _build_car(car)
		if not entry.is_empty():
			var title: String = car["title"]
			manifest[title] = entry
	var file := FileAccess.open(MANIFEST_PATH, FileAccess.WRITE)
	if file == null:
		push_error("car_proxy_builder: cannot write %s (error %d)" % [MANIFEST_PATH, FileAccess.get_open_error()])
		_failed = true
	else:
		file.store_string(JSON.stringify(manifest, "  ", false) + "\n")
		file.close()
	if _failed:
		printerr("[proxy] finished with errors")
		quit(1)
	else:
		print("[proxy] wrote %d entries to %s" % [manifest.size(), MANIFEST_PATH])
		quit(0)


func _build_car(car: Dictionary) -> Dictionary:
	var title: String = car["title"]
	var key: String = car["key"]
	var glb: String = car["glb"]
	var packed := load(glb) as PackedScene
	if packed == null:
		push_error("car_proxy_builder: cannot load %s" % glb)
		_failed = true
		return {}
	var root := packed.instantiate() as Node3D
	if root == null:
		push_error("car_proxy_builder: %s root is not Node3D" % glb)
		_failed = true
		return {}
	var shift_z := _compute_shift_z(root, car)
	var class_pos: Dictionary = {}
	var class_nrm: Dictionary = {}
	var class_idx: Dictionary = {}
	_collect_node(root, Transform3D.IDENTITY, shift_z, car, class_pos, class_nrm, class_idx)
	root.free()

	var classes: Array[String] = []
	for base: String in BASE_CLASSES:
		if class_pos.has(base):
			classes.append(base)
	var accents: Array[String] = []
	for cls: Variant in class_pos.keys():
		var cls_name := String(cls)
		if not BASE_CLASSES.has(cls_name):
			accents.append(cls_name)
	accents.sort()
	classes.append_array(accents)

	var src_box := _source_aabb(class_pos)
	var near_cell: float = float(car.get("near_cell", DEFAULT_NEAR_CELL))
	var far_cell: float = float(car.get("far_cell", DEFAULT_FAR_CELL))
	var near_res := _build_mesh(key, "near", classes, class_pos, class_nrm, class_idx, near_cell)
	var far_res := _build_mesh(key, "far", classes, class_pos, class_nrm, class_idx, far_cell)
	var near_path := "%s/%s_near.res" % [OUT_DIR, key]
	var far_path := "%s/%s_far.res" % [OUT_DIR, key]
	var near_mesh := near_res["mesh"] as ArrayMesh
	var far_mesh := far_res["mesh"] as ArrayMesh
	var near_err := ResourceSaver.save(near_mesh, near_path)
	var far_err := ResourceSaver.save(far_mesh, far_path)
	if near_err != OK or far_err != OK:
		push_error("car_proxy_builder: save failed for %s (near %d, far %d)" % [key, near_err, far_err])
		_failed = true
	var near_tris: int = near_res["tris"]
	var far_tris: int = far_res["tris"]
	var near_classes: Array[String] = near_res["classes"]
	var classes_text := ""
	for i: int in near_classes.size():
		if i > 0:
			classes_text += ","
		classes_text += near_classes[i]
	var center := src_box.get_center()
	var size := src_box.size
	print("[proxy] %-28s shift %+0.3f  near %5d tris  far %4d tris  classes %s" % [title, shift_z, near_tris, far_tris, classes_text])
	return {
		"key": key,
		"near": near_path,
		"far": far_path,
		"tris_near": near_tris,
		"tris_far": far_tris,
		"classes_near": near_classes,
		"aabb_center": [snappedf(center.x, 0.0001), snappedf(center.y, 0.0001), snappedf(center.z, 0.0001)],
		"aabb_size": [snappedf(size.x, 0.0001), snappedf(size.y, 0.0001), snappedf(size.z, 0.0001)],
	}


## Transform of a node in root space (root.transform * ... * node.transform), as SFModelRig._place.
func _node_transform(node: Node3D, root: Node3D) -> Transform3D:
	var t := node.transform
	var p := node.get_parent()
	while p != null and p != root:
		var p3 := p as Node3D
		if p3 == null:
			break
		t = p3.transform * t
		p = p.get_parent()
	return root.transform * t


## Z shift: axle midpoint at z = 0. Wheel_* nodes first, then the tyre-material hub boxes of the
## four x/z quadrants (SFModelRig._find_tyres), then the full AABB centre as a last resort.
func _compute_shift_z(root: Node3D, car: Dictionary) -> float:
	var wheel_nodes: Array[Node] = root.find_children("Wheel*", "Node3D", true, false)
	if not wheel_nodes.is_empty():
		# Midpoint between the front axle and the rear axle, each averaged over its left/right wheel.
		var front_sum := 0.0
		var rear_sum := 0.0
		var front_n := 0
		var rear_n := 0
		for node: Node in wheel_nodes:
			var n3 := node as Node3D
			if n3 == null:
				continue
			var z := _node_transform(n3, root).origin.z
			if String(n3.name).contains("F"):
				front_sum += z
				front_n += 1
			else:
				rear_sum += z
				rear_n += 1
		if front_n > 0 and rear_n > 0:
			return -(front_sum / float(front_n) + rear_sum / float(rear_n)) * 0.5
		if front_n + rear_n > 0:
			return -(front_sum + rear_sum) / float(front_n + rear_n)
	var tyre_name: String = car["tyre"]
	var boxes: Dictionary = {}
	if tyre_name != "":
		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			var t := _node_transform(mi, root)
			for si: int in mi.mesh.get_surface_count():
				var material := mi.get_active_material(si)
				if material == null or material.resource_name != tyre_name:
					continue
				var arrays: Array = mi.mesh.surface_get_arrays(si)
				if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
					continue
				var verts: PackedVector3Array = t * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				for p: Vector3 in verts:
					var corner := Vector2i(1 if p.x > 0.0 else -1, 1 if p.z > 0.0 else -1)
					if boxes.has(corner):
						var grown: AABB = boxes[corner]
						boxes[corner] = grown.expand(p)
					else:
						boxes[corner] = AABB(p, Vector3.ZERO)
	if not boxes.is_empty():
		var front_hub := -INF
		var rear_hub := INF
		for corner: Variant in boxes.keys():
			var box: AABB = boxes[corner]
			var z := box.get_center().z
			front_hub = maxf(front_hub, z)
			rear_hub = minf(rear_hub, z)
		if front_hub > -INF and rear_hub < INF:
			return -(front_hub + rear_hub) * 0.5
	# Fallback: centre the full bounding box in z.
	var box_all := AABB()
	var first := true
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var whole: AABB = _node_transform(mi, root) * mi.get_aabb()
		box_all = whole if first else box_all.merge(whole)
		first = false
	return -box_all.get_center().z if not first else 0.0


func _collect_node(node: Node, parent_xf: Transform3D, shift_z: float, car: Dictionary, class_pos: Dictionary, class_nrm: Dictionary, class_idx: Dictionary) -> void:
	var xf := parent_xf
	var n3 := node as Node3D
	if n3 != null:
		xf = parent_xf * n3.transform
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null:
		_collect_mesh(mi, xf, shift_z, car, class_pos, class_nrm, class_idx)
	for child: Node in node.get_children():
		_collect_node(child, xf, shift_z, car, class_pos, class_nrm, class_idx)


func _collect_mesh(mi: MeshInstance3D, xf: Transform3D, shift_z: float, car: Dictionary, class_pos: Dictionary, class_nrm: Dictionary, class_idx: Dictionary) -> void:
	var final_xf := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, shift_z)) * xf
	var turn := Transform3D(final_xf.basis.orthonormalized())
	var mesh := mi.mesh
	for si: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(si)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if src_v.is_empty():
			continue
		var tv: PackedVector3Array = final_xf * src_v
		var tn := PackedVector3Array()
		if arrays[Mesh.ARRAY_NORMAL] != null:
			var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			tn = turn * src_n
		var src_idx := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			src_idx = arrays[Mesh.ARRAY_INDEX]
		else:
			src_idx.resize(tv.size())
			for k: int in tv.size():
				src_idx[k] = k
		if src_idx.is_empty():
			continue
		var mat_name := ""
		var mat: StandardMaterial3D = null
		var active: Material = mi.get_active_material(si)
		if active is StandardMaterial3D:
			mat = active as StandardMaterial3D
			mat_name = mat.resource_name
		var cls := _classify_surface(car, mat_name, mat)
		var n_ok := tn.size() == tv.size()
		# Keep only referenced vertices; compact and weld through the cluster grid later.
		var remap := PackedInt32Array()
		remap.resize(tv.size())
		remap.fill(-1)
		var p_out := PackedVector3Array()
		var n_out := PackedVector3Array()
		var i_out := PackedInt32Array()
		i_out.resize(src_idx.size())
		for k: int in src_idx.size():
			var old: int = src_idx[k]
			var ni: int = remap[old]
			if ni < 0:
				ni = p_out.size()
				remap[old] = ni
				p_out.append(tv[old])
				n_out.append(tn[old] if n_ok else Vector3.ZERO)
			i_out[k] = ni
		var cp: PackedVector3Array = class_pos.get(cls, PackedVector3Array())
		var cn: PackedVector3Array = class_nrm.get(cls, PackedVector3Array())
		var ci: PackedInt32Array = class_idx.get(cls, PackedInt32Array())
		var base := cp.size()
		cp.append_array(p_out)
		cn.append_array(n_out)
		if base == 0:
			ci.append_array(i_out)
		else:
			for k: int in i_out.size():
				ci.append(i_out[k] + base)
		class_pos[cls] = cp
		class_nrm[cls] = cn
		class_idx[cls] = ci


func _source_aabb(class_pos: Dictionary) -> AABB:
	var box := AABB()
	var first := true
	for cls: Variant in class_pos.keys():
		var pts: PackedVector3Array = class_pos[cls]
		for p: Vector3 in pts:
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	return box


func _init_materials() -> void:
	_materials.clear()
	var paint := _new_proxy_material("paint")
	paint.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic = 0.55
	paint.roughness = 0.24
	paint.metallic_specular = 0.5
	_materials["paint"] = paint
	var glass := _new_proxy_material("glass")
	glass.albedo_color = Color(0.03, 0.04, 0.05, 1.0)
	glass.metallic = 0.85
	glass.roughness = 0.06
	_materials["glass"] = glass
	var chrome := _new_proxy_material("chrome")
	chrome.albedo_color = Color(0.82, 0.83, 0.85, 1.0)
	chrome.metallic = 1.0
	chrome.roughness = 0.1
	_materials["chrome"] = chrome
	var metal := _new_proxy_material("metal")
	metal.albedo_color = Color(0.5, 0.52, 0.55, 1.0)
	metal.metallic = 0.85
	metal.roughness = 0.32
	_materials["metal"] = metal
	var dark := _new_proxy_material("dark")
	dark.albedo_color = Color(0.022, 0.022, 0.025, 1.0)
	dark.roughness = 0.55
	_materials["dark"] = dark
	var rubber := _new_proxy_material("rubber")
	rubber.albedo_color = Color(0.012, 0.012, 0.012, 1.0)
	rubber.roughness = 0.9
	_materials["rubber"] = rubber
	var light := _new_proxy_material("light")
	light.albedo_color = Color(0.9, 0.88, 0.82, 1.0)
	light.roughness = 0.15
	light.emission_enabled = true
	light.emission = Color(1.0, 0.9, 0.72, 1.0)
	light.emission_energy_multiplier = 0.35
	_materials["light"] = light
	var tail := _new_proxy_material("tail")
	tail.albedo_color = Color(0.4, 0.02, 0.02, 1.0)
	tail.roughness = 0.2
	tail.emission_enabled = true
	tail.emission = Color(1.0, 0.05, 0.03, 1.0)
	tail.emission_energy_multiplier = 0.5
	_materials["tail"] = tail


func _new_proxy_material(cls: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = "proxy_" + cls
	# Every source material is two-sided; decimated shells stay visible from both sides.
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _register_accent(cls: String, colour: Color, source_roughness: float) -> String:
	if not _materials.has(cls):
		var m := _new_proxy_material(cls)
		m.albedo_color = Color(colour.r, colour.g, colour.b, 1.0)
		m.metallic = 0.2
		m.roughness = clampf(source_roughness, 0.0, 0.6)
		_materials[cls] = m
	return cls


const EXACT_CLASSES := {
	# lights
	"luzes": "light", "front_light": "light", "light": "light", "[color_l01]": "light",
	"m_lamp_glass": "light", "m_white_lens": "light",
	"rear_lamp": "tail", "rear_reflector": "tail", "rear_signal": "tail",
	"back light glass": "tail", "tail_light_red": "tail", "tail_light_red_1": "tail",
	"tail_light_red_2": "tail", "tail_light_red_3": "tail", "m_red_lens": "tail", "1012222": "tail",
	# rubber
	"tyre": "rubber", "tyre___tires": "rubber", "rubber___tires": "rubber", "rubber wheel": "rubber",
	"rubber_white": "rubber", "tyrerubber": "rubber", "tire.001": "rubber", "topo2 tire-rubber #1": "rubber",
	"15 - default": "rubber", "m_tyre_rubber": "rubber", "m_black_rubber": "rubber",
	# chrome
	"chrome": "chrome", "chrome.002": "chrome", "chrome2": "chrome", "chrome23": "chrome", "chrome24": "chrome",
	"chrome fara": "chrome", "mirror": "chrome", "102": "chrome", "steel polished #5": "chrome",
	"m_polished_chrome": "chrome", "glassm": "chrome",
	# metal
	"aluminium_1": "metal", "aluminum_2": "metal", "aluminium": "metal", "brushed aluminum 2": "metal",
	"brushedsteel": "metal", "brushedalloy": "metal", "metal rough": "metal", "[metal rough]": "metal",
	"iron rough #2": "metal", "magnesium rough #1": "metal", "steel rough scratched #1": "metal", "22": "metal",
	"disk": "metal", "disc.002": "metal", "metal_rough.001": "metal", "rim paint": "metal", "rims.001": "metal",
	"metall mat": "metal", "1012": "metal", "10122": "metal", "material #2125648124": "metal",
	"m_silver_paint": "metal", "m_aluminium_trim": "metal", "m_white_lettering": "metal", "m_white_print": "metal",
	"plastic_white": "metal", "[color_001]": "metal", "[color_b05]": "metal", "[color g05]7": "metal",
	# glass
	"glass_window": "glass", "glass_lamp": "glass", "glass_projector": "glass", "glass_lens": "glass",
	"glass ridges white #2": "glass", "glass basic white #1": "glass", "glass ridges orange #1": "glass",
	"glass basic black #1": "glass", "headlight glass": "glass", "glass": "glass", "glass dark": "glass",
	"car windshield glass": "glass", "car windshield glass.001": "glass", "car windshield glass.003": "glass",
	"[translucent_glass_gray]1": "glass", "fara glass": "glass", "fara glass2": "glass", "m_clear_glass": "glass",
	# dark odds and ends
	"carpet": "dark", "seatleather": "dark", "bancos": "dark", "soporte": "dark", "costura": "dark",
	"hard rough plastic white #1": "dark", "hard textured plastic black #2": "dark", "matte: ffffffff1": "dark",
	"frontcolor": "dark", "internal": "dark", "signe": "dark", "m_black_metal": "dark", "m_bulkhead": "dark",
	"m_grey_plastic": "dark", "m_seat_cloth": "dark", "velvet dark": "dark", "weave generator.001": "dark",
	"carbon fiber procedural": "dark", "null.001": "dark", "coloured_materia": "dark", "fara mirror": "dark",
	"12 - default2": "dark", "02 - default44": "dark", "material.008": "dark", "material.012": "dark",
	"[color_002]": "dark", "[color_003]": "dark",
}


func _luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


func _is_red(c: Color) -> bool:
	return c.r > 0.25 and c.r > c.g * 1.6 and c.r > c.b * 1.6


func _classify_surface(car: Dictionary, mat_name: String, mat: StandardMaterial3D) -> String:
	var paint_names: Array = car["paint"]
	if paint_names.has(mat_name):
		return "paint"
	if mat == null or mat_name == "":
		return "dark"
	var albedo := mat.albedo_color
	var rough := mat.roughness
	var metallic := mat.metallic
	var nm := mat_name.to_lower()

	# Secondary "Main Color *" surfaces (black roofs / pillars next to the paint material).
	if nm.begins_with("main color"):
		return "dark"
	# Porsche rim material slot called "1 car paint.*" is dark grey metal, not body paint.
	if nm.begins_with("1 car paint"):
		return "dark"
	# Cobra: cream wheel / trim material, not body paint.
	if nm == "paint metallic dark jasmine #1":
		return _register_accent("accent_cream", albedo, rough)
	if nm == "real wood #1":
		return _register_accent("accent_wood", Color(0.36, 0.2, 0.09, 1.0), 0.45)
	# Z28: red livery and matte-white trim stay accents; only CarPaint is paint.
	if nm == "paint gloss red #3":
		return _register_accent("accent_red", albedo, rough)
	if nm == "paint matte white #1":
		return _register_accent("accent_white", albedo, rough)
	# Accent colour classes, grouped by hue bucket and built from the source albedo.
	if nm == "glass_orange" or nm == "m_amber_lens":
		return _register_accent("accent_amber", albedo, rough)
	if nm == "m_orange_print":
		return _register_accent("accent_orange", albedo, rough)
	if nm == "gold pastic ":
		return _register_accent("accent_gold", albedo, rough)
	if nm == "[color_f08]3":
		return _register_accent("accent_yellow", albedo, rough)
	if nm == "[color_a01]" or nm == "logo_red" or nm == "plastic_red" or nm == "caliper" \
			or nm == "botao 2" or nm == "plastico brilhante" or nm == "material #576468912" \
			or nm == "leather":
		return _register_accent("accent_red", albedo, rough)
	if nm == "botao 1" or nm == "emblema lateral" or nm == "numberblue":
		return _register_accent("accent_blue", albedo, rough)
	if nm == "botao" or nm == "numbergreen":
		return _register_accent("accent_green", albedo, rough)
	if nm == "numberwhite":
		return _register_accent("accent_white", albedo, rough)
	if nm == "logo":
		if metallic >= 0.5 and albedo.r > albedo.b * 1.4:
			return _register_accent("accent_gold", albedo, rough)
		return "dark"
	if nm == "101":
		return "tail" if _is_red(albedo) else "dark"

	# Emissive materials that are not in the exact tables (Porsche DRL set).
	if mat.emission_enabled:
		return "tail" if _is_red(mat.emission) else "light"
	if EXACT_CLASSES.has(nm):
		return String(EXACT_CLASSES[nm])

	# Generic name families.
	if nm.contains("glass") or nm.contains("windshield"):
		return "glass"
	if nm.contains("tire") or nm.contains("tyre") or nm.contains("rubber"):
		return "rubber"
	if nm.contains("chrome"):
		return "chrome"
	if nm == "metal":
		return "chrome" if rough <= 0.1 and metallic >= 0.9 else "metal"
	if nm == "material" or nm == "material.001" or nm == "material.002" or nm == "material.011":
		return "metal"
	if nm.begins_with("material #"):
		return "dark"
	if nm.begins_with("black") or nm.begins_with("interior") or nm.begins_with("gauge_") \
			or nm.begins_with("numberdark") or nm.begins_with("leather") or nm.begins_with("plastic") \
			or nm.contains("pastic") or nm.contains("fabric") or nm.contains("carpet") \
			or nm.contains("trim") or nm.contains("carbon") or nm.contains("karbon") \
			or nm.contains("grille"):
		return "dark"
	if EXACT_CLASSES.has(nm):
		return String(EXACT_CLASSES[nm])

	# Fallback by material properties (covers any material added to an asset later).
	if mat.albedo_texture != null:
		return "dark"
	if albedo.a < 0.98:
		return "glass"
	var lum := _luminance(albedo)
	if metallic >= 0.85:
		if rough <= 0.16:
			return "chrome"
		return "metal" if lum >= 0.3 else "dark"
	var hi := maxf(albedo.r, maxf(albedo.g, albedo.b))
	var lo := minf(albedo.r, minf(albedo.g, albedo.b))
	if hi - lo >= 0.25 and hi >= 0.3 and (hi - lo) / hi >= 0.45:
		return _auto_accent(albedo, rough)
	if lum >= 0.55:
		return "metal"
	return "dark"


func _auto_accent(colour: Color, source_roughness: float) -> String:
	var h := colour.h
	if h < 0.045 or h >= 0.94:
		return _register_accent("accent_red", colour, source_roughness)
	if h < 0.11:
		return _register_accent("accent_orange", colour, source_roughness)
	if h < 0.19:
		return _register_accent("accent_yellow", colour, source_roughness)
	if h < 0.45:
		return _register_accent("accent_green", colour, source_roughness)
	if h < 0.72:
		return _register_accent("accent_blue", colour, source_roughness)
	return _register_accent("accent_purple", colour, source_roughness)


func _build_mesh(key: String, suffix: String, classes: Array[String], class_pos: Dictionary, class_nrm: Dictionary, class_idx: Dictionary, cell: float) -> Dictionary:
	var mesh := ArrayMesh.new()
	mesh.resource_name = key + "_" + suffix
	var used: Array[String] = []
	var tris_total := 0
	for cls: String in classes:
		var p: PackedVector3Array = class_pos[cls]
		var n: PackedVector3Array = class_nrm[cls]
		var ix: PackedInt32Array = class_idx[cls]
		var res := _decimate(p, n, ix, cell)
		var rp: PackedVector3Array = res["pos"]
		if rp.is_empty():
			continue
		var rn: PackedVector3Array = res["nrm"]
		var ri: PackedInt32Array = res["idx"]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = rp
		arrays[Mesh.ARRAY_NORMAL] = rn
		arrays[Mesh.ARRAY_INDEX] = ri
		var surf := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_name(surf, cls)
		var material: Material = _materials[cls]
		mesh.surface_set_material(surf, material)
		used.append(cls)
		tris_total += int(res["tris"])
	return {"mesh": mesh, "classes": used, "tris": tris_total}


## Vertex-cluster decimation for one material class. Vertices are binned on a world-space grid of
## `cell` metres; each cluster's representative is the mean of its original vertices and its normal
## the normalised mean of their source normals. Triangles that collapse onto fewer than three
## distinct clusters are dropped. Winding is copied unchanged from the source (Godot: clockwise).
func _decimate(src_pos: PackedVector3Array, src_nrm: PackedVector3Array, src_idx: PackedInt32Array, cell: float) -> Dictionary:
	if src_pos.is_empty() or src_idx.size() < 3:
		return {"pos": PackedVector3Array(), "nrm": PackedVector3Array(), "idx": PackedInt32Array(), "tris": 0}
	var inv := 1.0 / cell
	var cell_map: Dictionary = {}
	var c_sum_p := PackedVector3Array()
	var c_sum_n := PackedVector3Array()
	var c_count := PackedInt32Array()
	var vert_cluster := PackedInt32Array()
	vert_cluster.resize(src_pos.size())
	var has_n := src_nrm.size() == src_pos.size()
	for vi: int in src_pos.size():
		var p: Vector3 = src_pos[vi]
		var ix := clampi(int(floor(p.x * inv)) + 32768, 0, 65535)
		var iy := clampi(int(floor(p.y * inv)) + 32768, 0, 65535)
		var iz := clampi(int(floor(p.z * inv)) + 32768, 0, 65535)
		var key: int = ix | (iy << 16) | (iz << 32)
		var ci: int = int(cell_map.get(key, -1))
		var src_normal: Vector3 = src_nrm[vi] if has_n else Vector3.ZERO
		if ci < 0:
			ci = c_sum_p.size()
			cell_map[key] = ci
			c_sum_p.append(p)
			c_sum_n.append(src_normal)
			c_count.append(1)
		else:
			c_sum_p[ci] = c_sum_p[ci] + p
			c_sum_n[ci] = c_sum_n[ci] + src_normal
			c_count[ci] = c_count[ci] + 1
		vert_cluster[vi] = ci
	var cluster_total := c_sum_p.size()
	var rep_pos := PackedVector3Array()
	rep_pos.resize(cluster_total)
	var rep_nrm := PackedVector3Array()
	rep_nrm.resize(cluster_total)
	for ci: int in cluster_total:
		var cnt := float(c_count[ci])
		rep_pos[ci] = c_sum_p[ci] / cnt
		var sn := c_sum_n[ci]
		rep_nrm[ci] = sn.normalized() if sn.length_squared() > 1e-20 else Vector3.ZERO

	var used := PackedByteArray()
	used.resize(cluster_total)
	var tri_clusters := PackedInt32Array()
	for t: int in range(0, src_idx.size() - 2, 3):
		var a: int = vert_cluster[src_idx[t]]
		var b: int = vert_cluster[src_idx[t + 1]]
		var c: int = vert_cluster[src_idx[t + 2]]
		if a == b or b == c or a == c:
			continue
		tri_clusters.append(a)
		tri_clusters.append(b)
		tri_clusters.append(c)
		used[a] = 1
		used[b] = 1
		used[c] = 1

	var out_pos := PackedVector3Array()
	var out_nrm := PackedVector3Array()
	var out_idx := PackedInt32Array()
	var any_geo_fallback := false
	if not tri_clusters.is_empty():
		var remap := PackedInt32Array()
		remap.resize(cluster_total)
		remap.fill(-1)
		for ci: int in cluster_total:
			if used[ci] == 0:
				continue
			remap[ci] = out_pos.size()
			out_pos.append(rep_pos[ci])
			if rep_nrm[ci].length_squared() > 1e-20:
				out_nrm.append(rep_nrm[ci])
			else:
				any_geo_fallback = true
				out_nrm.append(Vector3.ZERO)
		out_idx.resize(tri_clusters.size())
		for i: int in tri_clusters.size():
			out_idx[i] = remap[tri_clusters[i]]
	if any_geo_fallback and not out_idx.is_empty():
		var geo := PackedVector3Array()
		geo.resize(out_pos.size())
		for t: int in range(0, out_idx.size(), 3):
			var ia: int = out_idx[t]
			var ib: int = out_idx[t + 1]
			var ic: int = out_idx[t + 2]
			# Godot front faces are clockwise: outward normal is (c - a) x (b - a).
			var gn: Vector3 = (out_pos[ic] - out_pos[ia]).cross(out_pos[ib] - out_pos[ia])
			geo[ia] = geo[ia] + gn
			geo[ib] = geo[ib] + gn
			geo[ic] = geo[ic] + gn
		for oi: int in out_pos.size():
			if out_nrm[oi].length_squared() > 1e-20:
				continue
			var g := geo[oi]
			out_nrm[oi] = g.normalized() if g.length_squared() > 1e-20 else Vector3.UP
	var tris := int(float(out_idx.size()) / 3.0)
	return {"pos": out_pos, "nrm": out_nrm, "idx": out_idx, "tris": tris}
