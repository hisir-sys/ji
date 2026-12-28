class_name SFHuman
extends Node3D
## A photo-textured person with motion-captured idle, walk and run (Microsoft Rocketbox, MIT).
## Look 0 is the player; 1 to 5 are men and 6 to 9 are women.

const COUNT := 10
const HEIGHT := 1.8

static var _speeds: Dictionary

var _player := AnimationPlayer.new()
var _sex := "m"
var _current := ""


func setup(look: int) -> void:
	var index := posmod(look, COUNT)
	_sex = "m" if index < 6 else "f"
	if _speeds.is_empty():
		_speeds = JSON.parse_string(FileAccess.get_file_as_string("res://assets/people/speeds.json"))
	var body: Node3D = load("res://assets/people/p%d.scn" % index).instantiate()
	add_child(body)
	body.add_child(_player)
	_player.add_animation_library("", load("res://assets/people/anim_%s.res" % _sex))
	_current = "idle"
	_player.play(_current)
	# nobody stands in step with anybody else
	_player.seek(randf() * _player.current_animation_length, true)


## Call every frame with the speed over the ground in metres per second.
func animate(_delta: float, speed: float) -> void:
	var want := "idle" if speed < 0.25 else ("walk" if speed < 2.6 else "run")
	if want != _current:
		_current = want
		_player.play(want, 0.22)
	_player.speed_scale = 1.0 if want == "idle" else clampf(speed / float(_speeds[_sex + want]), 0.7, 2.4)


## Poses this same person sitting: hips at `hip`, hands and feet on the given points (all in this node's parent space,
## facing +Z). `lean` tips the back forward, in radians.
func sit(hip: Vector3, lean: float, hand: Vector3, foot: Vector3, foot_right: Variant = null) -> void:
	_player.stop()
	var found := find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	var skel: Skeleton3D = found[0]
	skel.reset_bone_poses()
	# from this node's space into the skeleton's
	var chain := skel.transform
	var up := skel.get_parent()
	while up != self:
		chain = (up as Node3D).transform * chain
		up = up.get_parent()
	var into := chain.affine_inverse()
	var pelvis := chain * skel.get_bone_global_rest(skel.find_bone("Bip01 Pelvis")).origin
	position = hip - pelvis
	var dir := func(v: Vector3) -> Vector3: return (into.basis * v).normalized()
	# bend the back, then keep the head looking ahead
	for bone in ["Bip01 Spine", "Bip01 Spine1", "Bip01 Spine2"]:
		_turn(skel, bone, Quaternion(dir.call(Vector3.RIGHT), lean / 3.0))
	_turn(skel, "Bip01 Neck", Quaternion(dir.call(Vector3.RIGHT), -lean * 0.45))
	_turn(skel, "Bip01 Head", Quaternion(dir.call(Vector3.RIGHT), -lean * 0.35))
	for side in [["L", 1.0], ["R", -1.0]]:
		var x: float = side[1]
		var mirror := Vector3(x, 1, 1)
		var n: String = "Bip01 %s " % side[0]
		_reach(skel, n + "UpperArm", n + "Forearm", n + "Hand", into * (hand * mirror - position), dir.call(Vector3(x * 0.8, -1.0, -0.2)))
		_reach(skel, n + "Thigh", n + "Calf", n + "Foot", into * ((foot_right if x < 0.0 and foot_right != null else foot * mirror) + Vector3(0, 0.08, 0) - position), dir.call(Vector3(x * 0.15, 0.5, 1.0)))


static func _turn(skel: Skeleton3D, bone: String, by: Quaternion) -> void:
	var i := skel.find_bone(bone)
	var parent := skel.get_bone_global_pose(skel.get_bone_parent(i)).basis.get_rotation_quaternion()
	var now := skel.get_bone_global_pose(i).basis.get_rotation_quaternion()
	skel.set_bone_pose_rotation(i, (parent.inverse() * by * now).normalized())


## Two-bone reach: swings `a` and `b` so that `tip` lands on `target`, with the joint bent towards `pole`.
static func _reach(skel: Skeleton3D, a: String, b: String, tip: String, target: Vector3, pole: Vector3) -> void:
	var ia := skel.find_bone(a)
	var ib := skel.find_bone(b)
	var it := skel.find_bone(tip)
	var root_ := skel.get_bone_global_pose(ia).origin
	var l1 := root_.distance_to(skel.get_bone_global_pose(ib).origin)
	var l2 := skel.get_bone_global_pose(ib).origin.distance_to(skel.get_bone_global_pose(it).origin)
	var to := target - root_
	var d := clampf(to.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var along := to.normalized()
	var side := (pole - along * pole.dot(along)).normalized()
	var cos_a := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var joint := root_ + (along * cos_a + side * sqrt(1.0 - cos_a * cos_a)) * l1
	var from := (skel.get_bone_global_pose(ib).origin - root_).normalized()
	_turn(skel, a, Quaternion(from, (joint - root_).normalized()))
	from = (skel.get_bone_global_pose(it).origin - skel.get_bone_global_pose(ib).origin).normalized()
	_turn(skel, b, Quaternion(from, (root_ + along * d - skel.get_bone_global_pose(ib).origin).normalized()))
