@tool
class_name SFSky
extends Node3D
## Day, sunset and night. By day the sky is computed (scattering air and drifting clouds) and lights the city.

const MODES := ["day", "sunset", "night"]
const QUALITY_LEVELS := ["low", "medium", "high", "ultra"]

var mode := "day"
## Visual quality tier; drives screen-space effects, SDFGI, tonemapping, shadow cascades and sky lighting.
var quality := "high"
## SDFGI needs a strong GPU; the main script clears this on weak adapters so forcing ultra stays stable.
var sdfgi_allowed := true
var environment := Environment.new()
var sun := DirectionalLight3D.new()

var _suns: Dictionary
var _post := SFPostFx.new()
var _sky_material: ShaderMaterial
var _clock := 0.0
var _blur := true
var _wet := false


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
	# controlled HDR bloom: only genuinely bright things (lamps, sunlit chrome, the sun) glow, so
	# facing the sun or a row of lanterns stays crisp instead of washing the frame out
	environment.glow_enabled = true
	environment.glow_intensity = 0.6
	environment.glow_bloom = 0.02
	environment.glow_hdr_threshold = 1.75
	environment.glow_hdr_scale = 2.0
	environment.glow_hdr_luminance_cap = 5.0
	environment.glow_strength = 0.95
	var glow_levels: Array[float] = [0.35, 0.7, 0.6, 0.3, 0.1, 0.0, 0.0]
	for i in glow_levels.size():
		environment.set_glow_level(i, glow_levels[i])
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
	set_quality(quality)


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, 3600.0)
	_post.clock = _clock
	_post.motion_blur = 0.12 if _blur and _post.enabled and not Engine.is_editor_hint() else 0.0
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


## Applies a quality tier to lighting, shadows, tonemapping and the sky.
## low: ACES, short 2-split shadows, no screen-space GI/reflections/fog, cheap incremental clouds.
## medium: ACES, 4-split daylight shadows, SSAO. high: AgX, SSIL, SSR, volumetric fog, 600 m shadows.
## ultra: adds SDFGI, 64-step SSR reflections, 800 m 4-split shadows, 8192 shadow atlas.
func set_quality(value: String) -> void:
	if not QUALITY_LEVELS.has(value):
		value = "high"
	quality = value
	var tier: int = QUALITY_LEVELS.find(value)
	var low: bool = tier == 0
	var rich: bool = tier >= 2
	# screen-space lighting and fog
	environment.ssil_enabled = rich
	environment.ssr_enabled = rich
	environment.ssr_max_steps = 64 if tier == 3 else (48 if rich else 24)
	environment.volumetric_fog_enabled = rich
	environment.volumetric_fog_length = 260.0 if tier == 3 else 180.0
	environment.ssao_enabled = not low
	# SDFGI: fully dynamic global illumination with sky light bounce on the ultra tier
	environment.sdfgi_enabled = tier == 3 and sdfgi_allowed
	if tier == 3:
		environment.sdfgi_cascades = 6
		environment.sdfgi_min_cell_size = 10.0
		environment.sdfgi_use_occlusion = true
		environment.sdfgi_read_sky_light = true
	# filmic tonemapping: AgX on the top tiers gives gentler highlight roll-off and richer sunsets
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX if rich else Environment.TONE_MAPPER_ACES
	environment.tonemap_white = 8.0 if rich else 6.0
	environment.adjustment_saturation = 0.92 if rich else 0.88
	environment.adjustment_contrast = 1.08 if rich else 1.05
	# sun shadows: short cascades for weak GPUs, long crisp ones for the top tiers
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if tier >= 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = [140.0, 420.0, 600.0, 800.0][tier]
	sun.directional_shadow_blend_splits = tier >= 1
	if not Engine.is_editor_hint():
		# global shadow settings are left alone in the editor viewport
		var filter: Array[int] = [RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
				RenderingServer.SHADOW_QUALITY_SOFT_HIGH, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA]
		RenderingServer.directional_soft_shadow_filter_set_quality(filter[tier])
		RenderingServer.positional_soft_shadow_filter_set_quality(filter[tier])
		RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][tier], true)
	# the full-screen compute pass (cloud shadows, light shafts, haze, motion blur, lens grade) is skipped on low
	_post.enabled = not low
	_post.needs_motion_vectors = not low
	if low:
		_post.motion_blur = 0.0
	_apply_post()
	set_mode(mode)


## Cinematic finishing in the compute pass: sharpening, split-tone, vignette and lens fringing on
## high/ultra, rain streaks on every tier that runs the pass. Low runs no pass at all (film shader only).
func _apply_post() -> void:
	var tier: int = maxi(QUALITY_LEVELS.find(quality), 0)
	_post.sharpening = [0.0, 0.0, 1.0, 1.0][tier]
	_post.split_tone = [0.0, 0.0, 0.55, 0.7][tier]
	_post.vignette = [0.0, 0.0, 0.14, 0.2][tier]
	_post.chroma = [0.0, 0.0, 0.45, 0.8][tier]
	_post.flare = [0.0, 0.0, 1.0, 1.3][tier]
	_post.rain = (1.0 if _wet else 0.0) * (0.0 if tier == 0 else (0.75 if tier == 1 else 1.0))


## Turns the rain-slicked look on or off: wetter, cooler air and streaks in the post pass.
## Re-runs set_mode so the dry air and grading come back cleanly when the rain stops.
func set_wet(on: bool) -> void:
	_wet = on
	set_mode(mode)


func _apply_weather() -> void:
	if not _wet:
		return
	environment.fog_density *= 1.8
	environment.fog_light_color = environment.fog_light_color.lerp(Color(0.55, 0.6, 0.66), 0.45)
	environment.adjustment_saturation *= 0.94


## Radiance size and refresh cadence of the sky, which drive ambient light and reflections.
## Realtime radiance (used on high and ultra) is capped at 256 by the engine, which is also the
## largest size used here; lower tiers use a smaller cube refreshed incrementally over several frames.
func _tune_sky(sky: Sky, tier: int) -> void:
	sky.radiance_size = [Sky.RADIANCE_SIZE_64, Sky.RADIANCE_SIZE_128,
			Sky.RADIANCE_SIZE_256, Sky.RADIANCE_SIZE_256][tier]
	if sky.sky_material is ShaderMaterial and mode != "night":
		(sky.sky_material as ShaderMaterial).set_shader_parameter("cloud_steps", [5, 8, 14, 14][tier])
	# the sky changes all the time: refresh it every frame on the top tiers, spread it over frames below
	if sky.sky_material is ShaderMaterial:
		sky.process_mode = Sky.PROCESS_MODE_REALTIME if tier >= 2 else Sky.PROCESS_MODE_INCREMENTAL


## Kept for scripts that used the old two-state switch.
func set_high_effects(on: bool) -> void:
	set_quality("high" if on else "medium")


func set_mode(value: String) -> void:
	mode = value
	var tier: int = maxi(QUALITY_LEVELS.find(quality), 0)
	var rich: bool = tier >= 2
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	var direction: Vector3
	environment.adjustment_saturation = 0.92 if rich else 0.88
	environment.adjustment_contrast = 1.08 if rich else 1.05
	if mode == "night":
		# moonlit sky: stars, a faint Milky Way and a moon on the same bearing as the cool fill light
		_sky_material = ShaderMaterial.new()
		_sky_material.shader = load("res://shaders/sky_night.gdshader")
		_sky_material.set_shader_parameter("fill", 2.0)
		direction = Vector3(0.35, 0.6, -0.45).normalized()
		_sky_material.set_shader_parameter("moon_dir", direction)
		sky.sky_material = _sky_material
		sun.light_color = Color(0.58, 0.68, 0.98)
		sun.light_energy = 0.32
		environment.ambient_light_energy = 1.0
		environment.tonemap_exposure = 1.25
		environment.fog_light_color = Color(0.07, 0.065, 0.085)
		environment.fog_density = 0.00012
		environment.adjustment_contrast = 1.08
		environment.adjustment_color_correction = _grade(0.5, 0.0)
		environment.glow_intensity = 0.62
		environment.glow_bloom = 0.014
		environment.glow_hdr_threshold = 1.45
		environment.glow_hdr_luminance_cap = 4.0
	else:
		_sky_material = ShaderMaterial.new()
		_sky_material.shader = load("res://shaders/sky.gdshader")
		_sky_material.set_shader_parameter("clock", _clock)
		_sky_material.set_shader_parameter("cover", _post.cloud_cover)
		_sky_material.set_shader_parameter("brightness", 1.0 if mode == "day" else 0.85)
		_sky_material.set_shader_parameter("fill", 2.0 if mode == "day" else 2.4)
		sky.sky_material = _sky_material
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
			environment.glow_intensity = 0.55
			environment.glow_bloom = 0.018
			environment.glow_hdr_threshold = 1.8
			environment.glow_hdr_luminance_cap = 5.0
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
			environment.glow_intensity = 0.65
			environment.glow_bloom = 0.026
			environment.glow_hdr_threshold = 1.55
			environment.glow_hdr_luminance_cap = 5.0
	_tune_sky(sky, tier)
	# SDFGI is for daylight bounce: under a near-black night sky it only washes out the dark, so the
	# city's own lamps and emissive windows do the work at night.
	environment.sdfgi_enabled = tier == 3 and sdfgi_allowed and mode != "night"
	if rich:
		# AgX compresses highlights harder, so open the exposure up a little to keep the same brightness
		environment.tonemap_exposure *= 1.12
	elif tier == 0:
		# without SSAO the low tier can look flat and milky: pull the fill and exposure down a touch
		environment.tonemap_exposure *= 0.9
		environment.ambient_light_energy *= 0.88
		environment.adjustment_contrast = 1.08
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
	_post.night = 1.0 if mode == "night" else 0.0
	_apply_weather()
	_apply_post()
