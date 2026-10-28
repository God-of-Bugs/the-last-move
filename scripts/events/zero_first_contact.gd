extends Node3D

signal sequence_started()
signal blackout_triggered()
signal emergency_lighting_activated()
signal zero_message_displayed()
signal sequence_completed()
signal control_room_reached()

enum SequenceState {
	IDLE,
	ARMED_WAITING_FOR_CLOSE,
	PRE_EVENT_DELAY,
	DISTURBANCE,
	BLACKOUT,
	EMERGENCY,
	MESSAGE,
	COMPLETE
}

var current_state: SequenceState = SequenceState.IDLE
var has_triggered: bool = false
var control_room_logged: bool = false

var original_directional_energy: float = 1.0
var original_ambient_energy: float = 1.0

var dir_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var player: CharacterBody3D = null
var narrative_ui: CanvasLayer = null
var emergency_lights: Node3D = null
var monitor_label: Label3D = null
var control_trigger: Area3D = null

var sequence_tween: Tween = null


func _ready() -> void:
	_resolve_scene_nodes()
	_connect_signals()


func _resolve_scene_nodes() -> void:
	var root_playable := get_parent()
	if not root_playable:
		return

	player = root_playable.get_node_or_null("Player") as CharacterBody3D
	narrative_ui = root_playable.get_node_or_null("UI/NarrativeMessage") as CanvasLayer
	emergency_lights = root_playable.get_node_or_null("EmergencyLights") as Node3D
	control_trigger = root_playable.get_node_or_null("ControlRoomTrigger") as Area3D
	monitor_label = root_playable.get_node_or_null("ZeroMonitor/Label3D") as Label3D

	var env_node := root_playable.get_node_or_null("Environment")
	if env_node:
		dir_light = env_node.get_node_or_null("Lighting/DirectionalLight3D") as DirectionalLight3D
		world_env = env_node.get_node_or_null("Environment/WorldEnvironment") as WorldEnvironment

	if dir_light:
		original_directional_energy = dir_light.light_energy
	if world_env and world_env.environment:
		original_ambient_energy = world_env.environment.ambient_light_energy


func _connect_signals() -> void:
	var dm = preload("res://scripts/investigation/deduction_manager.gd").instance
	if dm:
		dm.master_deduction_completed.connect(_on_master_deduction_completed)
		dm.board_toggled.connect(_on_board_toggled)

	if control_trigger:
		control_trigger.body_entered.connect(_on_control_room_entered)


func _on_master_deduction_completed() -> void:
	if has_triggered:
		return

	# Check if EvidenceBoard is open
	var root_playable := get_parent()
	var eboard = root_playable.get_node_or_null("UI/EvidenceBoard") if root_playable else null
	if eboard and eboard.is_open:
		current_state = SequenceState.ARMED_WAITING_FOR_CLOSE
	else:
		_start_pre_event_delay()


func _on_board_toggled(is_open: bool) -> void:
	if current_state == SequenceState.ARMED_WAITING_FOR_CLOSE and not is_open:
		_start_pre_event_delay()


func _start_pre_event_delay() -> void:
	if has_triggered:
		return
	has_triggered = true
	current_state = SequenceState.PRE_EVENT_DELAY

	if sequence_tween and sequence_tween.is_valid():
		sequence_tween.kill()

	sequence_tween = create_tween()
	# Natural pause (1.5s) after returning to gameplay
	sequence_tween.tween_interval(1.5)
	sequence_tween.tween_callback(_execute_lighting_disturbance)


func _execute_lighting_disturbance() -> void:
	current_state = SequenceState.DISTURBANCE
	sequence_started.emit()

	# Clear any pending evidence notifications so they never collide with ZERO
	var root_playable := get_parent()
	var notif = root_playable.get_node_or_null("UI/EvidenceNotification") if root_playable else null
	if notif and notif.has_method("clear_queue"):
		notif.clear_queue()

	# Temporarily lock player control for clarity (target 3-5 seconds total)
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(false)

	if sequence_tween and sequence_tween.is_valid():
		sequence_tween.kill()

	sequence_tween = create_tween()

	if dir_light:
		# Dip 1 (0.15s)
		sequence_tween.tween_property(dir_light, "light_energy", 0.25, 0.15).set_trans(Tween.TRANS_QUAD)
		# Restore (0.15s)
		sequence_tween.tween_property(dir_light, "light_energy", 1.0, 0.15).set_trans(Tween.TRANS_QUAD)
		# Brief hold (0.35s)
		sequence_tween.tween_interval(0.35)
		# Dip 2 (0.2s)
		sequence_tween.tween_property(dir_light, "light_energy", 0.10, 0.2).set_trans(Tween.TRANS_QUAD)
		# Sputter restore (0.1s)
		sequence_tween.tween_property(dir_light, "light_energy", 0.40, 0.1).set_trans(Tween.TRANS_QUAD)
		# Final cutoff (0.1s)
		sequence_tween.tween_property(dir_light, "light_energy", 0.0, 0.1).set_trans(Tween.TRANS_QUAD)

	sequence_tween.tween_callback(_execute_blackout)


func _execute_blackout() -> void:
	current_state = SequenceState.BLACKOUT
	blackout_triggered.emit()

	if dir_light:
		dir_light.light_energy = 0.0

	if world_env and world_env.environment:
		world_env.environment.ambient_light_energy = 0.15

	if sequence_tween and sequence_tween.is_valid():
		sequence_tween.kill()

	sequence_tween = create_tween()
	# Tension hold in darkness (1.2s)
	sequence_tween.tween_interval(1.2)
	sequence_tween.tween_callback(_activate_emergency_lighting)


func _activate_emergency_lighting() -> void:
	current_state = SequenceState.EMERGENCY
	emergency_lighting_activated.emit()

	if emergency_lights:
		emergency_lights.visible = true

	# Activate in-world Control Room monitor
	if monitor_label:
		monitor_label.visible = true
		var mon_parent = monitor_label.get_parent()
		if mon_parent:
			var monitor_light = mon_parent.get_node_or_null("OmniLight3D") as OmniLight3D
			if monitor_light:
				monitor_light.visible = true

	if sequence_tween and sequence_tween.is_valid():
		sequence_tween.kill()

	sequence_tween = create_tween()
	# Beat before broadcast (0.6s)
	sequence_tween.tween_interval(0.6)
	sequence_tween.tween_callback(_show_narrative_message)


func _show_narrative_message() -> void:
	current_state = SequenceState.MESSAGE
	zero_message_displayed.emit()

	if narrative_ui and narrative_ui.has_method("display_zero_sequence"):
		narrative_ui.display_zero_sequence(_on_narrative_sequence_complete)
	else:
		_on_narrative_sequence_complete()


func _on_narrative_sequence_complete() -> void:
	current_state = SequenceState.COMPLETE

	# 1. Restore player locomotion and camera
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# 2. Update objective
	var om = preload("res://scripts/narrative/objective_manager.gd").instance
	if om:
		om.set_objective("INVESTIGATE THE CONTROL ROOM")

	sequence_completed.emit()


func _on_control_room_entered(body: Node3D) -> void:
	if body != player:
		return

	if current_state == SequenceState.COMPLETE and not control_room_logged:
		control_room_logged = true
		control_room_reached.emit()
		var om = preload("res://scripts/narrative/objective_manager.gd").instance
		if om:
			om.set_objective("CONTROL ROOM REACHED // INVESTIGATE THE TERMINAL")


func reset_state() -> void:
	current_state = SequenceState.IDLE
	has_triggered = false
	control_room_logged = false
	if dir_light:
		dir_light.light_energy = original_directional_energy
	if world_env and world_env.environment:
		world_env.environment.ambient_light_energy = original_ambient_energy
	if emergency_lights:
		emergency_lights.visible = false
	if monitor_label:
		monitor_label.visible = false
		var mon_parent = monitor_label.get_parent()
		if mon_parent:
			var monitor_light = mon_parent.get_node_or_null("OmniLight3D") as OmniLight3D
			if monitor_light:
				monitor_light.visible = false
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(true)
