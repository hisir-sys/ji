class_name SFSkids
extends MultiMeshInstance3D
## Black tyre marks: a ring of short strips, the oldest reused first.

const COUNT := 900

var _next := 0
var _last: Array[Vector3] = []


func _init() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.01, 0.01, 0.01, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.9
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.2, 1.0)
	strip.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = strip
	mm.instance_count = COUNT
	mm.visible_instance_count = 0
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-20000, -100, -20000), Vector3(40000, 1000, 40000))


func mark(at: Vector3, velocity: Vector3) -> void:
	if velocity.length_squared() < 1.0:
		return
	for p in _last:
		if p.distance_squared_to(at) < 0.16:
			return
	_last.append(at)
	if _last.size() > 8:
		_last.pop_front()
	var basis_ := Basis.looking_at(velocity.normalized(), Vector3.UP) * Basis.from_scale(Vector3(1, 1, 0.6))
	multimesh.set_instance_transform(_next, Transform3D(basis_, at + Vector3(0, 0.09, 0)))
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next + 1)
	_next = (_next + 1) % COUNT
