## GuardManager — Phase 8 Stealth Foundation
## Orchestrates guard state changes, checkpoint reset, stealth HUD updates,
## and the stealth_section_completed hook for Phase 9.
## Patch 6 (2026-11-29): caught resets go to the SERVICE ENTRY the
## player actually reached (not the Main Hall default 2.4 m from the
## patrol lane), the guard returns to the far waypoint with 6s grace,
## and the Black Ledger decryption escape routes through the exit.
extends Node3D

# Patch 3 (2026-11-29): wrong-theory cost hook. DeductionManager (Patch 1)
# emits wrong_theory_accepted when a costed pair is linked on the board;
# this manager turns cost "guard_detained" into a visible world effect.
# Same preload(...).instance pattern as blackout_mission_controller.gd.
const DeductionManagerScript := preload("res://scripts/investigation/deduction_manager.gd")

signal stealth_section_completed()
signal player_reset_to_checkpoint()

@export var checkpoint_reset_position: Vector3 = Vector3(0.0, 1.0, -4.5)

var _guard: CharacterBody3D = null
var _exterior_guard: CharacterBody3D = null
var _stealth_hud: CanvasLayer = null
var _player: CharacterBody3D = null
var _objective_manager = null

var _stealth_complete: bool = false
var _checkpoint_active: bool = false
var _checkpoint_reset_world_pos: Vector3 = Vector3.ZERO
# Patch 6: the service-entry reset point. The old reset always used
# the Main Hall default (0, 1, -4.5) — 2.4 m from the guard's patrol
# lane — so a caught player was re-detected at once. The service
# entry is recorded when the player actually reaches service access.
var _has_service_entry: bool = false
var _service_entry_pos: Vector3 = Vector3.ZERO
var _ledger_interact: Node = null
# Patch 3 state: true once the board's guard_detained cost has fired.
var _guard_detained: bool = false
# True only while the ExteriorGuard is hidden by this cost, so a mission
# reset can restore exactly what this cost took away — and nothing else.
var _exterior_guard_hidden_by_cost: bool = false


func _ready() -> void:
	_checkpoint_reset_world_pos = to_global(checkpoint_reset_position)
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
	# Patch 3: the friendly ExteriorGuard is the "night guard" Rana detains
	# on a guard-blame theory (see _set_exterior_guard_detained). The
	# service Guard is a different node and is never touched here.
	_exterior_guard = root_playable.get_node_or_null("ExteriorGuard") as CharacterBody3D
	# Patch 6: the ledger terminal, so the exit trigger can ask it
	# whether a decryption escape is running.
	_ledger_interact = root_playable.find_child("BlackLedgerInteractable", true, false)
	_stealth_hud = root_playable.get_node_or_null("UI/StealthHUD") as CanvasLayer
	if not _stealth_hud and is_inside_tree() and get_tree().current_scene:
		_stealth_hud = get_tree().current_scene.get_node_or_null("UI/StealthHUD") as CanvasLayer
	_objective_manager = preload("res://scripts/narrative/objective_manager.gd").instance

	if _guard and not _stealth_complete:
		_guard.visible = true


func _connect_signals() -> void:
	if _guard:
		_guard.detection_meter_changed.connect(_on_detection_meter_changed)
		_guard.player_detected.connect(_on_player_detected)
		if _guard.has_signal("player_caught"):
			_guard.player_caught.connect(_on_player_caught)
		_guard.player_lost.connect(_on_player_lost)
		_guard.guard_state_changed.connect(_on_guard_state_changed)
		if _guard.has_signal("player_greeted"):
			_guard.player_greeted.connect(_on_player_greeted)

	# Connect service_access_reached from ControlRoomTerminal
	var root_playable := get_parent()
	if root_playable:
		var terminal := root_playable.get_node_or_null("TerminalInteractable")
		if terminal and terminal.has_signal("service_access_reached"):
			terminal.service_access_reached.connect(_on_service_access_reached)

	# Checkpoint entry trigger
	var checkpoint_trigger := root_playable.get_node_or_null("StealthCheckpointTrigger") if root_playable else null
	if checkpoint_trigger:
		checkpoint_trigger.body_entered.connect(_on_checkpoint_trigger_entered)

	# Stealth exit trigger
	var exit_trigger := root_playable.get_node_or_null("StealthExitTrigger") if root_playable else null
	if exit_trigger:
		exit_trigger.body_entered.connect(_on_stealth_exit_entered)

	# Patch 3: wrong-theory costs from the evidence board.
	_connect_deduction_costs()


# ─── Patch 3: guard_detained cost ────────────────────────────────────────────

func _connect_deduction_costs() -> void:
	var dm = DeductionManagerScript.instance
	if dm == null:
		return
	if dm.has_signal("wrong_theory_accepted"):
		if not dm.wrong_theory_accepted.is_connected(_on_wrong_theory_accepted):
			dm.wrong_theory_accepted.connect(_on_wrong_theory_accepted)
	# Catch-up: the costed pair may already have been linked before this
	# manager connected (ready-order), or before service access. Re-read
	# the board state instead of trusting that the signal was observed.
	_apply_detained_cost_from_board(dm)


func _on_wrong_theory_accepted(_pair: Array, cost_id: String, _cost_text: String) -> void:
	if cost_id != "guard_detained":
		return
	_guard_detained = true
	_set_exterior_guard_detained(true)


func _apply_detained_cost_from_board(dm) -> void:
	if dm == null or not dm.has_method("get_wrong_theory_costs"):
		return
	var costs: Dictionary = dm.get_wrong_theory_costs()
	var tentative: Array = dm.get("tentative_connections")
	if tentative == null:
		return
	for pair in tentative:
		var key: String = "|".join(pair)
		if costs.has(key):
			var cost: Dictionary = costs[key]
			if str(cost.get("cost_id", "")) == "guard_detained":
				_guard_detained = true
				_set_exterior_guard_detained(true)
				return
	# No detained cost in the current board state — e.g. mission reset
	# cleared tentative_connections. Restore the guard if we hid him.
	if _guard_detained:
		_guard_detained = false
		_set_exterior_guard_detained(false)


func _set_exterior_guard_detained(detained: bool) -> void:
	if _exterior_guard == null or not is_instance_valid(_exterior_guard):
		return
	var area := _exterior_guard.get_node_or_null("InteractionArea") as Area3D
	if detained:
		# Rana detains the night guard: he is gone, so his greeting —
		# the one friendly warning in the level — can no longer fire.
		# Hiding is enough to stop it: guard.gd _can_see_player()
		# returns false when the guard is not visible in the tree.
		# The service Guard is untouched, and the ExteriorGuard is
		# never made hostile (Patch 2: he stays friendly).
		if _exterior_guard.visible:
			_exterior_guard.visible = false
			_exterior_guard_hidden_by_cost = true
		if area:
			area.set_deferred("monitoring", false)
	else:
		if _exterior_guard_hidden_by_cost:
			_exterior_guard.visible = true
			_exterior_guard_hidden_by_cost = false
		if area:
			area.set_deferred("monitoring", true)


func _show_detained_warning() -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	if not root:
		return
	var dbox = root.find_child("DialogueBox", true, false)
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(
			"AARAV",
			"\"Rana has detained the night guard. No one left to warn me in here.\"",
			Color(0.95, 0.45, 0.2),
			4.0
		)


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
	# Non-combat failure: guard reached player, freeze controls and reset after brief feedback
	if _player and _player.has_method("set_player_control_enabled"):
		_player.set_player_control_enabled(false)

	if _stealth_hud and _stealth_hud.has_method("show_detected"):
		_stealth_hud.show_detected()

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
	# Guard becomes active only after the player enters the service access area.
	if _guard:
		_guard.visible = true
		if _guard.has_method("reset_to_patrol"):
			_guard.reset_to_patrol()
	_checkpoint_active = true
	if _stealth_hud:
		_stealth_hud.visible = true
	if _objective_manager:
		_objective_manager.set_objective("NAVIGATE THE SERVICE ACCESS — AVOID DETECTION")
	# Patch 3: retry the board connection here (the wrong theory is
	# usually linked before service access) and, if the guard was
	# detained, say so at the moment it matters — entering the service
	# level without him.
	_connect_deduction_costs()
	if _guard_detained:
		_show_detained_warning()
	# Patch 6: the service entry becomes the caught-reset point from
	# here on — the player has actually reached it.
	if _player:
		_service_entry_pos = _player.global_position
		_has_service_entry = true


func _on_checkpoint_trigger_entered(body: Node3D) -> void:
	if body != _player:
		return
	# Patch 6: once the service entry is recorded, the hall trigger
	# must not drag the reset point back to the Main Hall.
	if _has_service_entry:
		return
	# Record checkpoint — on next reset, player returns here.
	_checkpoint_reset_world_pos = _player.global_position


func _on_stealth_exit_entered(body: Node3D) -> void:
	if body != _player:
		return
	# Patch 6: if the Black Ledger decryption is running, this exit
	# is the escape — the win. It must fire even though the player
	# already crossed this trigger once to reach the ledger, so
	# check it BEFORE the one-shot stealth-complete guard below.
	if _ledger_interact and _ledger_interact.has_method("is_decryption_active") and _ledger_interact.is_decryption_active():
		_ledger_interact.complete_escape()
		return
	if _stealth_complete:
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

	# Patch 6: reset to the service entry the player actually
	# reached — not the Main Hall default. The hall point sits
	# 2.4 m from the guard's patrol lane, which is what made the
	# old catch -> reset -> caught-again loop. Only fall back to
	# the hall point if the player never reached service access.
	var target_pos: Vector3 = _service_entry_pos if _has_service_entry else to_global(checkpoint_reset_position)
	_player.global_position = target_pos
	_player.velocity = Vector3.ZERO

	# Patch 6: the guard goes back to the FAR end of his patrol
	# (waypoint 0, -16) instead of resuming the chase from where
	# he caught you, and he cannot detect anyone for 6 seconds.
	if _guard and _guard.has_method("return_to_far_waypoint"):
		_guard.return_to_far_waypoint()
	elif _guard and _guard.has_method("reset_to_patrol"):
		_guard.reset_to_patrol()
	if _guard and _guard.has_method("set_detection_grace"):
		_guard.set_detection_grace(6.0)

	# Restore player control
	if _player.has_method("set_player_control_enabled"):
		_player.set_player_control_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if _stealth_hud and _stealth_hud.has_method("hide_detected"):
		_stealth_hud.hide_detected()

	_show_caught_reset_line()
	player_reset_to_checkpoint.emit()


func _show_caught_reset_line() -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	if not root:
		return
	var dbox = root.find_child("DialogueBox", true, false)
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(
			"AARAV",
			"\"Caught. Back to the service entry — the patrol lost me. Move quietly.\"",
			Color(0.35, 0.75, 0.95),
			3.5
		)
