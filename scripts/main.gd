extends Node3D
## Ties the city, sky, player and HUD together. Your game can replace this script.

@onready var city: SFCity = $City
@onready var sky: SFSky = $Sky
@onready var landmarks: SFLandmarks = $Landmarks
@onready var player: SFPlayer = $Player

var hud := SFHud.new()
var life := SFLife.new()
var reflections := SFReflections.new()
var garage := SFGarage.new()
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
	landmarks.build(city.data)
	add_child(garage)
	garage.setup(city, player, hud)
	add_child(reflections)
	reflections.setup(city, sky, player)
	_apply_quality("medium")
	visit(0)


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


func _apply_quality(value: String) -> void:
	city.set_quality(value)
	sky.set_high_effects(value == "high")
	if _wet:
		sky.environment.ssr_enabled = value != "low"
	var viewport := get_viewport()
	viewport.msaa_3d = Viewport.MSAA_4X if value == "high" else (Viewport.MSAA_2X if value == "medium" else Viewport.MSAA_DISABLED)
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if value == "low" else Viewport.SCREEN_SPACE_AA_DISABLED
	sky.environment.ssao_enabled = value != "low"
	player.camera.far = [6000.0, 12000.0, 22000.0][["low", "medium", "high"].find(value)]


func set_time(mode: String) -> void:
	sky.set_mode(mode)
	city.set_night(mode == "night")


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
		# wet streets need reflections of the whole street, not only of the sky
		sky.environment.ssr_enabled = _wet or city.quality == "high"
		hud.toast("Rain-slicked streets" if _wet else "Dry streets")
	elif event.is_action_pressed("graphics_quality"):
		var levels := ["low", "medium", "high"]
		var next: String = levels[(levels.find(city.quality) + 1) % 3]
		_apply_quality(next)
		hud.toast("Graphics: " + next)
