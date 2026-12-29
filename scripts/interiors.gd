class_name SFInteriors
extends Node3D
## Enterable shops: procedural storefronts along nearby sidewalks, and a real walk-in room behind
## every door (shelves of goods, counter, till, cooler, lights, EXIT door) built once under the map.

const NAMES: Array[String] = ["Golden Gate Deli", "Bay City Books", "Mission Street Coffee", "Fisherman's Fresh",
		"Nob Hill Market", "Presidio Hardware", "Embarcadero Pizza", "Haight Records", "Twin Peaks Bakery",
		"Chinatown Tea House", "Marina Cleaners", "Castro Flowers", "Sunset Surf Shop", "Union Square Gifts"]
## [primary, sign board, wall, trim, light, counter]
const THEMES: Array = [
		[Color(0.62, 0.2, 0.14), Color(0.93, 0.88, 0.72), Color(0.84, 0.78, 0.66), Color(0.3, 0.17, 0.1), Color(1.0, 0.86, 0.65), Color(0.45, 0.22, 0.14)],
		[Color(0.12, 0.36, 0.4), Color(0.92, 0.84, 0.56), Color(0.76, 0.8, 0.72), Color(0.22, 0.16, 0.12), Color(1.0, 0.9, 0.72), Color(0.2, 0.32, 0.34)],
		[Color(0.3, 0.19, 0.13), Color(0.94, 0.9, 0.8), Color(0.82, 0.74, 0.62), Color(0.16, 0.12, 0.1), Color(1.0, 0.82, 0.6), Color(0.3, 0.2, 0.14)],
		[Color(0.14, 0.42, 0.22), Color(0.94, 0.94, 0.88), Color(0.8, 0.86, 0.78), Color(0.1, 0.24, 0.14), Color(0.95, 0.96, 0.85), Color(0.16, 0.34, 0.2)],
		[Color(0.72, 0.22, 0.1), Color(0.95, 0.9, 0.75), Color(0.88, 0.82, 0.62), Color(0.2, 0.22, 0.12), Color(1.0, 0.84, 0.6), Color(0.42, 0.2, 0.12)],
		[Color(0.3, 0.16, 0.42), Color(0.96, 0.84, 0.3), Color(0.78, 0.76, 0.84), Color(0.1, 0.1, 0.12), Color(0.96, 0.88, 0.95), Color(0.18, 0.12, 0.24)],
		[Color(0.7, 0.24, 0.4), Color(0.9, 0.94, 0.86), Color(0.88, 0.8, 0.78), Color(0.14, 0.26, 0.16), Color(1.0, 0.9, 0.86), Color(0.4, 0.3, 0.22)],
		[Color(0.1, 0.38, 0.56), Color(0.95, 0.88, 0.68), Color(0.86, 0.82, 0.72), Color(0.3, 0.26, 0.22), Color(1.0, 0.94, 0.82), Color(0.18, 0.3, 0.4)],
]
const PRODUCT_COLOURS: Array[Color] = [Color(0.82, 0.2, 0.16), Color(0.95, 0.55, 0.14), Color(0.96, 0.82, 0.24),
		Color(0.32, 0.68, 0.3), Color(0.16, 0.62, 0.62), Color(0.2, 0.42, 0.8), Color(0.55, 0.32, 0.72),
		Color(0.86, 0.42, 0.6), Color(0.92, 0.88, 0.78), Color(0.48, 0.32, 0.2)]
## The room sits this far below the street, directly under the shop the player walked into, so the
## city keeps streaming, the radar and everything else still see the player at the same street corner.
const ROOM_DEPTH := -420.0
const ROOM_HX := 4.5
const ROOM_HZ := 3.5
const MAX_ENTRANCES := 8
const REACH := 3.5
const DOOR_XZ := Vector2(0.0, 3.1)

var city: SFCity
var player: SFPlayer
var hud: SFHud

var _entrances: Array[Dictionary] = []
var _scanned_at := Vector3.INF
var _retry := 0.0
var _inside := false
var _cooldown := 0.0
var _prompted := -1
var _outside_at := Vector3.ZERO
var _outside_yaw := 0.0
var _current := -1

var _room: Node3D
var _wall_mat: StandardMaterial3D
var _trim_mat: StandardMaterial3D
var _counter_mat: StandardMaterial3D
var _door_mat: StandardMaterial3D
var _board_mat: StandardMaterial3D
var _lights: Array[OmniLight3D] = []
var _shop_label: Label3D
var _mats := {}


func setup(city_: SFCity, player_: SFPlayer, hud_: SFHud) -> void:
	city = city_
	player = player_
	hud = hud_
	_ensure_action()
	_build_room()


func _ensure_action() -> void:
	if InputMap.has_action("enter_vehicle"):
		return
	InputMap.add_action("enter_vehicle")
	var k := InputEventKey.new()
	k.physical_keycode = KEY_E
	InputMap.action_add_event("enter_vehicle", k)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_X
	InputMap.action_add_event("enter_vehicle", b)


## Called when the player travels elsewhere: forget the old shop and rebuild entrances at the new place.
func reset() -> void:
	_inside = false
	_current = -1
	_prompted = -1
	_cooldown = 0.2
	_scanned_at = Vector3.INF
	if player != null:
		player.indoors = false
	_clear_entrances()


func is_inside() -> bool:
	return _inside


## Nearest entrance marker to the player within `reach` metres, or an empty dictionary.
func nearest_entrance(reach: float) -> Dictionary:
	if _entrances.is_empty() or player == null:
		return {}
	var here := player.global_position
	var best: Dictionary = {}
	var best_d := reach
	for e in _entrances:
		var at: Vector3 = e.at
		var d := at.distance_to(here)
		if d < best_d:
			best_d = d
			best = e
	return best


func _unhandled_input(event: InputEvent) -> void:
	if city == null or player == null or hud == null or _cooldown > 0.0:
		return
	if player.held or hud.map_open():
		return
	if not event.is_action_pressed("enter_vehicle"):
		return
	var handled := false
	if _inside:
		_try_exit()
		handled = true
	elif player.vehicle == null and not player.flying:
		var e := nearest_entrance(REACH)
		if not e.is_empty():
			_enter(e)
			handled = true
	if handled:
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if city == null or player == null or hud == null:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _inside or player.vehicle != null or player.flying or player.held or hud.map_open():
		return
	_retry -= delta
	if _retry <= 0.0:
		_retry = 1.2
		if _entrances.is_empty() or player.global_position.distance_to(_scanned_at) > 120.0:
			_scan()
	if _entrances.is_empty():
		return
	var near := nearest_entrance(REACH + 2.0)
	if near.is_empty():
		_prompted = -1
		return
	var at: Vector3 = near.at
	var idx: int = int(near.index)
	if player.global_position.distance_to(at) < REACH and _prompted != idx:
		_prompted = idx
		hud.toast("Press E to enter " + str(near.name))


func _enter(e: Dictionary) -> void:
	_outside_at = player.global_position
	_outside_yaw = player.view_yaw()
	_inside = true
	_cooldown = 0.4
	_prompted = -1
	var theme: int = int(e.theme)
	_current = int(e.index)
	_apply_theme(theme, str(e.name))
	var room_pos := Vector3(_outside_at.x, ROOM_DEPTH, _outside_at.z)
	_room.position = room_pos
	player.indoors = true
	player.teleport(room_pos + Vector3(0.0, 0.12, 1.45), 0.0, -0.06)
	hud.toast("Entered %s - walk to the EXIT door and press E" % str(e.name))


func _try_exit() -> void:
	_cooldown = 0.35
	var local := player.global_position - _room.position
	if Vector2(local.x, local.z).distance_to(DOOR_XZ) > 1.25:
		hud.toast("Walk to the green EXIT door to leave")
		return
	_inside = false
	_current = -1
	player.indoors = false
	player.teleport(_outside_at, _outside_yaw, -0.05)
	hud.toast("Back on the street")


# --- street entrances -------------------------------------------------------------------------

func _scan() -> void:
	_scanned_at = player.global_position
	_clear_entrances()
	var here := Vector2(player.global_position.x, player.global_position.z)
	# streets_near carries the real carriageway width, pavement width and blocked sides, unlike the
	# simplified streets_around copy that the radar draws.
	var streets: Array = city.streets_near(player.global_position)
	var cands: Array[Dictionary] = []
	for street in streets:
		var pts3: PackedVector3Array = street[1]
		var width: float = float(street[2])
		var walk: float = float(street[5])
		var blocked: int = int(street[6])
		var bridge: bool = bool(street[7])
		if bridge or pts3.size() < 2 or walk < 1.2:
			continue
		var off := width * 0.5 + clampf(walk * 0.55, 1.25, 2.2)
		for i in range(1, pts3.size()):
			var a := Vector2(pts3[i - 1].x, pts3[i - 1].z)
			var b := Vector2(pts3[i].x, pts3[i].z)
			var seg := a.distance_to(b)
			if seg < 26.0:
				continue
			var dir := (b - a) / seg
			var nrm := Vector2(-dir.y, dir.x)
			for side: float in [-1.0, 1.0]:
				if blocked & (2 if side > 0.0 else 1):
					continue
				var t := 16.0
				while t < seg - 12.0:
					var p := a + dir * t + nrm * off * side
					t += 42.0
					var dist := p.distance_to(here)
					if dist < 12.0 or dist > 150.0:
						continue
					var cell := Vector2i(floori(p.x / 22.0), floori(p.y / 22.0))
					if absi(hash(cell + Vector2i(31, 17))) % 100 >= 58:
						continue
					var gy: float = city.ground_height(p.x, p.y)
					if gy < 1.5 or gy > 320.0:
						continue
					var dup := false
					for q in cands:
						var qp: Vector2 = q.pos
						if qp.distance_to(p) < 26.0:
							dup = true
							break
					if dup:
						continue
					cands.append({"pos": p, "gy": gy, "yaw": atan2(-nrm.x * side, -nrm.y * side)})
	for k in MAX_ENTRANCES:
		if cands.is_empty():
			break
		var pick := 0
		var best_d := INF
		for ci in cands.size():
			var cp: Vector2 = cands[ci].pos
			var d := cp.distance_squared_to(here)
			if d < best_d:
				best_d = d
				pick = ci
		var chosen: Dictionary = cands[pick]
		cands.remove_at(pick)
		_place_entrance(k, chosen)


func _clear_entrances() -> void:
	for e in _entrances:
		var node: Node3D = e.node
		if is_instance_valid(node):
			node.queue_free()
	_entrances.clear()


func _place_entrance(k: int, c: Dictionary) -> void:
	var p: Vector2 = c.pos
	var gy: float = c.gy
	var yaw: float = c.yaw
	var at := Vector3(p.x, gy + 0.03, p.y)
	var theme := k % THEMES.size()
	var name_: String = NAMES[k % NAMES.size()]
	var node := Node3D.new()
	node.position = at
	node.rotation.y = yaw
	node.name = "Shop%d" % k
	add_child(node)
	_build_storefront(node, theme, name_)
	_entrances.append({"node": node, "at": at, "yaw": yaw, "name": name_, "theme": theme, "index": k})


func _theme_mat(theme: int, slot: int) -> StandardMaterial3D:
	var key := "%d_%d" % [theme, slot]
	var found: StandardMaterial3D = _mats.get(key)
	if found:
		return found
	var palette: Array = THEMES[theme]
	var colour: Color = palette[slot]
	var m: StandardMaterial3D
	if slot == 4:
		m = _std(Color(0.2, 0.2, 0.22), 0.55)
	else:
		m = _std(colour, 0.7 if slot != 1 else 0.55)
	_mats[key] = m
	return m


func _glow_mat(albedo: Color, emission: Color, energy: float) -> StandardMaterial3D:
	var key := "glow_%s_%s_%s" % [albedo.to_html(), emission.to_html(), energy]
	var found: StandardMaterial3D = _mats.get(key)
	if found:
		return found
	var m := _std(albedo, 0.2)
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


func _build_storefront(root: Node3D, theme: int, name_: String) -> void:
	var primary := _theme_mat(theme, 0)
	var board := _theme_mat(theme, 1)
	var trim := _theme_mat(theme, 3)
	var base := _std(Color(0.42, 0.42, 0.44), 0.85)
	var warm := _glow_mat(Color(0.35, 0.3, 0.22), Color(1.0, 0.8, 0.52), 1.7)
	var pane := _glow_mat(Color(0.3, 0.32, 0.34), Color(1.0, 0.86, 0.62), 1.1)
	var metal := _mats.get("brass") as StandardMaterial3D
	if metal == null:
		metal = _std(Color(0.78, 0.62, 0.3), 0.3, 0.9)
		_mats["brass"] = metal
	# the little shop box behind the shopfront: two side walls, a back wall, a roof slab and a
	# cornice, so the storefront reads as a built shop and not a floating facade
	var shell := _std(Color(0.72, 0.68, 0.6), 0.88)
	_box(root, Vector3(0.16, 2.9, 1.45), Vector3(-1.78, 1.45, -0.74), shell)
	_box(root, Vector3(0.16, 2.9, 1.45), Vector3(1.78, 1.45, -0.74), shell)
	_box(root, Vector3(3.72, 2.9, 0.16), Vector3(0.0, 1.45, -1.46), shell)
	_box(root, Vector3(3.95, 0.18, 1.7), Vector3(0.0, 3.02, -0.7), trim)
	_box(root, Vector3(4.05, 0.12, 1.82), Vector3(0.0, 3.16, -0.68), primary)
	var body := StaticBody3D.new()
	root.add_child(body)
	_collider(body, Vector3(3.86, 3.1, 1.62), Vector3(0.0, 1.55, -0.72))
	_box(root, Vector3(3.6, 0.16, 0.9), Vector3(0.0, 0.08, 0.15), base)
	_box(root, Vector3(0.28, 2.9, 0.42), Vector3(-1.66, 1.45, 0.0), trim)
	_box(root, Vector3(0.28, 2.9, 0.42), Vector3(1.66, 1.45, 0.0), trim)
	_box(root, Vector3(3.6, 0.42, 0.5), Vector3(0.0, 2.95, 0.0), primary)
	_box(root, Vector3(3.0, 0.52, 0.14), Vector3(0.0, 3.24, 0.1), board)
	var label := Label3D.new()
	label.text = name_
	label.font_size = 64
	label.pixel_size = 0.0036
	label.position = Vector3(0.0, 3.24, 0.18)
	label.modulate = Color(0.1, 0.08, 0.07)
	label.outline_size = 0
	label.shaded = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	root.add_child(label)
	# striped awning sloping down over the pavement
	var stripe_alt := _theme_mat(theme, 1)
	for s in 5:
		var stripe: StandardMaterial3D = stripe_alt if s % 2 == 1 else primary
		_box(root, Vector3(0.66, 0.07, 1.3), Vector3(-1.32 + 0.66 * s, 2.44, 0.58), stripe, Vector3(0.24, 0.0, 0.0))
	# display window with a warm interior glow and a mullion
	_box(root, Vector3(1.78, 1.5, 0.09), Vector3(-0.55, 1.42, 0.05), warm)
	_box(root, Vector3(0.07, 1.5, 0.13), Vector3(-0.55, 1.42, 0.09), trim)
	_box(root, Vector3(1.9, 0.1, 0.2), Vector3(-0.55, 0.66, 0.1), trim)
	# glazed door with brass handle
	_box(root, Vector3(0.94, 2.25, 0.1), Vector3(0.98, 1.18, 0.05), trim)
	_box(root, Vector3(0.62, 1.05, 0.04), Vector3(0.98, 1.62, 0.11), pane)
	_box(root, Vector3(0.06, 0.3, 0.08), Vector3(0.6, 1.08, 0.12), metal)
	# little step lamp over the sign
	_box(root, Vector3(0.26, 0.1, 0.16), Vector3(0.0, 2.72, 0.42), _glow_mat(Color(0.4, 0.34, 0.2), Color(1.0, 0.82, 0.55), 2.4))


# --- the room under the map -------------------------------------------------------------------

func _build_room() -> void:
	_room = Node3D.new()
	_room.name = "ShopRoom"
	_room.position = Vector3(0.0, ROOM_DEPTH, 0.0)
	add_child(_room)
	_wall_mat = _std(Color(0.82, 0.76, 0.65), 0.9)
	_trim_mat = _std(Color(0.22, 0.15, 0.1), 0.6)
	_counter_mat = _std(Color(0.35, 0.2, 0.13), 0.6)
	_door_mat = _std(Color(0.24, 0.3, 0.26), 0.55)
	_board_mat = _std(Color(0.24, 0.15, 0.09), 0.55)
	var floor_mat := _std(Color(0.62, 0.6, 0.55), 0.35)
	floor_mat.albedo_texture = _checker(Color(0.7, 0.68, 0.62), Color(0.2, 0.21, 0.23))
	floor_mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	var ceiling_mat := _std(Color(0.74, 0.73, 0.7), 0.9)
	var white := _std(Color(0.82, 0.81, 0.78), 0.5)
	var metal := _std(Color(0.72, 0.74, 0.77), 0.25, 0.9)
	var dark := _std(Color(0.08, 0.08, 0.09), 0.5)
	var light_panel := _glow_mat(Color(0.95, 0.93, 0.88), Color(1.0, 0.95, 0.85), 1.9)
	var cool_glass := _glow_mat(Color(0.25, 0.34, 0.42), Color(0.72, 0.86, 1.0), 1.05)
	var screen := _glow_mat(Color(0.1, 0.14, 0.18), Color(0.4, 0.85, 1.0), 1.6)

	# shell: floor, ceiling and four walls (visuals) + one static body for collision. The shell casts
	# shadows so the sun and sky outside cannot shine through the ceiling into the room.
	_box(_room, Vector3(ROOM_HX * 2.0, 0.12, ROOM_HZ * 2.0), Vector3(0.0, -0.06, 0.0), floor_mat, Vector3.ZERO, true)
	_box(_room, Vector3(ROOM_HX * 2.0, 0.14, ROOM_HZ * 2.0), Vector3(0.0, 3.17, 0.0), ceiling_mat, Vector3.ZERO, true)
	_box(_room, Vector3(0.14, 3.1, ROOM_HZ * 2.0), Vector3(-ROOM_HX - 0.07, 1.55, 0.0), _wall_mat, Vector3.ZERO, true)
	_box(_room, Vector3(0.14, 3.1, ROOM_HZ * 2.0), Vector3(ROOM_HX + 0.07, 1.55, 0.0), _wall_mat, Vector3.ZERO, true)
	_box(_room, Vector3(ROOM_HX * 2.0 + 0.28, 3.1, 0.14), Vector3(0.0, 1.55, -ROOM_HZ - 0.07), _wall_mat, Vector3.ZERO, true)
	_box(_room, Vector3(ROOM_HX * 2.0 + 0.28, 3.1, 0.14), Vector3(0.0, 1.55, ROOM_HZ + 0.07), _wall_mat, Vector3.ZERO, true)
	var body := StaticBody3D.new()
	_room.add_child(body)
	_collider(body, Vector3(ROOM_HX * 2.0 + 0.8, 0.5, ROOM_HZ * 2.0 + 0.8), Vector3(0.0, -0.25, 0.0))
	_collider(body, Vector3(ROOM_HX * 2.0 + 0.8, 0.5, ROOM_HZ * 2.0 + 0.8), Vector3(0.0, 3.35, 0.0))
	_collider(body, Vector3(0.4, 3.6, ROOM_HZ * 2.0 + 0.8), Vector3(-ROOM_HX - 0.2, 1.6, 0.0))
	_collider(body, Vector3(0.4, 3.6, ROOM_HZ * 2.0 + 0.8), Vector3(ROOM_HX + 0.2, 1.6, 0.0))
	_collider(body, Vector3(ROOM_HX * 2.0 + 0.8, 3.6, 0.4), Vector3(0.0, 1.6, -ROOM_HZ - 0.2))
	_collider(body, Vector3(ROOM_HX * 2.0 + 0.8, 3.6, 0.4), Vector3(0.0, 1.6, ROOM_HZ + 0.2))

	# skirting and chair rail on the back wall
	_box(_room, Vector3(ROOM_HX * 2.0, 0.16, 0.06), Vector3(0.0, 0.08, -ROOM_HZ + 0.03), _trim_mat)
	_box(_room, Vector3(ROOM_HX * 2.0, 0.06, 0.05), Vector3(0.0, 0.96, -ROOM_HZ + 0.03), _trim_mat)
	_box(_room, Vector3(0.06, 0.16, ROOM_HZ * 2.0), Vector3(-ROOM_HX + 0.03, 0.08, 0.0), _trim_mat)
	_box(_room, Vector3(0.06, 0.16, ROOM_HZ * 2.0), Vector3(ROOM_HX - 0.03, 0.08, 0.0), _trim_mat)

	# shelves on the back wall: wooden boards + colourful goods in two multimeshes
	var mm_boards := MultiMesh.new()
	mm_boards.transform_format = MultiMesh.TRANSFORM_3D
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(2.2, 0.06, 0.44)
	mm_boards.mesh = board_mesh
	mm_boards.instance_count = 15
	var shelf_ys: Array[float] = [0.35, 0.82, 1.29, 1.76, 2.23]
	var unit_xs: Array[float] = [-2.35, 0.0, 2.35]
	var bi := 0
	for ux in unit_xs:
		for sy in shelf_ys:
			mm_boards.set_instance_transform(bi, Transform3D(Basis.IDENTITY, Vector3(ux, sy, -3.22)))
			bi += 1
	var board_mmi := MultiMeshInstance3D.new()
	board_mmi.multimesh = mm_boards
	board_mmi.material_override = _board_mat
	board_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_room.add_child(board_mmi)

	var product_mat := StandardMaterial3D.new()
	product_mat.albedo_color = Color.WHITE
	product_mat.vertex_color_use_as_albedo = true
	product_mat.roughness = 0.65
	var mm_goods := MultiMesh.new()
	mm_goods.transform_format = MultiMesh.TRANSFORM_3D
	mm_goods.use_colors = true
	var goods_mesh := BoxMesh.new()
	goods_mesh.size = Vector3(0.2, 0.26, 0.24)
	mm_goods.mesh = goods_mesh
	mm_goods.instance_count = 96
	var gi := 0
	for ui in unit_xs.size():
		var ux: float = unit_xs[ui]
		for row in 4:
			var base_y: float = shelf_ys[row] + 0.16
			for col in 8:
				var px := ux - 0.86 + col * 0.245
				var h := hash(Vector3(ui * 13.0 + col, row * 1.7, 4.2))
				var colour: Color = PRODUCT_COLOURS[absi(h) % PRODUCT_COLOURS.size()]
				var tall := 0.09 if (absi(h) / 7) % 4 == 0 else 0.0
				mm_goods.set_instance_transform(gi, Transform3D(Basis.IDENTITY, Vector3(px, base_y + tall, -3.16)))
				mm_goods.set_instance_color(gi, colour)
				gi += 1
	var goods_mmi := MultiMeshInstance3D.new()
	goods_mmi.multimesh = mm_goods
	goods_mmi.material_override = product_mat
	goods_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_room.add_child(goods_mmi)

	# counter with till and glass display case (left)
	_box(_room, Vector3(2.8, 1.0, 0.78), Vector3(-2.6, 0.5, -0.9), _counter_mat)
	_box(_room, Vector3(2.95, 0.07, 0.9), Vector3(-2.6, 1.035, -0.9), dark)
	_box(_room, Vector3(0.42, 0.12, 0.36), Vector3(-3.2, 1.13, -0.9), dark)
	_box(_room, Vector3(0.32, 0.22, 0.05), Vector3(-3.2, 1.3, -0.76), screen, Vector3(-0.3, 0.0, 0.0))
	_box(_room, Vector3(0.95, 0.06, 0.62), Vector3(-1.6, 1.07, -0.9), dark)
	_box(_room, Vector3(0.88, 0.42, 0.55), Vector3(-1.6, 1.31, -0.9), cool_glass)
	# drinks cooler against the right wall
	_box(_room, Vector3(0.8, 2.2, 1.5), Vector3(4.06, 1.1, -2.45), dark)
	_box(_room, Vector3(0.04, 1.8, 1.26), Vector3(3.64, 1.15, -2.45), cool_glass)
	_box(_room, Vector3(0.06, 0.3, 0.05), Vector3(3.6, 1.2, -1.98), metal)
	for sy: float in [0.72, 1.18, 1.64]:
		_box(_room, Vector3(0.03, 0.04, 1.2), Vector3(3.61, sy, -2.45), dark)

	# framed pictures on the left wall
	var art_cols: Array[Color] = [Color(0.86, 0.42, 0.22), Color(0.2, 0.5, 0.62), Color(0.82, 0.7, 0.3)]
	for ai in 3:
		_box(_room, Vector3(0.05, 0.92, 0.72), Vector3(-ROOM_HX + 0.04, 1.75, -1.9 + ai * 1.25), white)
		_box(_room, Vector3(0.06, 0.78, 0.58), Vector3(-ROOM_HX + 0.06, 1.75, -1.9 + ai * 1.25), _std(art_cols[ai], 0.7))

	# potted plants by the corners
	var leaf := _std(Color(0.16, 0.4, 0.18), 0.8)
	var pot := _std(Color(0.3, 0.22, 0.18), 0.8)
	for sx: float in [-3.9, 3.9]:
		_box(_room, Vector3(0.42, 0.46, 0.42), Vector3(sx, 0.23, 2.85), pot)
		_box(_room, Vector3(0.72, 0.95, 0.72), Vector3(sx, 0.95, 2.85), leaf)
		_box(_room, Vector3(0.5, 0.5, 0.5), Vector3(sx, 1.55, 2.85), leaf)

	# exit door on the front wall (behind the spawn point) with glowing EXIT sign
	_box(_room, Vector3(1.12, 2.3, 0.08), Vector3(0.0, 1.15, ROOM_HZ - 0.06), _door_mat)
	_box(_room, Vector3(0.1, 2.42, 0.12), Vector3(-0.62, 1.21, ROOM_HZ - 0.07), white)
	_box(_room, Vector3(0.1, 2.42, 0.12), Vector3(0.62, 1.21, ROOM_HZ - 0.07), white)
	_box(_room, Vector3(1.34, 0.12, 0.12), Vector3(0.0, 2.42, ROOM_HZ - 0.07), white)
	_box(_room, Vector3(0.86, 0.07, 0.09), Vector3(0.0, 1.05, ROOM_HZ - 0.13), metal)
	_box(_room, Vector3(0.52, 0.2, 0.05), Vector3(0.0, 2.7, ROOM_HZ - 0.1), dark)
	var exit_label := Label3D.new()
	exit_label.text = "EXIT"
	exit_label.font_size = 64
	exit_label.pixel_size = 0.0028
	exit_label.position = Vector3(0.0, 2.7, ROOM_HZ - 0.14)
	exit_label.rotation.y = PI
	exit_label.modulate = Color(0.35, 1.0, 0.5)
	exit_label.outline_size = 0
	exit_label.shaded = false
	_room.add_child(exit_label)
	_box(_room, Vector3(1.5, 0.02, 0.8), Vector3(0.0, 0.012, 2.5), _std(Color(0.12, 0.16, 0.14), 0.95))

	# shop name board over the shelves
	_box(_room, Vector3(4.6, 0.62, 0.08), Vector3(0.0, 2.7, -ROOM_HZ + 0.06), _trim_mat)
	_shop_label = Label3D.new()
	_shop_label.font_size = 72
	_shop_label.pixel_size = 0.0042
	_shop_label.position = Vector3(0.0, 2.7, -ROOM_HZ + 0.12)
	_shop_label.modulate = Color(0.96, 0.9, 0.76)
	_shop_label.outline_size = 0
	_shop_label.shaded = false
	_room.add_child(_shop_label)

	# ceiling light panels and their warm light
	for sx: float in [-2.1, 2.1]:
		_box(_room, Vector3(1.9, 0.05, 0.55), Vector3(sx, 3.07, -0.3), light_panel)
		var omni := OmniLight3D.new()
		omni.position = Vector3(sx, 2.45, 0.2)
		omni.omni_range = 10.0
		omni.light_energy = 1.8
		omni.light_color = Color(1.0, 0.86, 0.65)
		omni.shadow_enabled = false
		_room.add_child(omni)
		_lights.append(omni)


func _apply_theme(theme: int, name_: String) -> void:
	var palette: Array = THEMES[theme]
	var wall: Color = palette[2]
	var trim: Color = palette[3]
	var light: Color = palette[4]
	var counter: Color = palette[5]
	# keep the walls a little deeper than the raw palette so the room does not wash out under
	# bright daytime sky ambient + the ceiling lights
	_wall_mat.albedo_color = Color(wall.r * 0.8, wall.g * 0.8, wall.b * 0.8)
	_trim_mat.albedo_color = trim
	_counter_mat.albedo_color = counter
	_door_mat.albedo_color = trim.lerp(Color(0.2, 0.36, 0.26), 0.55)
	_board_mat.albedo_color = _theme_mat(theme, 1).albedo_color * 0.35
	_shop_label.text = name_
	for omni in _lights:
		omni.light_color = light


# --- small mesh helpers -----------------------------------------------------------------------

static func _std(colour: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	m.metallic = metal
	return m


static func _checker(a: Color, b: Color) -> ImageTexture:
	const RES := 64
	const CELLS := 8
	var image := Image.create(RES, RES, false, Image.FORMAT_RGB8)
	var step := RES / CELLS
	for y in RES:
		for x in RES:
			var even := (floori(float(x) / float(step)) + floori(float(y) / float(step))) % 2 == 0
			image.set_pixel(x, y, a if even else b)
	return ImageTexture.create_from_image(image)


func _box(parent: Node3D, size: Vector3, at: Vector3, mat: Material, rot := Vector3.ZERO, cast := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _collider(body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
