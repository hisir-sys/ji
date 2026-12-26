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
