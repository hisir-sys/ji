@tool
class_name SFSky
extends Node3D
## Day, sunset and night. By day the sky is computed (scattering air and drifting clouds) and lights the city.

const MODES := ["day", "sunset", "night"]

var mode := "day"
var environment := Environment.new()
var sun := DirectionalLight3D.new()

var _suns: Dictionary
var _post := SFPostFx.new()
var _sky_material: ShaderMaterial
var _clock := 0.0
var _blur := true


func _ready() -> void:
	_suns = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sky/sun.json"))
	var world := WorldEnvironment.new()
	world.environment = environment
	var compositor := Compositor.new()
	compositor.compositor_effects = [_post]
	world.compositor = compositor
	add_child(world)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 420.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.2
	add_child(sun)

	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 6.0
	environment.ssao_enabled = true
	environment.ssao_radius = 2.0
	environment.ssao_intensity = 2.8
	environment.ssao_power = 1.6
	environment.glow_enabled = true
	environment.glow_intensity = 0.8
	environment.glow_bloom = 0.085
	environment.glow_hdr_threshold = 1.05
	environment.set_glow_level(1, 0.6)
	environment.set_glow_level(2, 0.9)
	environment.set_glow_level(3, 0.8)
	environment.set_glow_level(5, 0.5)
	environment.ssr_max_steps = 48
	environment.ssr_fade_in = 0.2
	environment.fog_enabled = true
	environment.fog_aerial_perspective = 0.55
	environment.fog_sky_affect = 0.0
	environment.fog_sun_scatter = 0.18
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 0.88
	environment.adjustment_contrast = 1.05
	# thin mist that catches sun and lamp light (high quality only)
	environment.volumetric_fog_density = 0.0045
	environment.volumetric_fog_albedo = Color(0.95, 0.9, 0.84)
	environment.volumetric_fog_anisotropy = 0.65
	environment.volumetric_fog_length = 180.0
	environment.volumetric_fog_ambient_inject = 0.2
	environment.volumetric_fog_sky_affect = 0.0
	set_mode("day")


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, 3600.0)
	_post.clock = _clock
	_post.motion_blur = 0.12 if _blur and not Engine.is_editor_hint() else 0.0
	if _sky_material and mode != "night":
		_sky_material.set_shader_parameter("clock", _clock)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_O:
		_blur = not _blur


## A colour look-up table: warm highlights, cool shadows and a soft film curve.
static func _grade(warmth: float, lift: float) -> ImageTexture3D:
	const SIZE := 17
	var slices: Array[Image] = []
	for b in SIZE:
		var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
		for g in SIZE:
			for r in SIZE:
				var c := Vector3(r, g, b) / float(SIZE - 1)
				var luma := c.dot(Vector3(0.2126, 0.7152, 0.0722))
				c = Vector3(luma, luma, luma).lerp(c, 0.94 + 0.12 * (1.0 - absf(luma * 2.0 - 1.0)))
				var curve := c * c * (Vector3(3, 3, 3) - 2.0 * c)
				c = c.lerp(curve, 0.28)
				var shadow := pow(1.0 - luma, 2.0)
				c += Vector3(-0.018, 0.008, 0.03) * shadow * warmth
				c *= Vector3.ONE.lerp(Vector3(1.05, 1.005, 0.92), smoothstep(0.35, 0.95, luma) * warmth)
				c = c * (1.0 - lift) + Vector3(lift, lift, lift * 1.15)
				image.set_pixel(r, g, Color(clampf(c.x, 0.0, 1.0), clampf(c.y, 0.0, 1.0), clampf(c.z, 0.0, 1.0)))
		slices.append(image)
	var texture := ImageTexture3D.new()
	texture.create(Image.FORMAT_RGB8, SIZE, SIZE, SIZE, false, slices)
	return texture


func set_high_effects(on: bool) -> void:
	environment.ssil_enabled = on
	environment.ssr_enabled = on
	environment.volumetric_fog_enabled = on
	sun.directional_shadow_max_distance = 600.0 if on else 380.0


func set_mode(value: String) -> void:
	mode = value
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	var direction: Vector3
	if mode == "night":
		var night := ProceduralSkyMaterial.new()
		night.sky_top_color = Color(0.006, 0.01, 0.028)
		night.sky_horizon_color = Color(0.055, 0.05, 0.07)
		night.ground_horizon_color = Color(0.04, 0.035, 0.045)
		night.ground_bottom_color = Color(0.008, 0.008, 0.012)
		night.sun_angle_max = 0.0
		sky.sky_material = night
		direction = Vector3(0.35, 0.6, -0.45).normalized()
		sun.light_color = Color(0.55, 0.65, 0.95)
		sun.light_energy = 0.3
		environment.ambient_light_energy = 1.0
		environment.tonemap_exposure = 1.25
		environment.fog_light_color = Color(0.07, 0.065, 0.085)
		environment.fog_density = 0.00012
		environment.adjustment_color_correction = _grade(0.5, 0.0)
	else:
		_sky_material = ShaderMaterial.new()
		_sky_material.shader = load("res://shaders/sky.gdshader")
		_sky_material.set_shader_parameter("clock", _clock)
		_sky_material.set_shader_parameter("cover", _post.cloud_cover)
		_sky_material.set_shader_parameter("brightness", 1.0 if mode == "day" else 0.85)
		_sky_material.set_shader_parameter("fill", 2.0 if mode == "day" else 2.4)
		sky.sky_material = _sky_material
		# the sky changes all the time, so its light and reflections are refreshed all the time
		sky.process_mode = Sky.PROCESS_MODE_REALTIME
		var info: Dictionary = _suns[mode]
		direction = Vector3(info.dir[0], info.dir[1], info.dir[2]).normalized()
		if mode == "day":
			# mid afternoon: the sun sits lower than in the photograph, for long shadows
			var flat := Vector2(direction.x, direction.z).normalized()
			var high := deg_to_rad(27.0)
			direction = Vector3(flat.x * cos(high), sin(high), flat.y * cos(high))
			sun.light_color = Color(1.0, 0.82, 0.6)
			sun.light_energy = 2.5
			sun.light_angular_distance = 0.5
			environment.ambient_light_energy = 1.15
			environment.tonemap_exposure = 0.88
			environment.fog_light_color = Color(0.82, 0.73, 0.64)
			environment.fog_density = 0.00032
			environment.adjustment_color_correction = _grade(1.0, 0.012)
		else:
			direction.y = maxf(direction.y, 0.13)
			direction = direction.normalized()
			sun.light_color = Color(1.0, 0.55, 0.28)
			sun.light_energy = 2.0
			environment.ambient_light_energy = 1.4
			environment.tonemap_exposure = 0.85
			environment.fog_light_color = Color(0.88, 0.58, 0.45)
			environment.fog_density = 0.00016
			environment.adjustment_color_correction = _grade(1.25, 0.015)
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	# at night the dark sky gives almost no fill, so use the glow of the city instead
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if mode == "night" else Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = Color(0.22, 0.24, 0.36)
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	sun.look_at_from_position(Vector3.ZERO, -direction, Vector3.UP)
	_post.sun_direction = direction
	_post.sun_colour = sun.light_color
	_post.shafts = {"day": 0.55, "sunset": 1.1, "night": 0.0}[mode]
	_post.haze = 1.0 if mode == "day" else 0.0
	_post.cloud_shadow = {"day": 0.65, "sunset": 0.45, "night": 0.0}[mode]
