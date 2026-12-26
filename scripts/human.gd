@tool
class_name SFHuman
extends Node3D
## A rigged adult (MakeHuman base body, CC0) with procedural idle, walk and run. Faces +Z.

const SKINS := [Color(0.78, 0.56, 0.43), Color(0.6, 0.4, 0.28), Color(0.4, 0.25, 0.17), Color(0.85, 0.65, 0.52), Color(0.52, 0.33, 0.22)]
const TOPS := [Color(0.10, 0.15, 0.24), Color(0.42, 0.06, 0.05), Color(0.62, 0.62, 0.6), Color(0.05, 0.05, 0.055),
		Color(0.16, 0.24, 0.16), Color(0.55, 0.42, 0.22), Color(0.2, 0.34, 0.5), Color(0.75, 0.74, 0.7)]
const LEGS := [Color(0.08, 0.12, 0.22), Color(0.04, 0.04, 0.05), Color(0.24, 0.21, 0.16), Color(0.16, 0.2, 0.3)]
const SHOES := [Color(0.6, 0.6, 0.58), Color(0.035, 0.03, 0.028), Color(0.18, 0.1, 0.05)]
const HAIRS := [Color(0.03, 0.02, 0.015), Color(0.1, 0.055, 0.025), Color(0.3, 0.2, 0.09), Color(0.02, 0.018, 0.018)]

static var _data := {}
static var _meshes := {}

var skeleton := Skeleton3D.new()
var _bone := {}
var _phase := 0.0
var _blend := 0.0


## Builds the body in the colours picked by `look` (any number; the same number gives the same person).
func setup(look: int) -> void:
	_load()
	for b in _data.bones:
		var i := skeleton.add_bone(b.name)
		_bone[b.name] = i
	var skin := Skin.new()
	for i in _data.bones.size():
		var b: Dictionary = _data.bones[i]
		var at := Vector3(b.at[0], b.at[1], b.at[2])
		var parent := int(b.parent)
		var local := at
		if parent >= 0:
			var p: Array = _data.bones[parent].at
			local -= Vector3(p[0], p[1], p[2])
			skeleton.set_bone_parent(i, parent)
		skeleton.set_bone_rest(i, Transform3D(Basis(), local))
		skeleton.set_bone_pose_position(i, local)
		skin.add_bind(i, Transform3D(Basis(), -at))
	add_child(skeleton)
	var body := MeshInstance3D.new()
	body.mesh = _mesh(look)
	body.skin = skin
	body.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.2, 2))
	skeleton.add_child(body)
	body.skeleton = NodePath("..")
	scale = Vector3.ONE * (0.95 + 0.09 * fposmod(look * 0.381, 1.0))


static func _load() -> void:
	if not _data.is_empty():
		return
	var bytes := FileAccess.get_file_as_bytes("res://assets/human/person.bin")
	var nv := bytes.decode_u32(0)
	var nt := bytes.decode_u32(4)
	var at := 8
	var f := bytes.slice(at, at + nv * 12).to_float32_array()
	at += nv * 12
	var g := bytes.slice(at, at + nv * 12).to_float32_array()
	at += nv * 12
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	v.resize(nv)
	n.resize(nv)
	for i in nv:
		v[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
		n[i] = Vector3(g[i * 3], g[i * 3 + 1], g[i * 3 + 2])
	_data.verts = v
	_data.normals = n
	_data.bone_index = bytes.slice(at, at + nv * 16).to_int32_array()
	at += nv * 16
	_data.weights = bytes.slice(at, at + nv * 16).to_float32_array()
	at += nv * 16
	_data.region = bytes.slice(at, at + nv)
	at += nv
	_data.index = bytes.slice(at, at + nt * 12).to_int32_array()
	_data.bones = JSON.parse_string(FileAccess.get_file_as_string("res://assets/human/bones.json"))


static func _mesh(look: int) -> ArrayMesh:
	var key := look % 24
	if _meshes.has(key):
		return _meshes[key]
	# person 0 is the player: navy jacket, dark jeans, pale trainers
	var h := hash(key * 7919)
	var skin: Color = SKINS[1] if key == 0 else SKINS[h % SKINS.size()]
	var palette := [skin,
			TOPS[0] if key == 0 else TOPS[(h >> 3) % TOPS.size()],
			LEGS[0] if key == 0 else LEGS[(h >> 7) % LEGS.size()],
			SHOES[0] if key == 0 else SHOES[(h >> 11) % SHOES.size()],
			HAIRS[0] if key == 0 else HAIRS[(h >> 13) % HAIRS.size()],
			Color(0.72, 0.7, 0.68), Color(0.06, 0.04, 0.03), Color(0.05, 0.03, 0.02)]
	var colours := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = key + 5
	var region: PackedByteArray = _data.region
	colours.resize(region.size())
	for i in region.size():
		var c: Color = palette[region[i]]
		var grain := rng.randf_range(0.93, 1.07) if region[i] != 0 and region[i] != 5 else 1.0
		colours[i] = Color(c.r * grain, c.g * grain, c.b * grain)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _data.verts
	arrays[Mesh.ARRAY_NORMAL] = _data.normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_BONES] = _data.bone_index
	arrays[Mesh.ARRAY_WEIGHTS] = _data.weights
	arrays[Mesh.ARRAY_INDEX] = _data.index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.78
	m.rim_enabled = true
	m.rim = 0.12
	mesh.surface_set_material(0, m)
	_meshes[key] = mesh
	return mesh


func _turn(bone: String, x: float, z := 0.0, y := 0.0) -> void:
	skeleton.set_bone_pose_rotation(_bone[bone], Quaternion.from_euler(Vector3(x, y, z)))


## Call every frame with the ground speed in metres per second (0 when standing or in the air).
func animate(delta: float, speed: float) -> void:
	var running := clampf((speed - 4.6) / 5.0, 0.0, 1.0)
	var moving := clampf(speed / 1.2, 0.0, 1.0)
	_blend = lerpf(_blend, moving, 1.0 - exp(-10.0 * delta))
	var stride := lerpf(1.45, 2.7, running)          # metres covered by one full cycle
	_phase = wrapf(_phase + delta * (speed / stride) * TAU, 0.0, TAU)
	var t := Time.get_ticks_msec() * 0.001
	var breathe := sin(t * 1.7) * 0.012 * (1.0 - _blend)
	# a negative turn about X swings a hanging limb forwards (+Z)
	for side in [["l", 0.0, 1.0], ["r", PI, -1.0]]:
		var s: String = side[0]
		var p: float = _phase + side[1]
		var swing := sin(p) * lerpf(0.42, 0.8, running) * _blend
		var bend := maxf(0.0, cos(p)) * lerpf(1.05, 1.9, running) * _blend + 0.04
		_turn("thigh_" + s, -swing - running * 0.12)
		_turn("calf_" + s, bend)
		_turn("foot_" + s, -bend * 0.3 + swing * 0.25)
		var arm := -sin(p) * lerpf(0.3, 0.85, running) * _blend
		_turn("upperarm_" + s, -arm + breathe, side[2] * (0.02 + running * 0.08))
		_turn("lowerarm_" + s, -0.14 - running * 1.35 * _blend - maxf(0.0, -arm) * 0.5)
	_turn("spine_01", 0.02 + running * 0.14 + breathe, 0.0, sin(_phase) * 0.05 * _blend)
	_turn("spine_03", breathe, 0.0, -sin(_phase) * 0.1 * _blend)
	_turn("head", -running * 0.09, 0.0, sin(t * 0.37) * 0.12 * (1.0 - _blend))
	var bob := (absf(cos(_phase)) - 0.6) * lerpf(0.035, 0.09, running) * _blend
	skeleton.position.y = bob
