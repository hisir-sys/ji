extends Node3D
## Ties the city, sky, player and HUD together. Your game can replace this script.

const SynthAmbience := preload("res://scripts/audio_synth.gd")
const QUALITY_LEVELS := ["low", "medium", "high", "ultra"]
## Adapter names that almost always mean integrated or software rendering: these start on low graphics.
const WEAK_ADAPTER_HINTS := ["uhd", "hd graphics", "iris", "vega", "llvmpipe", "swiftshader", "software",
		"basic render", "mali", "adreno", "powervr", "geforce mx", "geforce gt ", "geforce 9", "radeon hd",
		"radeon(tm) graphics"]

@onready var city: SFCity = $City
@onready var sky: SFSky = $Sky
@onready var landmarks: SFLandmarks = $Landmarks
@onready var player: SFPlayer = $Player

var hud := SFHud.new()
var life := SFLife.new()
var street_cars := SFStreetCars.new()
var reflections := SFReflections.new()
var garage := SFGarage.new()
var interiors := SFInteriors.new()
var ambience := SynthAmbience.new()
var _place := 0
var _arrival := {}          # where we are going while the ground there is built
var _waited := 0.0
var _wet := false


func _ready() -> void:
	add_child(hud)
	if city.data.missing_part:
		# part 2 of the download has not been added yet: say so instead of crashing
		hud.setup(city, sky, player)
		hud.set_process(false)
		hud.show_loading("Part 2 is missing: put city_b.pack in the project folder, next to project.godot")
		player.held = true
		set_process_unhandled_input(false)
		set_physics_process(false)
		return
	hud.setup(city, sky, player)
	hud.travel_requested.connect(travel_to)
	player.city = city
	city.focus = player
	add_child(life)
	life.setup(city, player)
	# the asset-car proxies filling the kerbs, and the E-to-take handover to full drivable cars
	add_child(street_cars)
	street_cars.setup(city, player, life, hud)
	landmarks.build(city.data)
	add_child(garage)
	garage.street = street_cars
	garage.setup(city, player, hud)
	# after the garage, so it sees the interact key first and can enter shops instead of cars
	add_child(interiors)
	interiors.setup(city, player, hud)
	garage.interiors = interiors
	add_child(reflections)
	reflections.setup(city, sky, player)
	add_child(ambience)
	ambience.setup(city, player)
	_apply_quality(_detect_quality())
	visit(0)


## Picks a starting quality tier from the GPU name: weak integrated or software adapters start on
## low graphics, everything else on medium. Rendered frames are never benchmarked, so this is cheap.
static func _detect_quality() -> String:
	# `-- --quality=low|medium|high|ultra` on the command line overrides the automatic choice
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--quality="):
			var chosen := arg.trim_prefix("--quality=").to_lower()
			if QUALITY_LEVELS.has(chosen):
				return chosen
	return _quality_for_adapter(RenderingServer.get_video_adapter_name())


static func _is_weak_adapter() -> bool:
	return _quality_for_adapter(RenderingServer.get_video_adapter_name()) == "low"


## Maps a Vulkan adapter name (such as "NVIDIA GeForce MX230" or "Intel(R) UHD Graphics") to a tier.
static func _quality_for_adapter(name: String) -> String:
	var adapter := name.to_lower()
	if adapter == "":
		return "medium"
	if adapter.contains("intel") and not adapter.contains("arc"):
		return "low"
	for hint in WEAK_ADAPTER_HINTS:
		if adapter.contains(hint):
			return "low"
	return "medium"


func visit(index: int) -> void:
	var list := SFPlaces.LIST
	_place = wrapi(index, 0, list.size())
	var entry: Dictionary = list[_place]
	var at := city.data.latlon_to_world(entry.at[0], entry.at[1])
	var look := city.data.latlon_to_world(entry.look[0], entry.look[1])
	var y := city.ground_height(at.x, at.y)
	var bridge: bool = entry.get("bridge", false)
	if bridge:
		y = landmarks.gg_deck(at.y).y
		at.x = landmarks.gg_deck(at.y).x
	_go(Vector3(at.x, y + 0.6, at.y), Vector2(look.x - at.x, look.y - at.y), entry.get("snap", true) and not bridge, bridge)
	hud.toast(entry.name)
	# the GPS points on to the next sight
	var next: Dictionary = list[wrapi(_place + 1, 0, list.size())]
	hud.gps.set_destination(city.data.latlon_to_world(next.at[0], next.at[1]), next.name)


func travel_to(x: float, z: float) -> void:
	var y := maxf(city.ground_height(x, z), 0.0)
	var yaw := player.view_yaw()
	_go(Vector3(x, y + 0.6, z), Vector2(-sin(yaw), -cos(yaw)), true, false)


func _go(at: Vector3, towards: Vector2, snap: bool, bridge: bool) -> void:
	var yaw := atan2(-towards.x, -towards.y)
	player.held = true
	garage.clear()
	street_cars.clear()
	interiors.reset()
	life.clear()
	player.teleport(at, yaw, -0.02)
	_arrival = {"at": at, "yaw": yaw, "snap": snap, "bridge": bridge}
	_waited = 0.0


func _arrive() -> void:
	var at: Vector3 = _arrival.at
	if _arrival.snap:
		# come down on a street, never inside a building
		var street := city.snap_to_street(at)
		at = Vector3(street.x, maxf(street.y, city.ground_height(street.x, street.z)) + 0.4, street.z)
	var space := get_world_3d().direct_space_state
	var from := at + Vector3(0, 2.5 if _arrival.bridge or _arrival.snap else 120.0, 0)
	var query := PhysicsRayQueryParameters3D.create(from, at - Vector3(0, 8, 0))
	query.exclude = [player.get_rid()]
	var hit := space.intersect_ray(query)
	if hit:
		at.y = hit.position.y + 0.05
	player.teleport(at, _arrival.yaw, player.pivot.rotation.x)
	player.held = false
	_arrival = {}
	hud.show_loading("")


func _physics_process(delta: float) -> void:
	if _arrival.is_empty():
		return
	_waited += delta
	var ready_near := city.is_ready_at(_arrival.at)
	if ready_near and _waited > 0.15:
		_arrive()
	elif _waited > 0.4:
		hud.show_loading("Building San Francisco...")


## Applies a quality tier across the whole game: city LOD and detail, sky and lighting effects,
## resolution scaling and anti-aliasing, shadow atlases, texture filtering, mesh LOD and audio mix.
func _apply_quality(value: String) -> void:
	if not QUALITY_LEVELS.has(value):
		value = "medium"
	var tier: int = QUALITY_LEVELS.find(value)
	city.set_quality(value)
	# weak GPUs cannot finish an SDFGI cascade in time (the Vulkan driver resets), so even a forced
	# ultra leaves SDFGI off there; capable GPUs get the full ultra feature set
	sky.sdfgi_allowed = not _is_weak_adapter()
	sky.set_quality(value)
	ambience.set_quality(value)
	life.set_quality(value)
	interiors.set_quality(value)
	_update_ssr()
	var viewport := get_viewport()
	# low graphics: render 3D at two thirds resolution and upscale (FSR 1.0 on Forward+), FXAA instead of MSAA
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if tier == 0 and forward_plus else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = 0.67 if tier == 0 else 1.0
	viewport.fsr_sharpness = 0.25
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][tier]
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if tier == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	# texture filtering, shadow resolution and how eagerly meshes drop to simpler LODs
	viewport.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][tier]
	viewport.positional_shadow_atlas_size = [1024, 2048, 4096, 4096][tier]
	viewport.mesh_lod_threshold = [2.0, 1.0, 0.75, 0.5][tier]
	viewport.use_occlusion_culling = true
	player.camera.far = [5000.0, 10000.0, 18000.0, 26000.0][tier]


## SSR: always on for high and ultra, only on rain-slicked streets for medium, never on low.
func _update_ssr() -> void:
	var q: String = city.quality
	sky.environment.ssr_enabled = q in ["high", "ultra"] or (_wet and q == "medium")


func set_time(mode: String) -> void:
	sky.set_mode(mode)
	city.set_night(mode == "night")
	ambience.set_night(mode == "night")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map_toggle"):
		hud.toggle_map()
	elif event.is_action_pressed("ui_cancel"):
		if hud.map_open():
			hud.toggle_map()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not hud.map_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("next_place", false, true):
		visit(_place + 1)
	elif event.is_action_pressed("previous_place", false, true):
		visit(_place - 1)
	elif event.is_action_pressed("respawn"):
		visit(0)
	elif event.is_action_pressed("help_toggle"):
		hud.toggle_help()
	elif event.is_action_pressed("time_of_day"):
		set_time(SFSky.MODES[(SFSky.MODES.find(sky.mode) + 1) % SFSky.MODES.size()])
		hud.toast(sky.mode.capitalize())
	elif event.is_action_pressed("rain_toggle"):
		_wet = not _wet
		RenderingServer.global_shader_parameter_set("wetness", 1.0 if _wet else 0.12)
		sky.set_wet(_wet)
		# wet streets need reflections of the whole street, not only of the sky
		_update_ssr()
		ambience.set_rain(_wet)
		hud.toast("Rain-slicked streets" if _wet else "Dry streets")
	elif event.is_action_pressed("graphics_quality"):
		_apply_quality(QUALITY_LEVELS[(QUALITY_LEVELS.find(city.quality) + 1) % QUALITY_LEVELS.size()])
		hud.toast("Graphics: " + city.quality)
