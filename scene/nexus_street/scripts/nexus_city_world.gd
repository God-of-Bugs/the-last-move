# nexus_city_world.gd
# Main world coordinator for the expanded, connected, explorable NEXUS CITY.
# Manages compact HUD, district awareness, lighting synchronization, and automated multi-district verification.
extends Node3D

const LightingScript = preload("res://scene/nexus_street/scripts/street_lighting_controller.gd")
const Layout = preload("res://scene/nexus_street/scripts/nexus_city_layout.gd")
const MissionFlowScript = preload("res://scripts/narrative/mission_flow.gd")

@onready var lighting: Node = $StreetLightingController
@onready var streamer: Node3D = $NexusCityStreamer
@onready var hud_layer: CanvasLayer = get_node_or_null("HudLayer") as CanvasLayer
@onready var hud_label: Label = get_node_or_null("HudLayer/Panel/Label") as Label

var _is_smoke_test: bool = false
var _is_perf_check: bool = false
var _record_walk: bool = false
var _frame: int = 0
var _walk_frame: int = 0
var _hud_timer: float = 0.0

var _capture_dir := "user://city_captures"
var _artifact_dir := ""


func _ready() -> void:
	var all_args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for arg in all_args:
		if arg == "--smoke-test":
			_is_smoke_test = true
		elif arg == "--perf-check":
			_is_perf_check = true
		elif arg == "--record-walk":
			_record_walk = true
		elif arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
		elif arg.begins_with("--artifact-dir="):
			_artifact_dir = arg.trim_prefix("--artifact-dir=")

	if _is_smoke_test or _record_walk:
		DirAccess.make_dir_recursive_absolute(_capture_dir)

	# Keep developer diagnostics hidden in normal gameplay; toggle anytime with [F1]
	if hud_layer and not _is_smoke_test and not _is_perf_check:
		hud_layer.visible = false

	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player and (_is_smoke_test or _is_perf_check):
		player.control_enabled = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not _is_smoke_test and not _is_perf_check:
		var om_script := preload("res://scripts/narrative/objective_manager.gd")
		if om_script and om_script.instance:
			if om_script.instance.get_current_objective().is_empty():
				om_script.instance.set_objective("LOCATE THE NATIONAL RESERVE")
			om_script.instance.set_waypoint(Layout.NATIONAL_RESERVE_WAYPOINT_POS, "NATIONAL RESERVE")

		var mf = MissionFlowScript.instance
		var should_onboard: bool = (mf == null) or (not mf.city_onboarding_shown)
		if should_onboard:
			var title_ui := get_tree().root.find_child("TitleBriefingUI", true, false)
			var wait_for_title: bool = mf != null and mf.has_method("should_show_title_on_boot") and (mf.should_show_title_on_boot() if false else false)
			if title_ui and title_ui.has_signal("briefing_completed") and title_ui.has_method("is_blocking_gameplay"):
				# Defer check cleanly one frame in case TitleBriefingUI opens deferred on boot
				call_deferred("_schedule_onboarding_after_title", title_ui)
			else:
				if mf:
					mf.city_onboarding_shown = true
				call_deferred("_show_city_onboarding")


func _schedule_onboarding_after_title(title_ui: Node) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	var mf = MissionFlowScript.instance
	if title_ui and is_instance_valid(title_ui) and title_ui.is_blocking_gameplay():
		title_ui.briefing_completed.connect(func():
			if mf and not mf.city_onboarding_shown:
				mf.city_onboarding_shown = true
			_show_city_onboarding()
		, CONNECT_ONE_SHOT)
	else:
		if mf and not mf.city_onboarding_shown:
			mf.city_onboarding_shown = true
		_show_city_onboarding()


func _show_city_onboarding() -> void:
	if not is_inside_tree():
		return
	var t := get_tree().create_timer(0.8)
	t.timeout.connect(func():
		if not is_inside_tree():
			return
		var dbox := find_child("DialogueBox", true, false)
		if dbox and dbox.has_method("show_transient_line"):
			dbox.show_transient_line(
				"NAVIGATION",
				"Follow the waypoint to locate the National Reserve. Press M to open the city map.",
				Color(0.35, 0.75, 0.95),
				5.0
			)
	)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1 and hud_layer:
			hud_layer.visible = not hud_layer.visible


func _process(delta: float) -> void:
	_hud_timer += delta
	if _hud_timer >= 0.25 and hud_label and hud_layer and hud_layer.visible:
		_hud_timer = 0.0
		_update_hud()

	if _is_smoke_test:
		_run_smoke_sequence()
	elif _is_perf_check:
		_run_perf_check()


func _update_hud() -> void:
	var fps := Engine.get_frames_per_second()
	var ft_ms := 1000.0 / maxf(fps, 1.0)
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var mem_mb := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var preset_name: String = lighting.current_preset_name if lighting else "Day"
	var tel: Dictionary = streamer.get_telemetry() if streamer and streamer.has_method("get_telemetry") else {}
	var district: String = tel.get("district", "Nexus City")
	var chunk_c: Vector2i = tel.get("player_chunk", Vector2i.ZERO)
	var active_c: int = tel.get("active_chunks", 0)

	hud_label.text = (
		"NEXUS CITY  |  %s  [%s]\n" % [district, preset_name] +
		"FPS: %.0f (%.1f ms)  |  Draw Calls: %d  |  Mem: %.1f MB  |  Chunk %s (%d active)\n" % [
			fps, ft_ms, draws, mem_mb, str(chunk_c), active_c
		] +
		"[WASD] Move  [Shift] Sprint  [M] Map  [2/3/4] Time  [F1] HUD  [Esc] Mouse"
	)


func _warp_player(pos: Vector3, yaw: float, pitch: float = -0.02) -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var pivot := player.get_node_or_null("CameraPivot") as Node3D if player else null
	var model := player.get_node_or_null("Model") as Node3D if player else null
	if player:
		player.global_position = pos
		player.velocity = Vector3.ZERO
	if model:
		model.rotation.y = yaw
	if pivot:
		pivot.rotation = Vector3(pitch, yaw, 0.0)
	if streamer and streamer.has_method("force_update_streaming"):
		streamer.force_update_streaming(pos)


func _run_smoke_sequence() -> void:
	_frame += 1

	# 1. HERO STREET — DAYLIGHT
	if _frame == 20:
		if hud_layer: hud_layer.visible = true
		if lighting: lighting.apply_preset(LightingScript.Preset.DAY)
		_warp_player(Vector3(0.0, 0.9, 21.5), 0.0, -0.02)
	elif _frame == 35:
		_save_shot("nexus_city_world_hero_day.png")
		_log_metrics("Hero Commercial Spine - Day")

	# 2. HERO STREET — NIGHT NOIR
	elif _frame == 50:
		if hud_layer: hud_layer.visible = false
		if lighting: lighting.apply_preset(LightingScript.Preset.NIGHT)
		_warp_player(Vector3(-0.4, 0.9, 21.5), 0.0, -0.02)
	elif _frame == 65:
		_save_shot("nexus_city_world_hero_night.png")
		_log_metrics("Hero Commercial Spine - Night")

	# 3. CIVIC CENTRAL PARK — DAYLIGHT (Chunk -1, -1)
	elif _frame == 80:
		if hud_layer: hud_layer.visible = true
		if lighting: lighting.apply_preset(LightingScript.Preset.DAY)
		_warp_player(Vector3(-64.0, 1.15, -48.0), 0.15, -0.02)
	elif _frame == 95:
		_save_shot("nexus_city_world_park_day.png")
		_log_metrics("Civic Central Park - Day")

	# 4. MARKET DISTRICT BAZAAR — SUNSET (Chunk 1, 0)
	elif _frame == 110:
		if lighting: lighting.apply_preset(LightingScript.Preset.SUNSET)
		_warp_player(Vector3(64.0, 1.0, 16.0), 0.04, 0.03)
	elif _frame == 125:
		_save_shot("nexus_city_world_market_sunset.png")
		_log_metrics("Market Bazaar - Sunset")

	# 5. CORPORATE FINANCIAL DISTRICT — NIGHT (Chunk -1, 1)
	elif _frame == 140:
		if lighting: lighting.apply_preset(LightingScript.Preset.NIGHT)
		_warp_player(Vector3(-64.0, 0.9, 86.0), 0.08, 0.16)
	elif _frame == 155:
		_save_shot("nexus_city_world_corporate_night.png")
		_log_metrics("Corporate District - Night")

	# 6. RESIDENTIAL SOCIETIES — DAYLIGHT (Chunk 1, -1)
	elif _frame == 170:
		if lighting: lighting.apply_preset(LightingScript.Preset.DAY)
		_warp_player(Vector3(82.0, 0.9, -64.0), PI * 0.52, 0.05)
	elif _frame == 185:
		_save_shot("nexus_city_world_residential_day.png")
		_log_metrics("Residential District - Day")

	# 7. CIVIC CLOCKTOWER SQUARE & INTERSECTION — SUNSET (Chunk 2, 1)
	elif _frame == 200:
		if lighting: lighting.apply_preset(LightingScript.Preset.SUNSET)
		_warp_player(Vector3(122.0, 1.05, 42.0), PI * 0.86, 0.14)
	elif _frame == 215:
		_save_shot("nexus_city_world_clocktower_sunset.png")
		_log_metrics("Civic Clocktower Square - Sunset")

	# 8. CONTINUOUS MULTI-DISTRICT EXPLORATION WALK (Hero Street -> North Intersection -> Central Park)
	elif _record_walk and _frame >= 225 and _frame < 315:
		var t := float(_frame - 225) / 90.0
		if _frame == 225:
			if hud_layer: hud_layer.visible = true
			if lighting: lighting.apply_preset(LightingScript.Preset.SUNSET)
		var pos: Vector3
		var yaw: float
		if t < 0.55:
			# Walk North along Hero Street West Sidewalk across Z = -32 intersection!
			var st := t / 0.55
			pos = Vector3(-5.8, 1.05, lerpf(6.0, -40.0, st))
			yaw = 0.0
		else:
			# Turn West along Commercial North Cross-Street toward Central Park!
			var st := (t - 0.55) / 0.45
			pos = Vector3(lerpf(-5.8, -46.0, st), 1.05, -40.0)
			yaw = lerpf(0.0, PI * 0.48, clampf(st * 2.5, 0.0, 1.0))
		_warp_player(pos, yaw, 0.02)
		if _frame % 3 == 0:
			_walk_frame += 1
			var img := get_viewport().get_texture().get_image()
			if img and not img.is_empty():
				img.save_png("%s/city_walk_%03d.png" % [_capture_dir, _walk_frame])

	elif (_record_walk and _frame >= 320) or (not _record_walk and _frame >= 225):
		print("\n[NexusCityWorld] All district checks & traversal captures complete.")
		get_tree().quit(0)


func _run_perf_check() -> void:
	_frame += 1
	if _frame == 1:
		if lighting: lighting.apply_preset(LightingScript.Preset.DAY)
		_warp_player(Vector3(-5.8, 1.05, 16.0), -0.15, -0.04)
	elif _frame == 120:
		_log_metrics("Uninterrupted City Daylight (9 Chunks)")
		if lighting: lighting.apply_preset(LightingScript.Preset.NIGHT)
	elif _frame == 240:
		_log_metrics("Uninterrupted City Night Noir (9 Chunks)")
		get_tree().quit(0)


func _save_shot(filename: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if not img or img.is_empty():
		return
	if not _artifact_dir.is_empty():
		img.save_png(_artifact_dir.path_join(filename))
	img.save_png(_capture_dir.path_join(filename))
	print("[NexusCityWorld] Saved: ", filename)


func _log_metrics(label: String) -> void:
	var fps := Engine.get_frames_per_second()
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var mem := float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var tel: Dictionary = streamer.get_telemetry() if streamer and streamer.has_method("get_telemetry") else {}
	print("[CityMetrics | %s] FPS: %.1f | Draws: %d | Mem: %.1f MB | Chunks: %d | Pos: %s" % [
		label, fps, draws, mem, tel.get("active_chunks", 0), str(tel.get("player_pos", Vector3.ZERO))
	])
