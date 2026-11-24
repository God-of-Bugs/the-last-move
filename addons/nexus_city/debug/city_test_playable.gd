# city_test_playable.gd
# Standalone test coordinator for NEXUS CITY Phase 2 Visual Vertical Slice.
# Initializes the player, streaming manager, telemetry HUD, and dynamic Day/Night system.
# Supports interactive exploration or automated validation & screenshot capture via --smoke-test.
class_name CityTestPlayable
extends Node3D

const CityDayNight = preload("res://addons/nexus_city/lighting/city_day_night.gd")

@onready var streamer: CityStreamer = $CityStreamer
@onready var hud: CityTelemetryHUD = $CityTelemetryHUD
@onready var day_night: CityDayNight = $CityDayNight

var _is_smoke_test: bool = false
var _frame_count: int = 0
var _primary_output_dir: String = "C:/Users/mayan/.gemini/antigravity/brain/6dfedbdb-c813-4aea-b5a1-c0b6e7b773f4"
var _backup_output_dir: String = "C:/Users/mayan/OneDrive/Documents/the-last-move/scratch"

func _ready() -> void:
	print("[NexusCityTest] Starting Phase 2 Visual Vertical Slice Scene...")
	
	var args := OS.get_cmdline_args()
	for arg in args:
		if arg == "--smoke-test":
			_is_smoke_test = true
			print("[NexusCityTest] Automated smoke test mode ACTIVE.")
			break
	
	var player := get_tree().get_first_node_in_group("player")
	if player:
		print("[NexusCityTest] Player bound at: ", player.global_position)
	else:
		push_warning("[NexusCityTest] No node in group 'player' found at _ready().")

func _process(_delta: float) -> void:
	if not _is_smoke_test:
		return
	
	_frame_count += 1
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var pivot: Node3D = player.get_node_or_null("CameraPivot") as Node3D if player else null
	
	# -------------------------------------------------------------
	# 1. DAYTIME STREET-LEVEL VIEW (Frame 35)
	# -------------------------------------------------------------
	if _frame_count == 25:
		if day_night:
			day_night.set_phase(CityDayNight.Phase.DAY)
		if player:
			player.global_position = Vector3(44.0, 0.9, 48.0)
		if pivot:
			pivot.rotation = Vector3(-0.04, PI, 0.0)
			
	elif _frame_count == 35:
		_save_viewport_screenshot("nexus_city_day_street.png")
		print("[NexusCityTest] Captured Screenshot 1: Daytime street-level view")
		
	# -------------------------------------------------------------
	# 2. SUNSET VIEW (Frame 65)
	# -------------------------------------------------------------
	elif _frame_count == 55:
		if day_night:
			day_night.set_phase(CityDayNight.Phase.SUNSET)
		if player:
			player.global_position = Vector3(44.0, 0.9, 50.0)
		if pivot:
			pivot.rotation = Vector3(0.06, PI * 0.82, 0.0)
			
	elif _frame_count == 65:
		_save_viewport_screenshot("nexus_city_sunset.png")
		print("[NexusCityTest] Captured Screenshot 2: Sunset view")
		
	# -------------------------------------------------------------
	# 3. NIGHT-TIME STREET VIEW WITH STREETLIGHTS (Frame 95)
	# -------------------------------------------------------------
	elif _frame_count == 85:
		if day_night:
			day_night.set_phase(CityDayNight.Phase.NIGHT)
		if player:
			player.global_position = Vector3(44.0, 0.9, 50.0)
		if pivot:
			pivot.rotation = Vector3(-0.04, PI, 0.0)
			
	elif _frame_count == 95:
		_save_viewport_screenshot("nexus_city_night_street.png")
		print("[NexusCityTest] Captured Screenshot 3: Night-time street view with streetlights")
		
	# -------------------------------------------------------------
	# 4. WIDER SKYLINE VIEW (Frame 125)
	# -------------------------------------------------------------
	elif _frame_count == 115:
		if player:
			player.global_position = Vector3(56.0, 0.9, 40.0)
		if pivot:
			pivot.rotation = Vector3(0.38, -PI * 0.38, 0.0)
			
	elif _frame_count == 125:
		_save_viewport_screenshot("nexus_city_skyline.png")
		print("[NexusCityTest] Captured Screenshot 4: Wider skyline view")
		
	# -------------------------------------------------------------
	# 5. PLAYER TRAVERSAL ACROSS CHUNK BOUNDARY (Frame 155)
	# -------------------------------------------------------------
	elif _frame_count == 145:
		if player:
			player.global_position = Vector3(44.0, 0.9, 88.0)
		if pivot:
			pivot.rotation = Vector3(-0.04, PI, 0.0)
			
	elif _frame_count == 155:
		_save_viewport_screenshot("nexus_city_chunk_traversal.png")
		print("[NexusCityTest] Captured Screenshot 5: Chunk boundary traversal")
		
	# -------------------------------------------------------------
	# 6. DETAILED BUILDING FACADE & STOREFRONT (Frame 185)
	# -------------------------------------------------------------
	elif _frame_count == 175:
		if day_night:
			day_night.set_phase(CityDayNight.Phase.SUNSET)
		if player:
			# Stand on the sidewalk facing West directly at the Indian retail bazaar facade
			player.global_position = Vector3(43.5, 0.9, 68.0)
		if pivot:
			pivot.rotation = Vector3(0.08, PI * 0.50, 0.0) # Look West directly at storefront and balconies
			
	elif _frame_count == 185:
		_save_viewport_screenshot("nexus_city_facade_storefront.png")
		print("[NexusCityTest] Captured Screenshot 6: Detailed building facade and storefront")
		_log_performance_telemetry()
		
	# -------------------------------------------------------------
	# FINISH TEST
	# -------------------------------------------------------------
	elif _frame_count >= 195:
		print("[NexusCityTest] All 6 Phase 2 visual validation screenshots captured. Exiting.")
		get_tree().quit(0)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F12:
			_capture_manual_screenshot()

func _capture_manual_screenshot() -> void:
	var time_str := Time.get_datetime_string_from_system().replace(":", "-")
	_save_viewport_screenshot("manual_%s.png" % time_str)

func _save_viewport_screenshot(filename: String) -> void:
	var image := get_viewport().get_texture().get_image()
	if not image or image.is_empty():
		push_error("[NexusCityTest] Viewport image is null or empty.")
		return
		
	var primary_path := _primary_output_dir + "/" + filename
	var err1 := image.save_png(primary_path)
	if err1 == OK:
		print("[NexusCityTest] Saved: ", primary_path)
	else:
		push_error("[NexusCityTest] Failed saving to primary: " + str(err1))
		
	var backup_path := _backup_output_dir + "/" + filename
	var err2 := image.save_png(backup_path)
	if err2 == OK:
		print("[NexusCityTest] Backup saved: ", backup_path)

func _log_performance_telemetry() -> void:
	var fps: float = Engine.get_frames_per_second()
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var static_mem_mb: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var physics_bodies: int = int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	var tel: Dictionary = streamer.get_telemetry() if streamer else {}
	
	print("\n==========================================================")
	print("   NEXUS CITY PHASE 2 VISUAL SLICE RUNTIME TELEMETRY    ")
	print("==========================================================")
	print("FPS: %4.1f (Frame time: %4.2f ms)" % [fps, 1000.0 / maxf(fps, 1.0)])
	print("Draw Calls: %d" % draw_calls)
	print("Static Memory: %4.1f MB" % static_mem_mb)
	print("Active Physics Bodies: %d" % physics_bodies)
	print("Active Chunks: %d (Target: 9)" % tel.get("active_chunks", 0))
	print("Player Chunk: %s" % str(tel.get("player_chunk", Vector2i.ZERO)))
	print("Player Position: %s" % str(tel.get("player_pos", Vector3.ZERO)))
	print("Total Loaded / Unloaded: %d / %d" % [tel.get("total_loaded", 0), tel.get("total_unloaded", 0)])
	print("Active Colliders: %d" % tel.get("active_colliders", 0))
	print("Average Chunk Gen Time: %4.2f ms" % tel.get("avg_gen_time_ms", 0.0))
	print("==========================================================\n")
