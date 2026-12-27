@tool
class_name SFSteam
extends Node3D
## Steam vents in downtown streets, as San Francisco's district steam system leaves them.

const VENTS := [[37.79352, -122.40622], [37.78926, -122.40142], [37.78530, -122.40780], [37.78385, -122.41370],
		[37.79080, -122.40570], [37.79440, -122.39980], [37.78720, -122.39990]]
const PUFFS := 24


func setup(data: CityData) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/steam.gdshader")
	material.render_priority = 2
	quad.material = material
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = quad
	multi.instance_count = PUFFS
	for i in PUFFS:
		multi.set_instance_transform(i, Transform3D.IDENTITY)
	for vent in VENTS:
		var at := data.latlon_to_world(vent[0], vent[1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 220.0
		node.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(12, 8, 12))
		node.position = Vector3(at.x, data.ground_height(at.x, at.y), at.y)
		add_child(node)
