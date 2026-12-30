class_name SFCarProxies
extends RefCounted
## The decimated street-car proxies built from the real car .glb assets by tools/car_proxy_builder.gd.
## One near and one far ArrayMesh per entry of SFVehicleSpecs.STREET, listed in
## res://assets/cars/proxy/manifest.json. A proxy keeps the orientation, origin and size of the
## drivable SFVehicle of the same title: facing +Z, tyres on y = 0, axles centred on z = 0.

const MANIFEST := "res://assets/cars/proxy/manifest.json"
const FALLBACK_SIZE := Vector3(1.9, 1.45, 4.4)

static var _loaded := false
static var _near: Array = []          # model -> ArrayMesh (or null if the proxy is missing)
static var _far: Array = []
static var _centre: Array = []        # model -> Vector3 (AABB centre in car space)
static var _size: Array = []          # model -> Vector3 (AABB size)


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	for _i in SFVehicleSpecs.STREET.size():
		_near.append(null)
		_far.append(null)
		_centre.append(Vector3(0.0, FALLBACK_SIZE.y * 0.5, 0.0))
		_size.append(FALLBACK_SIZE)
	if not FileAccess.file_exists(MANIFEST):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var table: Dictionary = parsed
	for model in SFVehicleSpecs.STREET.size():
		var entry: Dictionary = SFVehicleSpecs.STREET[model]
		var title: String = entry.title
		if not table.has(title):
			continue
		var info: Dictionary = table[title]
		var near_mesh := _load_mesh(str(info.get("near", "")))
		var far_mesh := _load_mesh(str(info.get("far", "")))
		if near_mesh == null and far_mesh == null:
			continue
		_near[model] = near_mesh if near_mesh != null else far_mesh
		_far[model] = far_mesh if far_mesh != null else near_mesh
		var size := _vec3(info.get("aabb_size"), FALLBACK_SIZE)
		var centre := _vec3(info.get("aabb_center"), Vector3(0.0, size.y * 0.5, 0.0))
		_size[model] = size
		_centre[model] = centre


static func _load_mesh(path: String) -> ArrayMesh:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	return res as ArrayMesh


static func _vec3(value: Variant, fallback: Vector3) -> Vector3:
	if value is Array:
		var arr: Array = value
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


## Number of street-car models (the entries of SFVehicleSpecs.STREET).
static func count() -> int:
	return SFVehicleSpecs.STREET.size()


## True when the proxies of all street models loaded.
static func all_loaded() -> bool:
	_ensure()
	for mesh: Variant in _near:
		if mesh == null:
			return false
	return true


## Near-detail ArrayMesh for a street model, or null when its proxy is missing.
static func near_mesh(model: int) -> Mesh:
	_ensure()
	if model < 0 or model >= _near.size():
		return null
	return _near[model] as Mesh


## Far-detail ArrayMesh for a street model, or null when its proxy is missing.
static func far_mesh(model: int) -> Mesh:
	_ensure()
	if model < 0 or model >= _far.size():
		return null
	return _far[model] as Mesh


## Size of the model's bounding box in car space (x width, y height, z length).
static func aabb_size(model: int) -> Vector3:
	_ensure()
	if model < 0 or model >= _size.size():
		return FALLBACK_SIZE
	var size: Vector3 = _size[model]
	return size


## Centre of the model's bounding box in car space (origin at the ground under the axles).
static func aabb_centre(model: int) -> Vector3:
	_ensure()
	if model < 0 or model >= _centre.size():
		return Vector3(0.0, FALLBACK_SIZE.y * 0.5, 0.0)
	var centre: Vector3 = _centre[model]
	return centre


## Box size used for parked / traffic collisions: slightly inside the full bounding box.
static func collision_box(model: int) -> Vector3:
	var s := aabb_size(model)
	return Vector3(clampf(s.x * 0.86, 1.5, 2.6), clampf(s.y * 0.95, 1.05, 2.75), clampf(s.z * 0.96, 3.6, 6.0))


## Title of the LIST entry a street model stands for.
static func title(model: int) -> String:
	if model < 0 or model >= SFVehicleSpecs.STREET.size():
		return ""
	var entry: Dictionary = SFVehicleSpecs.STREET[model]
	return String(entry.title)


## Index in SFVehicleSpecs.LIST for a street model, or -1.
static func list_index(model: int) -> int:
	return SFVehicleSpecs.index_of(title(model))
