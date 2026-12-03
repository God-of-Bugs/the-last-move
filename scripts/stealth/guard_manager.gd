## GuardManager — Phase 8 Stealth Foundation
## Orchestrates guard state changes, checkpoint reset, stealth HUD updates,
## and the stealth_section_completed hook for Phase 9.
extends Node3D

signal stealth_section_completed()
signal player_reset_to_checkpoint()

@export var checkpoint_reset_position: Vector3 = Vector3(0.0, 1.0, -4.5)

var _guard: CharacterBody3D = null
var _stealth_hud: CanvasLayer = null
var _player: CharacterBody3D = null
var _objective_manager = null

var _stealth_complete: bool = false
var _stealth_activated: bool = false
var _checkpoint_active: bool = false
var _checkpoint_reset_world_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	_checkpoint_reset_world_pos = to_global(checkpoint_reset_position)
	_resolve_references()
	_connect_signals()


func resolve_scene_references() -> void:
	_resolve_references()
	_connect_signals()


func _resolve_references() -> void:
	var root_playable := get_parent()
	if not root_playable:
		return

	_player = root_playable.get_node_or_null("Player") as CharacterBody3D
	if not _player and is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	_guard = root_playable.get_node_or_null("Guard") as CharacterBody3D
	_stealth_hud = root_playable.get_node_or_null("UI/StealthHUD") as CanvasLayer
	if not _stealth_hud and is_inside_tree() and get_tree().current_scene:
		_stealth_hud = get_tree().current_scene.get_node_or_null("UI/StealthHUD") as CanvasLayer
	_objective_manager = preload("res://scripts/narrative/objective_manager.gd").instance

	if _guard and not _stealth_complete and not _stealth_activated:
		_guard.visible = false
		if _guard.has_method("set_stealth_active"):
			_guard.set_stealth_active(false)


func _connect_signals() -> void:
	if _guard:
		if not _guard.detection_meter_changed.is_connected(_on_detection_meter_changed):
			_guard.detection_meter_changed.connect(_on_detection_meter_changed)
		if not _guard.player_detected.is_connected(_on_player_detected):
			_guard.player_detected.connect(_on_player_detected)
		if _guard.has_signal("player_caught") and not _guard.player_caught.is_connected(_on_player_caught):
			_guard.player_caught.connect(_on_player_caught)
		if not _guard.player_lost.is_connected(_on_player_lost):
			_guard.player_lost.connect(_on_player_lost)
		if not _guard.guard_state_changed.is_connected(_on_guard_state_changed):
			_guard.guard_state_changed.connect(_on_guard_state_changed)
		if _guard.has_signal("player_greeted") and not _guard.player_greeted.is_connected(_on_player_greeted):
			_guard.player_greeted.connect(_on_player_greeted)

	# Connect service_access_reached from ControlRoomTerminal
	var root_playable := get_parent()
	if root_playable:
		var terminal := root_playable.get_node_or_null("TerminalInteractable")
		if terminal and terminal.has_signal("service_access_reached") and not terminal.service_access_reached.is_connected(_on_service_access_reached):
			terminal.service_access_reached.connect(_on_service_access_reached)

	# Checkpoint entry trigger
	var checkpoint_trigger := root_playable.get_node_or_null("StealthCheckpointTrigger") if root_playable else null
	if checkpoint_trigger and not checkpoint_trigger.body_entered.is_connected(_on_checkpoint_trigger_entered):
		checkpoint_trigger.body_entered.connect(_on_checkpoint_trigger_entered)

	# Stealth exit trigger
	var exit_trigger := root_playable.get_node_or_null("StealthExitTrigger") if root_playable else null
	if exit_trigger and not exit_trigger.body_entered.is_connected(_on_stealth_exit_entered):
		exit_trigger.body_entered.connect(_on_stealth_exit_entered)


# ─── Signal Handlers ─────────────────────────────────────────────────────────

func _on_detection_meter_changed(value: float) -> void:
	if _stealth_hud and _stealth_hud.has_method("set_detection_value"):
		_stealth_hud.set_detection_value(value)


func _on_player_detected() -> void:
	if _stealth_complete or (_guard and _guard.get("is_investigation_friendly") == true):
		return
	# Alert state: show alert HUD feedback, but keep player movement enabled for pursuit/evasion
	if _stealth_hud and _stealth_hud.has_method("show_detected"):
		_stealth_hud.show_detected()


func _on_player_caught() -> void:
	if _stealth_complete or (_guard and _guard.get("is_investigation_friendly") == true):
		return
	var mf_script := preload("res://scripts/narrative/mission_flow.gd")
	if mf_script and mf_script.instance:
		mf_script.instance.stealth_caught_count += 1
	# Non-combat failure: guard reached player, freeze controls and reset after brief feedback
	if _player and _player.has_method("set_player_control_enabled"):
		_player.set_player_control_enabled(false)

	if _stealth_hud and _stealth_hud.has_method("show_detected"):
		_stealth_hud.show_detected()
	var dbox := _find_dialogue_box()
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line("SECURITY ALERT", "Intercepted in Service Wing. Resetting to perimeter checkpoint.", Color(0.95, 0.35, 0.25), 2.4)

	# 1.5s delay then reset to safe checkpoint
	var t := get_tree().create_timer(1.5)
	t.timeout.connect(_reset_player_to_checkpoint)


func _on_player_greeted(_greeting_text: String) -> void:
	pass


func _on_player_lost() -> void:
	if _stealth_hud and _stealth_hud.has_method("hide_detected"):
		_stealth_hud.hide_detected()


func _on_guard_state_changed(state_name: String) -> void:
	if _stealth_hud and _stealth_hud.has_method("set_guard_state_label"):
		_stealth_hud.set_guard_state_label(state_name)


func _on_service_access_reached() -> void:
	_stealth_activated = true
	# Guard becomes active only after the player enters the service access area.
	if _guard:
		_guard.visible = true
		if _guard.has_method("set_stealth_active"):
			_guard.set_stealth_active(true)
		if _guard.has_method("reset_to_patrol"):
			_guard.reset_to_patrol()
	_checkpoint_active = true
	if _stealth_hud:
		_stealth_hud.visible = true
	if _objective_manager:
		_objective_manager.set_objective("NAVIGATE THE SERVICE ACCESS — AVOID DETECTION")
	var dbox := _find_dialogue_box()
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line("STEALTH TIP", "Security guard patrolling ahead. Press [CTRL] or [C] to crouch behind racks and crates.", Color(0.45, 0.85, 0.95), 5.0)


func _find_dialogue_box() -> Node:
	if is_inside_tree() and get_tree().root:
		return get_tree().root.find_child("DialogueBox", true, false)
	return null


func _on_checkpoint_trigger_entered(body: Node3D) -> void:
	if body != _player:
		return
	# Record checkpoint — on next reset, player returns here.
	_checkpoint_reset_world_pos = _player.global_position


func _on_stealth_exit_entered(body: Node3D) -> void:
	if body != _player or _stealth_complete:
		return
	_stealth_complete = true

	if _stealth_hud and _stealth_hud.has_method("show_stealth_success"):
		_stealth_hud.show_stealth_success()

	# Objective update
	if _objective_manager:
		_objective_manager.set_objective("SERVICE ACCESS CLEAR — PROCEED TO SERVER WING")

	stealth_section_completed.emit()


# ─── Reset ───────────────────────────────────────────────────────────────────

func _reset_player_to_checkpoint() -> void:
	if not _player:
		return

	# Teleport player to checkpoint
	_player.global_position = _checkpoint_reset_world_pos
	_player.velocity = Vector3.ZERO

	# Reset guard
	if _guard and _guard.has_method("reset_to_patrol"):
		_guard.reset_to_patrol()

	# Restore player control
	if _player.has_method("set_player_control_enabled"):
		_player.set_player_control_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _stealth_hud and _stealth_hud.has_method("hide_detected"):
		_stealth_hud.hide_detected()

	player_reset_to_checkpoint.emit()
