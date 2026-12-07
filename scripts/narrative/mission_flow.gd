## MissionFlow — Seamless world-to-mission transition and session continuity
## Connects Nexus City free exploration to the National Reserve investigation mission
## without duplicating players or bypassing existing mission setup.
extends Node

const SCENE_NEXUS_CITY := "res://scene/levels/nexus_city.tscn"
const SCENE_NATIONAL_RESERVE := "res://scene/levels/blackout_playable.tscn"
const SaveManagerScript := preload("res://scripts/persistence/save_manager.gd")

static var instance = null

var _applying_saved_settings: bool = false

var entered_from_city: bool = false
var city_onboarding_shown: bool = false
var _is_transitioning: bool = false

# Complete-game flow & ending/checkmate progression state
var has_started_game: bool = false
var force_title_on_reload: bool = false
var selected_ending: String = ""
var rana_dossier_discovered: bool = false
var stealth_caught_count: int = 0
var puzzle_solved: bool = false
var ending_reached: bool = false

# Live user preferences applied across scenes
var master_volume_db: float = 0.0
var mouse_sensitivity_scale: float = 1.0
var fullscreen_enabled: bool = false

var _overlay_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _title_box: CenterContainer = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _cue_player: AudioStreamPlayer = null
var _cue_cache: Dictionary = {}


func _init() -> void:
	instance = self


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_transition_overlay()
	_cue_player = AudioStreamPlayer.new()
	_cue_player.name = "UICuePlayer"
	_cue_player.bus = "Master"
	_cue_player.volume_db = -10.0
	add_child(_cue_player)
	apply_saved_settings()


func apply_saved_settings() -> void:
	var sm = SaveManagerScript.instance
	if sm and sm.auto_persist_settings and sm.has_method("load_settings"):
		var loaded: Dictionary = sm.load_settings()
		_applying_saved_settings = true
		set_audio_volume_db(float(loaded.get("master_volume_db", 0.0)))
		set_mouse_sensitivity_scale(float(loaded.get("mouse_sensitivity_scale", 1.0)))
		set_fullscreen_enabled(bool(loaded.get("fullscreen_enabled", false)))
		_applying_saved_settings = false
	else:
		_applying_saved_settings = true
		set_audio_volume_db(master_volume_db)
		set_mouse_sensitivity_scale(mouse_sensitivity_scale)
		set_fullscreen_enabled(fullscreen_enabled)
		_applying_saved_settings = false


func _persist_settings_if_ready() -> void:
	if _applying_saved_settings:
		return
	var sm = SaveManagerScript.instance
	if sm and sm.has_method("save_settings_if_enabled"):
		sm.save_settings_if_enabled({
			"master_volume_db": master_volume_db,
			"mouse_sensitivity_scale": mouse_sensitivity_scale,
			"fullscreen_enabled": fullscreen_enabled,
		})


func _build_transition_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "MissionTransitionOverlay"
	_overlay_layer.layer = 100
	add_child(_overlay_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.02, 0.03, 0.05, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_fade_rect)

	_title_box = CenterContainer.new()
	_title_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.modulate.a = 0.0
	_overlay_layer.add_child(_title_box)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	_title_box.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "NATIONAL RESERVE"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 38)
	_title_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 1.0))
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = "SOUTH PERIMETER CHECKPOINT // 02:17 AM"
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 15)
	_subtitle_label.add_theme_color_override("font_color", Color(0.45, 0.82, 0.96, 0.92))
	vbox.add_child(_subtitle_label)

	_overlay_layer.visible = false


func is_transitioning() -> bool:
	return _is_transitioning


func enter_national_reserve(player: Node = null) -> void:
	if _is_transitioning or not is_inside_tree():
		return
	_is_transitioning = true
	entered_from_city = true

	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(false)

	var dm_script := preload("res://scripts/narrative/dialogue_manager.gd")
	if dm_script and dm_script.instance and dm_script.instance.has_method("stop_dialogue"):
		dm_script.instance.stop_dialogue()

	if _overlay_layer:
		_overlay_layer.visible = true
		_fade_rect.color.a = 0.0
		_title_box.modulate.a = 0.0
		_title_label.text = "NATIONAL RESERVE"
		_subtitle_label.text = "SOUTH PERIMETER CHECKPOINT // 02:17 AM"

		var tw_out := create_tween()
		tw_out.tween_property(_fade_rect, "color:a", 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tw_out.parallel().tween_property(_title_box, "modulate:a", 1.0, 0.45).set_delay(0.15)
		await tw_out.finished

	_reset_mission_managers_for_reserve()

	var err := get_tree().change_scene_to_file(SCENE_NATIONAL_RESERVE)
	if err != OK:
		push_error("[MissionFlow] Failed to load National Reserve scene: %s (err=%d)" % [SCENE_NATIONAL_RESERVE, err])
		if _overlay_layer:
			_overlay_layer.visible = false
		if player and is_instance_valid(player) and player.has_method("set_player_control_enabled"):
			player.set_player_control_enabled(true)
		_is_transitioning = false
		return

	await get_tree().process_frame
	await get_tree().process_frame

	if _overlay_layer:
		var tw_in := create_tween()
		tw_in.tween_interval(0.55)
		tw_in.tween_property(_title_box, "modulate:a", 0.0, 0.35)
		tw_in.parallel().tween_property(_fade_rect, "color:a", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await tw_in.finished
		_overlay_layer.visible = false

	_is_transitioning = false


func _reset_mission_managers_for_reserve() -> void:
	var im_script := preload("res://scripts/investigation/investigation_manager.gd")
	if im_script and im_script.instance and im_script.instance.has_method("reset_state"):
		im_script.instance.reset_state()

	var dd_script := preload("res://scripts/investigation/deduction_manager.gd")
	if dd_script and dd_script.instance and dd_script.instance.has_method("reset_state"):
		dd_script.instance.reset_state()

	var om_script := preload("res://scripts/narrative/objective_manager.gd")
	if om_script and om_script.instance and om_script.instance.has_method("reset_state"):
		om_script.instance.reset_state()


func should_show_title_on_boot() -> bool:
	if force_title_on_reload:
		force_title_on_reload = false
		return true
	var all_args: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for arg in all_args:
		if arg == "--show-title":
			return true
		if arg == "--smoke-test" or arg == "--perf-check" or arg == "--script":
			return false
	if DisplayServer.get_name() == "headless":
		return false
	return not has_started_game


func set_audio_volume_db(db: float) -> void:
	master_volume_db = clampf(db, -30.0, 0.0)
	if AudioServer.bus_count > 0:
		AudioServer.set_bus_volume_db(0, master_volume_db)
		AudioServer.set_bus_mute(0, master_volume_db <= -29.5)
	_persist_settings_if_ready()


func set_mouse_sensitivity_scale(scale_val: float) -> void:
	mouse_sensitivity_scale = clampf(scale_val, 0.4, 2.0)
	_persist_settings_if_ready()


func get_effective_mouse_sens(base_sens: float) -> float:
	return base_sens * mouse_sensitivity_scale


func set_fullscreen_enabled(enabled: bool) -> void:
	fullscreen_enabled = enabled
	_persist_settings_if_ready()
	if DisplayServer.get_name() == "headless":
		return
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)


func is_checkmate_unlocked() -> bool:
	var im_script := preload("res://scripts/investigation/investigation_manager.gd")
	var dd_script := preload("res://scripts/investigation/deduction_manager.gd")
	var all_clues: bool = im_script != null and im_script.instance != null and im_script.instance.is_investigation_complete()
	var master_ok: bool = dd_script != null and dd_script.instance != null and dd_script.instance.is_master_theory_complete()
	return all_clues and master_ok and rana_dossier_discovered and puzzle_solved


func reset_full_case_state(_return_to_title: bool = false) -> void:
	entered_from_city = false
	city_onboarding_shown = false
	_is_transitioning = false
	selected_ending = ""
	rana_dossier_discovered = false
	stealth_caught_count = 0
	puzzle_solved = false
	ending_reached = false

	var dm_script := preload("res://scripts/narrative/dialogue_manager.gd")
	if dm_script and dm_script.instance and dm_script.instance.has_method("stop_dialogue"):
		dm_script.instance.stop_dialogue()

	_reset_mission_managers_for_reserve()


func restart_case(return_to_title: bool = false) -> void:
	reset_full_case_state(return_to_title)
	has_started_game = not return_to_title
	force_title_on_reload = return_to_title
	if _overlay_layer:
		_overlay_layer.visible = false
	if is_inside_tree():
		get_tree().paused = false
		get_tree().change_scene_to_file(SCENE_NEXUS_CITY)


func play_ui_cue(kind: String = "confirm") -> void:
	if DisplayServer.get_name() == "headless" or not _cue_player or not is_inside_tree():
		return
	var stream := _get_or_build_cue_stream(kind)
	if stream:
		_cue_player.stream = stream
		_cue_player.play()


func _get_or_build_cue_stream(kind: String) -> AudioStreamWAV:
	if _cue_cache.has(kind):
		return _cue_cache[kind] as AudioStreamWAV
	var freq := 520.0
	var dur := 0.14
	match kind:
		"error":
			freq = 195.0
			dur = 0.22
		"climax":
			freq = 280.0
			dur = 0.36
		"clue":
			freq = 640.0
			dur = 0.16
		"confirm":
			freq = 520.0
			dur = 0.14
	var mix_rate := 22050
	var sample_count := int(mix_rate * dur)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(mix_rate)
		var env := (1.0 - (t / dur)) * minf(t / 0.015, 1.0)
		var wave := sin(TAU * freq * t) * 0.6 + sin(TAU * (freq * 1.5) * t) * 0.25
		var s := clampi(int(wave * env * 12000.0), -32767, 32767)
		data[i * 2] = s & 0xFF
		data[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	_cue_cache[kind] = wav
	return wav
