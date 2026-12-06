## NavigationHUD — Unified Compass Bar, 3D World Waypoint & Layout-Driven City Map
## Reads active objective & waypoint from ObjectiveManager and live Camera3D/Player transforms.
extends CanvasLayer

const Layout := preload("res://scene/nexus_street/scripts/nexus_city_layout.gd")
const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")

@export var map_enabled: bool = true

@onready var compass_panel: PanelContainer = $CompassContainer
@onready var compass_canvas: Control = $CompassContainer/Margin/CompassCanvas
@onready var waypoint_root: Control = $WaypointLayer
@onready var waypoint_badge: Control = $WaypointLayer/WaypointBadge
@onready var waypoint_diamond: Label = $WaypointLayer/WaypointBadge/VBox/Diamond
@onready var waypoint_title: Label = $WaypointLayer/WaypointBadge/VBox/TitleLabel
@onready var waypoint_dist: Label = $WaypointLayer/WaypointBadge/VBox/DistLabel

@onready var map_backdrop: ColorRect = $MapLayer/MapBackdrop
@onready var map_canvas: Control = $MapLayer/MapBackdrop/CenterContainer/MapPanel/Margin/VBox/BodySplit/MapFrame/MapCanvas
@onready var map_close_button: Button = $MapLayer/MapBackdrop/CenterContainer/MapPanel/Margin/VBox/Header/CloseButton
@onready var map_coords_label: Label = $MapLayer/MapBackdrop/CenterContainer/MapPanel/Margin/VBox/BodySplit/LegendPanel/LegendMargin/LegendVBox/PlayerCoordsLabel
@onready var map_target_label: Label = $MapLayer/MapBackdrop/CenterContainer/MapPanel/Margin/VBox/BodySplit/LegendPanel/LegendMargin/LegendVBox/TargetDistLabel

var is_map_open: bool = false
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _heading_rad: float = 0.0
var _target_bearing_rad: float = 0.0
var _target_distance_m: float = 0.0
var _waypoint_active: bool = false
var _waypoint_pos: Vector3 = Vector3.ZERO
var _waypoint_label: String = ""
var _om = null
var _cached_player: CharacterBody3D = null
var _last_drawn_heading: float = -99.0
var _last_drawn_bearing: float = -99.0
var _last_drawn_dist_int: int = -1
var _last_drawn_wp_active: int = -1

const COMPASS_FOV_DEG := 140.0
const MAP_WORLD_HALF := 160.0 # 5x5 chunks * 64m / 2 = 160m


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_om = ObjectiveManagerScript.instance

	if map_backdrop:
		map_backdrop.visible = false
	if waypoint_badge:
		waypoint_badge.visible = false
	if compass_canvas:
		compass_canvas.draw.connect(_on_draw_compass)
	if map_canvas:
		map_canvas.draw.connect(_on_draw_city_map)
	if map_close_button:
		map_close_button.pressed.connect(close_map)

	if _om and _om.has_signal("waypoint_updated"):
		_om.waypoint_updated.connect(_on_waypoint_updated)
		var wp: Dictionary = _om.get_waypoint()
		_on_waypoint_updated(wp.get("active", false), wp.get("world_pos", Vector3.ZERO), wp.get("label", ""))


func _exit_tree() -> void:
	if _om and _om.has_signal("waypoint_updated") and _om.waypoint_updated.is_connected(_on_waypoint_updated):
		_om.waypoint_updated.disconnect(_on_waypoint_updated)


func _on_waypoint_updated(active: bool, world_pos: Vector3, label: String) -> void:
	_waypoint_active = active
	_waypoint_pos = world_pos
	_waypoint_label = label
	if waypoint_title:
		waypoint_title.text = label
	if not active and waypoint_badge:
		waypoint_badge.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not map_enabled:
		return

	var pressed_map := event.is_action_pressed("toggle_map")
	if not pressed_map and event is InputEventKey:
		var key_ev := event as InputEventKey
		pressed_map = key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_M
	if pressed_map:
		toggle_map()
		get_viewport().set_input_as_handled()
	elif is_map_open and (event.is_action_pressed("case_log") or event.is_action_pressed("evidence_board")):
		close_map()
	elif is_map_open and event.is_action_pressed("ui_cancel"):
		close_map()
		get_viewport().set_input_as_handled()


func toggle_map() -> void:
	if is_map_open:
		close_map()
	else:
		open_map()


func open_map() -> void:
	if not map_enabled or is_map_open:
		return
	var mf := get_tree().root.get_node_or_null("MissionFlow") if is_inside_tree() and get_tree().root else null
	if mf and mf.has_method("is_transitioning") and mf.is_transitioning():
		return
	var player := _get_player()
	if not _is_driving_vehicle():
		if player and "control_enabled" in player and not player.control_enabled:
			return
	elif _is_blocked_by_overlay_ui():
		return

	var clog := get_node_or_null("../CaseLog")
	if clog and "is_open" in clog and clog.is_open:
		clog.close_log()
	var eboard := get_node_or_null("../EvidenceBoard")
	if eboard and "is_open" in eboard and eboard.is_open:
		eboard.close_board()

	is_map_open = true
	_prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	if map_backdrop:
		map_backdrop.visible = true
	_update_navigation_math()
	if map_canvas:
		map_canvas.queue_redraw()


func close_map() -> void:
	if not is_map_open:
		return
	is_map_open = false
	if map_backdrop:
		map_backdrop.visible = false
	get_tree().paused = false
	Input.mouse_mode = _prev_mouse_mode


func _process(_delta: float) -> void:
	_update_navigation_math()
	if compass_canvas:
		var dist_int := int(roundf(_target_distance_m))
		var wp_int := 1 if _waypoint_active else 0
		if absf(_heading_rad - _last_drawn_heading) > 0.002 or absf(_target_bearing_rad - _last_drawn_bearing) > 0.002 or dist_int != _last_drawn_dist_int or wp_int != _last_drawn_wp_active:
			_last_drawn_heading = _heading_rad
			_last_drawn_bearing = _target_bearing_rad
			_last_drawn_dist_int = dist_int
			_last_drawn_wp_active = wp_int
			compass_canvas.queue_redraw()
	_update_projected_waypoint()
	if is_map_open and map_canvas:
		map_canvas.queue_redraw()


func _is_driving_vehicle() -> bool:
	if not is_inside_tree():
		return false
	for v in get_tree().get_nodes_in_group("vehicle"):
		if is_instance_valid(v) and "is_occupied" in v and v.is_occupied:
			return true
	var cur := get_tree().current_scene
	var sedan := cur.get_node_or_null("DetectiveSedan") if cur else null
	return sedan != null and "is_occupied" in sedan and sedan.is_occupied


func _is_blocked_by_overlay_ui() -> bool:
	var root := get_tree().root if is_inside_tree() else null
	if not root:
		return false
	for node_name in ["TitleBriefingUI", "PauseMenu", "BlackLedgerPuzzle", "EndingChoiceUI", "EndingScreen", "CutsceneController", "InspectionModal"]:
		var n := root.find_child(node_name, true, false)
		if n and n.has_method("is_blocking_gameplay") and n.is_blocking_gameplay():
			return true
		if n and "is_open" in n and n.is_open:
			return true
		if n and "is_active" in n and n.is_active:
			return true
	var dm_script := preload("res://scripts/narrative/dialogue_manager.gd")
	if dm_script and dm_script.instance and dm_script.instance.has_method("is_dialogue_active") and dm_script.instance.is_dialogue_active():
		return true
	return false


func _get_player() -> CharacterBody3D:
	if _cached_player and is_instance_valid(_cached_player):
		return _cached_player
	if not is_inside_tree():
		return null
	_cached_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	return _cached_player


func _get_active_camera() -> Camera3D:
	if not is_inside_tree() or not get_viewport():
		return null
	return get_viewport().get_camera_3d()


func _update_navigation_math() -> void:
	var player := _get_player()
	var cam := _get_active_camera()

	# Heading clockwise from Godot North (-Z): N=0, E=+PI/2, S=+-PI, W=-PI/2
	var forward := Vector3(0.0, 0.0, -1.0)
	if cam:
		forward = -cam.global_transform.basis.z
	elif player:
		var pivot := player.get_node_or_null("CameraPivot") as Node3D
		if pivot:
			forward = -pivot.global_transform.basis.z
		else:
			forward = -player.global_transform.basis.z

	var flat_fwd := Vector2(forward.x, forward.z)
	if flat_fwd.length_squared() > 0.0001:
		flat_fwd = flat_fwd.normalized()
		_heading_rad = atan2(flat_fwd.x, -flat_fwd.y)

	if player and _waypoint_active:
		var delta_vec := _waypoint_pos - player.global_position
		_target_distance_m = Vector2(delta_vec.x, delta_vec.z).length()
		if _target_distance_m > 0.01:
			_target_bearing_rad = atan2(delta_vec.x, -delta_vec.z)
	else:
		_target_distance_m = 0.0

	if is_map_open and player:
		if map_coords_label:
			var chunk := Layout.world_to_chunk(player.global_position)
			map_coords_label.text = "Sector %s  (X: %.0fm, Z: %.0fm)" % [str(chunk), player.global_position.x, player.global_position.z]
		if map_target_label:
			if _waypoint_active:
				map_target_label.text = "%s: %.0f m" % [_waypoint_label if not _waypoint_label.is_empty() else "Target", _target_distance_m]
			else:
				map_target_label.text = "Reserve Entrance: (0, -2)"


func _update_projected_waypoint() -> void:
	if not waypoint_badge:
		return
	if not _waypoint_active or is_map_open:
		waypoint_badge.visible = false
		return

	var cam := _get_active_camera()
	var player := _get_player()
	if not cam or not player:
		waypoint_badge.visible = false
		return

	waypoint_badge.visible = true
	var dist_int := int(roundf(_target_distance_m))
	if waypoint_dist:
		waypoint_dist.text = "%d m" % dist_int

	var vp_size := get_viewport().get_visible_rect().size
	var behind := cam.is_position_behind(_waypoint_pos)
	var screen_pos := cam.unproject_position(_waypoint_pos)

	if behind:
		screen_pos.x = vp_size.x - screen_pos.x
		screen_pos.y = vp_size.y - 52.0

	var margin_x := 64.0
	var margin_top := 82.0
	var margin_bottom := 56.0
	var clamped_x := clampf(screen_pos.x, margin_x, vp_size.x - margin_x)
	var clamped_y := clampf(screen_pos.y, margin_top, vp_size.y - margin_bottom)
	var is_clamped := behind or not is_equal_approx(clamped_x, screen_pos.x) or not is_equal_approx(clamped_y, screen_pos.y)

	if waypoint_diamond:
		waypoint_diamond.text = "◈" if not is_clamped else ("◀ ◈" if screen_pos.x < vp_size.x * 0.5 else "◈ ▶")
		waypoint_diamond.modulate = Color(0.95, 0.78, 0.32, 0.92) if is_clamped else Color(0.38, 0.86, 0.98, 0.96)
	if waypoint_title:
		waypoint_title.visible = not is_clamped or _target_distance_m <= 120.0

	var badge_size := waypoint_badge.size
	waypoint_badge.position = Vector2(clamped_x - badge_size.x * 0.5, clamped_y - badge_size.y * 0.5)


func _on_draw_compass() -> void:
	var size := compass_canvas.size
	var cx := size.x * 0.5
	var cy := size.y * 0.5
	var px_per_deg := size.x / COMPASS_FOV_DEG
	var half_fov_rad := deg_to_rad(COMPASS_FOV_DEG * 0.5)
	var font := ThemeDB.fallback_font

	# Center reticle line
	compass_canvas.draw_line(Vector2(cx, 2.0), Vector2(cx, 10.0), Color(0.92, 0.95, 0.98, 0.85), 2.0)

	# Cardinal & intercardinal markers every 45 deg + minor ticks every 15 deg
	var cardinals := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", -135: "SW", -90: "W", -45: "NW"}
	for deg in range(-180, 180, 15):
		var marker_rad := deg_to_rad(float(deg))
		var diff := wrapf(marker_rad - _heading_rad, -PI, PI)
		if absf(diff) > half_fov_rad:
			continue
		var x := cx + rad_to_deg(diff) * px_per_deg
		var label_key := -180 if deg == -180 else deg
		if label_key == -180:
			label_key = 180
		if cardinals.has(label_key):
			var txt: String = cardinals[label_key]
			var is_main := txt.length() == 1
			var col := Color(0.95, 0.75, 0.32, 0.95) if txt == "N" else (Color(0.88, 0.92, 0.96, 0.9) if is_main else Color(0.58, 0.66, 0.75, 0.7))
			compass_canvas.draw_line(Vector2(x, size.y - 8.0), Vector2(x, size.y - 2.0), col, 1.5)
			var fsize := 12 if is_main else 10
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize).x
			compass_canvas.draw_string(font, Vector2(x - tw * 0.5, cy + 5.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
		else:
			compass_canvas.draw_line(Vector2(x, size.y - 5.0), Vector2(x, size.y - 2.0), Color(0.45, 0.52, 0.62, 0.45), 1.0)

	# Active objective bearing diamond on compass
	if _waypoint_active:
		var wp_diff := wrapf(_target_bearing_rad - _heading_rad, -PI, PI)
		var clamped_diff := clampf(wp_diff, -half_fov_rad, half_fov_rad)
		var wx := cx + rad_to_deg(clamped_diff) * px_per_deg
		var wy := 12.0
		var wp_col := Color(0.35, 0.88, 1.0, 1.0)
		var pts := PackedVector2Array([
			Vector2(wx, wy - 6.0),
			Vector2(wx + 6.0, wy),
			Vector2(wx, wy + 6.0),
			Vector2(wx - 6.0, wy)
		])
		compass_canvas.draw_colored_polygon(pts, wp_col)
		var dist_str := "%dm" % int(roundf(_target_distance_m))
		var dtw := font.get_string_size(dist_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		compass_canvas.draw_string(font, Vector2(clampf(wx - dtw * 0.5, 4.0, size.x - dtw - 4.0), size.y - 2.0), dist_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, wp_col)


func _on_draw_city_map() -> void:
	var size := map_canvas.size
	var side := minf(size.x, size.y) - 24.0
	var origin := Vector2((size.x - side) * 0.5, (size.y - side) * 0.5)
	var font := ThemeDB.fallback_font
	var block_px := side / 5.0 # 5x5 core chunks = 320m x 320m

	# Background map frame
	map_canvas.draw_rect(Rect2(origin, Vector2(side, side)), Color(0.05, 0.07, 0.10, 1.0), true)

	# 1. Draw 5x5 chunks colored by District + deterministic interior roads from NexusCityLayout
	for cz in range(-2, 3):
		for cx in range(-2, 3):
			var gx := cx + 2
			var gz := cz + 2
			var rect := Rect2(origin + Vector2(gx * block_px, gz * block_px), Vector2(block_px, block_px))
			var chunk := Vector2i(cx, cz)
			var dist_enum := Layout.get_district(chunk)
			var fill_col := _district_map_color(dist_enum)
			map_canvas.draw_rect(rect, fill_col, true)

			# Interior streets matching chunk geometry
			var road_type := Layout.get_chunk_road_type(chunk)
			var road_col := Color(0.24, 0.28, 0.34, 1.0)
			var road_w := block_px * 0.14
			if road_type == "road_ns" or road_type == "road_bazaar":
				var rx := rect.position.x + (block_px - road_w) * 0.5
				map_canvas.draw_rect(Rect2(rx, rect.position.y, road_w, block_px), road_col, true)
			elif road_type == "road_ew":
				var rz := rect.position.y + (block_px - road_w) * 0.5
				map_canvas.draw_rect(Rect2(rect.position.x, rz, block_px, road_w), road_col, true)

			# Outer avenue ring seams (present around all 64m blocks)
			map_canvas.draw_rect(rect, Color(0.32, 0.37, 0.44, 0.9), false, 3.0)

			# District / Landmark crisp label (multi-line safe)
			var short_lbl := _district_short_label(chunk, dist_enum)
			if not short_lbl.is_empty():
				var lcol := Color(0.42, 0.90, 1.0, 0.98) if dist_enum == Layout.District.NATIONAL_RESERVE else Color(0.78, 0.83, 0.90, 0.80)
				var lines := short_lbl.split("\n")
				for li in range(lines.size()):
					map_canvas.draw_string(font, rect.position + Vector2(5.0, 14.0 + li * 11.0), lines[li], HORIZONTAL_ALIGNMENT_LEFT, block_px - 8.0, 9, lcol)

	# 2. Highlight National Reserve physical compound footprint & Grand South Entrance
	var reserve_screen := _world_to_map(Layout.NATIONAL_RESERVE_ENTRANCE_POS, origin, side)
	var reserve_bldg_tl := _world_to_map(Vector3(-25.7, 0.0, -153.6), origin, side)
	var reserve_bldg_br := _world_to_map(Vector3(25.4, 0.0, -118.26), origin, side)
	map_canvas.draw_rect(Rect2(reserve_bldg_tl, reserve_bldg_br - reserve_bldg_tl), Color(0.24, 0.56, 0.68, 0.42), true)
	map_canvas.draw_rect(Rect2(reserve_bldg_tl, reserve_bldg_br - reserve_bldg_tl), Color(0.45, 0.92, 1.0, 0.95), false, 1.5)

	var res_pts := PackedVector2Array([
		reserve_screen + Vector2(0, -8),
		reserve_screen + Vector2(8, 0),
		reserve_screen + Vector2(0, 8),
		reserve_screen + Vector2(-8, 0),
	])
	map_canvas.draw_colored_polygon(res_pts, Color(0.35, 0.92, 1.0, 1.0))
	map_canvas.draw_string(font, reserve_screen + Vector2(10, 4), "RESERVE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.85, 0.42, 1.0))

	# 3. Draw Player position & heading chevron
	var player := _get_player()
	if player:
		var p_screen := _world_to_map(player.global_position, origin, side)
		# Dashed guide line to Reserve
		map_canvas.draw_dashed_line(p_screen, reserve_screen, Color(0.35, 0.85, 0.98, 0.45), 1.5, 5.0)

		# Rotated directional triangle (heading 0 = Up / -Z)
		var dir_vec := Vector2(sin(_heading_rad), -cos(_heading_rad))
		var right_vec := Vector2(-dir_vec.y, dir_vec.x)
		var tip := p_screen + dir_vec * 10.0
		var left := p_screen - dir_vec * 7.0 - right_vec * 6.5
		var right := p_screen - dir_vec * 7.0 + right_vec * 6.5
		map_canvas.draw_colored_polygon(PackedVector2Array([tip, right, left]), Color(0.98, 0.76, 0.25, 1.0))
		map_canvas.draw_polyline(PackedVector2Array([tip, right, left, tip]), Color(0.06, 0.08, 0.1, 1.0), 1.5)

	# 4. Compass rose cardinal tags on border
	map_canvas.draw_string(font, origin + Vector2(side * 0.5 - 4.0, -6.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.75, 0.32, 0.95))
	map_canvas.draw_string(font, origin + Vector2(side * 0.5 - 4.0, side + 15.0), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.65, 0.72, 0.8, 0.8))
	map_canvas.draw_string(font, origin + Vector2(-15.0, side * 0.5 + 4.0), "W", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.65, 0.72, 0.8, 0.8))
	map_canvas.draw_string(font, origin + Vector2(side + 6.0, side * 0.5 + 4.0), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.65, 0.72, 0.8, 0.8))


func _world_to_map(world_pos: Vector3, origin: Vector2, side: float) -> Vector2:
	var u := clampf((world_pos.x + MAP_WORLD_HALF) / (MAP_WORLD_HALF * 2.0), 0.0, 1.0)
	var v := clampf((world_pos.z + MAP_WORLD_HALF) / (MAP_WORLD_HALF * 2.0), 0.0, 1.0)
	return origin + Vector2(u * side, v * side)


func _district_map_color(d: int) -> Color:
	match d:
		Layout.District.NATIONAL_RESERVE:
			return Color(0.11, 0.22, 0.27, 1.0)
		Layout.District.HERO_COMMERCIAL:
			return Color(0.16, 0.20, 0.26, 1.0)
		Layout.District.COMMERCIAL:
			return Color(0.13, 0.17, 0.22, 1.0)
		Layout.District.MARKET:
			return Color(0.20, 0.16, 0.12, 1.0)
		Layout.District.CORPORATE:
			return Color(0.12, 0.15, 0.21, 1.0)
		Layout.District.RESIDENTIAL:
			return Color(0.16, 0.16, 0.18, 1.0)
		Layout.District.CIVIC_PARK:
			return Color(0.11, 0.19, 0.14, 1.0)
		Layout.District.CIVIC_TRANSIT, Layout.District.CIVIC_PLAZA:
			return Color(0.14, 0.18, 0.20, 1.0)
		_:
			return Color(0.10, 0.12, 0.15, 1.0)


func _district_short_label(chunk: Vector2i, d: int) -> String:
	match d:
		Layout.District.NATIONAL_RESERVE:
			return "NATIONAL\nRESERVE"
		Layout.District.HERO_COMMERCIAL:
			return "HERO ST"
		Layout.District.CIVIC_PARK:
			return "CENTRAL\nPARK"
		Layout.District.CIVIC_TRANSIT:
			return "TRANSIT\nHUB"
		Layout.District.CIVIC_PLAZA:
			return "CLOCKTOWER" if chunk == Vector2i(2, 1) else "CIVIC\nPLAZA"
		Layout.District.MARKET:
			return "BAZAAR" if chunk == Vector2i(1, 0) else ""
		Layout.District.CORPORATE:
			return "CORPORATE" if chunk == Vector2i(-1, 1) else ""
		Layout.District.RESIDENTIAL:
			return "SOCIETIES" if chunk == Vector2i(1, -1) else ""
		_:
			return ""


func get_navigation_telemetry() -> Dictionary:
	return {
		"heading_deg": rad_to_deg(_heading_rad),
		"target_bearing_deg": rad_to_deg(_target_bearing_rad),
		"distance_m": _target_distance_m,
		"waypoint_active": _waypoint_active,
		"waypoint_pos": _waypoint_pos,
		"is_map_open": is_map_open,
	}
