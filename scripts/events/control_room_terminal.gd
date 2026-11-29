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

	if service_trigger:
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
	terminal_investigation_started.emit()

	# Lock player control during the short discovery exchange
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(false)

	# Update monitor physical display
	if monitor_label:
		monitor_label.font_size = 26
		monitor_label.modulate = Color(0.25, 0.95, 0.55, 1.0)
		monitor_label.text = "[ SURVEILLANCE ARCHIVE // DEPT 04 ]\n[ ACCESSING INDEX... ]"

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
			"voice_stream": null,
			"duration": 2.2
		},
		{
			"speaker": "AARAV",
			"text": "\"Same corridor. Same time.\"",
			"color": Color(0.35, 0.75, 0.95, 1.0),
			"voice_stream": null,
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
			"voice_stream": null,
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
	# Control-room finale (GDD v0.2 §6, LOCKED line): ZERO's cliffhanger
	# plays before the player is released into the service sector.
	var root_playable := get_parent()
	var nm = root_playable.get_node_or_null("UI/NarrativeMessage") if root_playable else null
	if nm and nm.has_method("display_zero_cliffhanger"):
		nm.display_zero_cliffhanger(_finish_terminal_sequence)
	else:
		_finish_terminal_sequence()


func _finish_terminal_sequence() -> void:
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
