extends Interactable

signal terminal_investigation_started()
signal terminal_investigation_completed()
signal service_access_reached()

const AUDIO_ARCHIVE := "res://assets/audio/prototype_voice/terminal_security_archive_TEMP.wav"
const AUDIO_AARAV_90_DAYS := "res://assets/audio/prototype_voice/aarav_ninety_days_TEMP.wav"
const AUDIO_AARAV_SAME_CORRIDOR := "res://assets/audio/prototype_voice/aarav_same_corridor_same_time_TEMP.wav"
const AUDIO_AARAV_WANTED_ME_TO := "res://assets/audio/prototype_voice/aarav_you_wanted_me_to_TEMP.wav"
const AUDIO_ZERO_PATTERN := "res://assets/audio/prototype_voice/zero_you_found_pattern_TEMP.wav"
const AUDIO_ZERO_KEEP_GOING := "res://assets/audio/prototype_voice/zero_keep_going_TEMP.wav"

var zfc_controller: Node = null
var player: CharacterBody3D = null
var monitor_label: Label3D = null
var service_trigger: Area3D = null

var is_investigated: bool = false
var service_access_logged: bool = false


func _ready() -> void:
	super._ready()
	prompt_text = "Access Security Archive"
	_resolve_references()


func resolve_scene_references() -> void:
	_resolve_references()


func _resolve_references() -> void:
	var root_playable := get_parent()
	if not root_playable:
		return

	zfc_controller = root_playable.get_node_or_null("ZeroFirstContact")
	player = root_playable.get_node_or_null("Player") as CharacterBody3D
	if not player and is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	monitor_label = root_playable.get_node_or_null("ZeroMonitor/Label3D") as Label3D
	service_trigger = root_playable.get_node_or_null("ServiceAccessTrigger") as Area3D

	if service_trigger and not service_trigger.body_entered.is_connected(_on_service_access_entered):
		service_trigger.body_entered.connect(_on_service_access_entered)


func _process(_delta: float) -> void:
	# Only available if ZERO First Contact is complete and Control Room was reached
	if is_investigated:
		prompt_text = ""
		return

	if zfc_controller and "current_state" in zfc_controller and "control_room_logged" in zfc_controller:
		# SequenceState.COMPLETE == 7
		if zfc_controller.current_state == 7 and zfc_controller.control_room_logged:
			prompt_text = "Access Security Archive"
		else:
			prompt_text = ""
	else:
		prompt_text = ""


func interact(by: Node) -> void:
	if is_investigated:
		return

	# Verification guard: must have completed ZERO First Contact and reached Control Room
	if zfc_controller and "current_state" in zfc_controller and "control_room_logged" in zfc_controller:
		if zfc_controller.current_state != 7 or not zfc_controller.control_room_logged:
			return
	else:
		return

	is_investigated = true
	prompt_text = ""
	if by and by.has_method("play_interaction_anim"):
		by.play_interaction_anim("terminal")
	terminal_investigation_started.emit()

	# Lock player control during the short discovery exchange
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(false)

	# Update monitor physical display
	if monitor_label:
		monitor_label.font_size = 26
		monitor_label.modulate = Color(0.25, 0.95, 0.55, 1.0)
		monitor_label.text = "[ SURVEILLANCE ARCHIVE // DEPT 04 ]\n[ ACCESSING INDEX... ]"

	var cutscene := get_tree().root.find_child("CutsceneController", true, false)
	var zm := get_parent().get_node_or_null("ZeroMonitor") as Node3D if get_parent() else null
	if cutscene and cutscene.has_method("play_look_shot") and zm and is_instance_valid(zm):
		var target := zm.global_position + Vector3(0.0, 0.6, 0.0)
		cutscene.play_look_shot("control_room_archive", target + Vector3(0.4, 0.1, 2.2), target + Vector3(-0.2, 0.0, 1.6), target, 2.4, true, Callable(), "CONTROL ROOM // 90-DAY ARCHIVE", false)

	# Build dialogue sequence
	var dm = preload("res://scripts/narrative/dialogue_manager.gd").instance
	var lines: Array = [
		{
			"speaker": "TERMINAL",
			"text": "ACCESSING SECURITY ARCHIVE — 90 DAY INDEX...",
			"color": Color(0.95, 0.68, 0.22, 1.0),
			"voice_stream": load(AUDIO_ARCHIVE) if ResourceLoader.exists(AUDIO_ARCHIVE) else null,
			"duration": 3.0
		},
		{
			"speaker": "TERMINAL",
			"text": "CORRIDOR B // 02:17:00 // RECURRING TIMESTAMP CONFIRMED",
			"color": Color(0.95, 0.68, 0.22, 1.0),
			"duration": 2.8
		},
		{
			"speaker": "AARAV",
			"text": "\"Ninety days...\"",
			"color": Color(0.35, 0.75, 0.95, 1.0),
			"voice_stream": load(AUDIO_AARAV_90_DAYS) if ResourceLoader.exists(AUDIO_AARAV_90_DAYS) else null,
			"duration": 2.2
		},
		{
			"speaker": "AARAV",
			"text": "\"Same corridor. Same time.\"",
			"color": Color(0.35, 0.75, 0.95, 1.0),
			"voice_stream": load(AUDIO_AARAV_SAME_CORRIDOR) if ResourceLoader.exists(AUDIO_AARAV_SAME_CORRIDOR) else null,
			"duration": 2.4
		},
		{
			"speaker": "ZERO",
			"text": "\"You found the pattern.\"",
			"color": Color(0.30, 0.95, 0.50, 1.0),
			"voice_stream": load(AUDIO_ZERO_PATTERN) if ResourceLoader.exists(AUDIO_ZERO_PATTERN) else null,
			"duration": 2.8
		},
		{
			"speaker": "AARAV",
			"text": "\"You wanted me to.\"",
			"color": Color(0.35, 0.75, 0.95, 1.0),
			"voice_stream": load(AUDIO_AARAV_WANTED_ME_TO) if ResourceLoader.exists(AUDIO_AARAV_WANTED_ME_TO) else null,
			"duration": 2.2
		},
		{
			"speaker": "ZERO",
			"text": "\"Keep going.\"",
			"color": Color(0.30, 0.95, 0.50, 1.0),
			"voice_stream": load(AUDIO_ZERO_KEEP_GOING) if ResourceLoader.exists(AUDIO_ZERO_KEEP_GOING) else null,
			"duration": 2.4
		}
	]

	# Update monitor physical display when archive details hit
	var monitor_timer := get_tree().create_timer(3.0)
	monitor_timer.timeout.connect(func():
		if monitor_label:
			monitor_label.font_size = 26
			monitor_label.modulate = Color(0.25, 0.95, 0.55, 1.0)
			monitor_label.text = "[ SURVEILLANCE ARCHIVE // DEPT 04 ]\n[ RECORD: 90-DAY ACCESS LOG ]\n[ SECTOR: CORRIDOR B ]\n[ TIMESTAMP: 02:17:00 IST ]\n[ STATUS: RECURRING ANOMALY MATCH ]"
	)

	if dm:
		dm.play_dialogue_sequence("control_room_terminal", lines, _on_dialogue_completed)
	else:
		_on_dialogue_completed()


func _on_dialogue_completed() -> void:
	var cutscene := get_tree().root.find_child("CutsceneController", true, false)
	if cutscene and cutscene.has_method("is_playing") and cutscene.is_playing():
		cutscene.skip_current_cutscene()
	if cutscene and cutscene.has_method("restore_player_camera_and_control"):
		cutscene.restore_player_camera_and_control()

	# 1. Restore player locomotion and camera
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# 2. Update narrative objective toward Phase 8 service access
	var om = preload("res://scripts/narrative/objective_manager.gd").instance
	if om:
		om.set_objective("PROCEED TO SERVICE ACCESS // ENTER LOADING SECTOR")

	terminal_investigation_completed.emit()


func _on_service_access_entered(body: Node3D) -> void:
	if body != player:
		return

	if is_investigated and not service_access_logged:
		service_access_logged = true
		service_access_reached.emit()
		var om = preload("res://scripts/narrative/objective_manager.gd").instance
		if om:
			om.set_objective("SERVICE SECTOR // OBSERVE GUARD PATROL")


func reset_state() -> void:
	is_investigated = false
	service_access_logged = false
	prompt_text = "Access Security Archive"
	if monitor_label:
		monitor_label.text = "0\n\nWELCOME, AARAV."
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(true)
