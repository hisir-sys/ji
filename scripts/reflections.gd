class_name SFReflections
extends Node3D
## Real-time reflections: a probe that travels with you for paint and glass, and a mirrored camera that
## draws the planar reflection on the bay when water is in sight.

const WATER_LAYER := 2
## Vehicle bodies live on this render layer too, so the probe can leave the driven one out of its own picture.
const OWN_CAR_LAYER := 3

var city: SFCity
var sky: SFSky
var player: SFPlayer

var _probe := ReflectionProbe.new()
var _probe_at := Vector3.INF
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _mode := ""
var _check := 0.0
var _water_near := false
var _hidden: SFVehicle


func setup(city_: SFCity, sky_: SFSky, player_: SFPlayer) -> void:
	city = city_
	sky = sky_
	player = player_
	_probe.size = Vector3(80, 45, 80)
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_probe.max_distance = 260.0
	_probe.cull_mask = 0xfffff & ~(1 << (WATER_LAYER - 1))
	add_child(_probe)
	_view.use_hdr_2d = true
	_view.positional_shadow_atlas_size = 0
	_view.mesh_lod_threshold = 6.0
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_camera.cull_mask = 0xfffff & ~(1 << (WATER_LAYER - 1))
	_view.add_child(_camera)
	_camera.current = true
	city.materials.water.set_shader_parameter("reflection", _view.get_texture())


func _process(delta: float) -> void:
	if not city or not city.materials:
		return
	var wanted := city.quality != "low"
	_probe.visible = wanted
	# behind the wheel on the top tiers the probe rides with the car and redraws every frame: moving reflections
	var car: SFVehicle = player.vehicle
	var live := wanted and city.quality in ["high", "ultra"] and car != null and not car.bike
	_show_on_probe(car if live else null)
	_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS if live else ReflectionProbe.UPDATE_ONCE
	if live:
		_probe_at = car.global_position
		_probe.global_position = _probe_at + Vector3(0, 1.6, 0)
		_probe.max_distance = 120.0
	elif wanted and (player.global_position.distance_to(_probe_at) > 22.0 or sky.mode != _mode or _probe.max_distance < 200.0):
		_probe.max_distance = 260.0
		_probe_at = player.global_position
		_probe.global_position = _probe_at + Vector3(0, 7, 0)
	if sky.mode != _mode:
		_mode = sky.mode
		# the mirror renders plain light; the main camera does the film grading
		var env: Environment = sky.environment.duplicate()
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.0
		env.adjustment_enabled = false
		env.glow_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.ssr_enabled = false
		_camera.environment = env

	var camera := player.camera
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_water_near = _find_water(camera.global_position)
	var on := wanted and _water_near and camera.global_position.y > 0.1
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	city.materials.water.set_shader_parameter("reflection_on", 1.0 if on else 0.0)
	if not on:
		return
	# mirror resolution scales with the graphics tier: half on medium, three quarters on high, full on ultra
	var mirror := 0.5
	if city.quality == "high":
		mirror = 0.75
	elif city.quality == "ultra":
		mirror = 1.0
	var size := Vector2i(get_viewport().get_visible_rect().size * mirror)
	if _view.size != size:
		_view.size = size
	# the same camera seen from under the water; its picture comes out upside down
	var t := camera.global_transform
	var flip := Basis.from_scale(Vector3(1, -1, 1))
	_camera.global_transform = Transform3D(flip * t.basis * flip, flip * t.origin)
	_camera.fov = camera.fov
	_camera.h_offset = camera.h_offset
	_camera.v_offset = -camera.v_offset
	_camera.near = camera.near
	_camera.far = 3600.0 if city.quality == "ultra" else 2500.0


## Takes the driven car out of the probe's view (and puts the last one back).
func _show_on_probe(car: SFVehicle) -> void:
	if car == _hidden:
		return
	if is_instance_valid(_hidden):
		_set_layers(_hidden, 1)
	_hidden = car
	if car:
		_set_layers(car, 1 << (OWN_CAR_LAYER - 1))
		_probe.cull_mask = 0xfffff & ~(1 << (WATER_LAYER - 1)) & ~(1 << (OWN_CAR_LAYER - 1))


func _set_layers(node: Node, layers: int) -> void:
	for part: VisualInstance3D in node.find_children("*", "VisualInstance3D", true, false):
		part.layers = layers


func _find_water(at: Vector3) -> bool:
	if at.y > 400.0:
		return false
	for radius in [25.0, 90.0, 220.0, 480.0]:
		for i in 12:
			var a := TAU * i / 12.0
			if city.data.coarse_height(at.x + cos(a) * radius, at.z + sin(a) * radius) < -1.0:
				return true
	return false
