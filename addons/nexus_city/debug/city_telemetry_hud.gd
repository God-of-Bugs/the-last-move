# city_telemetry_hud.gd
# Real-time diagnostic HUD for NEXUS CITY procedural streaming.
# Monitors active chunks, player coordinates, frame time, draw calls, Jolt physics bodies, and Day/Night cycle.
class_name CityTelemetryHUD
extends CanvasLayer

const CityDayNight = preload("res://addons/nexus_city/lighting/city_day_night.gd")

@export var streamer: CityStreamer
var _label: Label
var _visible: bool = true

func _ready() -> void:
	layer = 100
	_build_ui()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F1:
			_visible = not _visible
			if _label:
				_label.visible = _visible

func _build_ui() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.offset_left = 16.0
	panel.offset_top = 16.0
	panel.offset_right = 420.0
	panel.offset_bottom = 320.0
	
	# Transparent dark noir theme styling
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.09, 0.88)
	style.border_color = Color(0.88, 0.74, 0.35, 0.85) # Amber noir border
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	panel.add_theme_stylebox_override("panel", style)
	
	_label = Label.new()
	_label.offset_left = 12.0
	_label.offset_top = 10.0
	_label.offset_right = 400.0
	_label.offset_bottom = 300.0
	_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90, 1.0))
	_label.add_theme_font_size_override("font_size", 12)
	
	panel.add_child(_label)
	add_child(panel)

func _process(_delta: float) -> void:
	if not _visible or not _label:
		return
	
	var fps: float = Engine.get_frames_per_second()
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var static_mem_mb: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	var physics_bodies: int = int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	
	var tel: Dictionary = {}
	if streamer:
		tel = streamer.get_telemetry()
	
	var p_pos: Vector3 = tel.get("player_pos", Vector3.ZERO)
	var p_chunk: Vector2i = tel.get("player_chunk", Vector2i.ZERO)
	var active_chunks: int = tel.get("active_chunks", 0)
	var total_loaded: int = tel.get("total_loaded", 0)
	var total_unloaded: int = tel.get("total_unloaded", 0)
	var active_colliders: int = tel.get("active_colliders", 0)
	var avg_gen_time: float = tel.get("avg_gen_time_ms", 0.0)
	
	var is_landmark: bool = false
	if streamer and streamer.config:
		is_landmark = streamer.config.is_chunk_landmark_reserved(p_chunk)
		
	var day_night := get_parent().get_node_or_null("CityDayNight") as CityDayNight
	var time_str: String = "22:00 [Night]"
	if day_night:
		var hours: int = int(day_night.time_of_day)
		var mins: int = int((day_night.time_of_day - float(hours)) * 60.0)
		time_str = "%02d:%02d [%s]" % [hours, mins, day_night.current_phase_name]
	
	var text: String = ""
	text += "=== NEXUS CITY | PHASE 2 VISUAL VERTICAL SLICE ===\n"
	text += "Renderer: GL Compatibility | Physics: Jolt\n"
	text += "Time of Day:  %s\n" % time_str
	text += "FPS: %4.1f | Frame: %4.2f ms\n" % [fps, 1000.0 / maxf(fps, 1.0)]
	text += "Draw Calls: %d | Memory: %4.1f MB\n" % [draw_calls, static_mem_mb]
	text += "--------------------------------------------------\n"
	text += "Player Pos:   (%5.1f, %4.1f, %5.1f)\n" % [p_pos.x, p_pos.y, p_pos.z]
	text += "Active Chunk: Chunk (%d, %d)\n" % [p_chunk.x, p_chunk.y]
	text += "Landmark:     %s\n" % ["PROTECTED (Exclusion Active)" if is_landmark else "Standard City Sector"]
	text += "Active Chunks: %d (Ring: 3x3 Grid)\n" % active_chunks
	text += "Loaded / Unloaded: %d / %d\n" % [total_loaded, total_unloaded]
	text += "Active Colliders: %d (Bodies: %d)\n" % [active_colliders, physics_bodies]
	text += "Avg Chunk Gen Time: %4.2f ms\n" % avg_gen_time
	text += "--------------------------------------------------\n"
	text += "[WASD] Walk | [Shift] Sprint | [F1] Toggle HUD\n"
	text += "[1] Dawn | [2] Day | [3] Sunset | [4] Night | [Space] Pause\n"
	
	_label.text = text
