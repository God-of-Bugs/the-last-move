## BlackLedgerTerminal — Server Wing Black Ledger Objective Anchor
## Patch 6 (2026-11-29): the ledger no longer ends Chapter 1 on one
## inspect. It is GATED on all 5 clues + the master theory, then starts
## a 60-second decryption; the player must escape to the
## StealthExitTrigger with the data. Only the escape shows the
## END OF PROTOTYPE card. (Patch 4/5: one inspect = instant card.
## Mayank was right — that felt bakwas.)
extends Interactable

const InvestigationManagerScript := preload("res://scripts/investigation/investigation_manager.gd")
const DeductionManagerScript := preload("res://scripts/investigation/deduction_manager.gd")
const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")

const DECRYPTION_DURATION: float = 60.0
const LOCKED_PROMPT := "LOCKED — pehle saare clues aur theory complete karo"
const ESCAPE_EXIT_POS := Vector3(28.0, 1.5, -16.5)

var _inspected: bool = false
var _card_shown: bool = false
var _player: Node = null
var _narrative_ui: CanvasLayer = null
var _guard: Node = null
var _exit_trigger: Node = null

var _decryption_active: bool = false
var _time_left: float = 0.0
var _last_shown_second: int = -1
var _prompt_check_timer: float = 0.0


func _ready() -> void:
	super._ready()
	prompt_text = "Inspect Black Ledger Core"
	_resolve_references()
	_update_prompt()


func _resolve_references() -> void:
	# This node lives under BlackLedgerCore, not under the scene root,
	# so resolve through the current scene (same pattern zero_first_contact
	# uses) instead of get_parent().
	if not is_inside_tree():
		return
	var scene := get_tree().current_scene
	if scene:
		_player = scene.get_node_or_null("Player")
		_narrative_ui = scene.get_node_or_null("UI/NarrativeMessage") as CanvasLayer
		_guard = scene.get_node_or_null("Guard")
		_exit_trigger = scene.get_node_or_null("StealthExitTrigger")
	if not _player:
		_player = get_tree().get_first_node_in_group("player")
	if not _narrative_ui:
		_narrative_ui = get_tree().root.find_child("NarrativeMessage", true, false) as CanvasLayer


func _process(delta: float) -> void:
	if _decryption_active:
		_time_left -= delta
		var whole := int(ceil(_time_left))
		if whole != _last_shown_second:
			_last_shown_second = whole
			_set_decryption_objective(whole)
		if _time_left <= 0.0:
			_on_decryption_failed()
		return
	if _card_shown:
		return
	# Keep the prompt honest while the gate state changes as the
	# player collects clues and forms the theory elsewhere.
	_prompt_check_timer -= delta
	if _prompt_check_timer <= 0.0:
		_prompt_check_timer = 0.5
		_update_prompt()


## Gate: all 5 primary clues logged AND the master theory formed.
## Optional evidence (0714) is never required.
func _gate_status() -> Dictionary:
	var im = InvestigationManagerScript.instance
	var dm = DeductionManagerScript.instance
	var clues_total: int = im.get_total_count() if im else 5
	var clues_got: int = im.get_collected_count() if im else 0
	var clues_ok: bool = im != null and im.is_investigation_complete()
	var theory_ok: bool = dm != null and dm.is_master_theory_complete()
	return {
		"ok": clues_ok and theory_ok,
		"clues_got": clues_got,
		"clues_total": clues_total,
		"theory_ok": theory_ok,
	}


func _update_prompt() -> void:
	if _decryption_active or _card_shown:
		prompt_text = ""
		return
	var gate: Dictionary = _gate_status()
	if bool(gate["ok"]):
		prompt_text = "Inspect Black Ledger Core"
	else:
		prompt_text = LOCKED_PROMPT


func interact(by: Node) -> void:
	# The card fires exactly once, on a successful escape — never
	# on a bare inspect.
	if _decryption_active or _card_shown:
		return
	if by is Node3D and (by as Node3D).global_position.distance_to(global_position) > 3.2:
		return

	var gate: Dictionary = _gate_status()
	if not bool(gate["ok"]):
		_show_locked(gate)
		return

	# Gated pass — start the 60-second decryption. The player keeps
	# control: they have to run for the exit with the data.
	_inspected = true
	prompt_text = ""
	interacted.emit(by)

	# The interactor is the player (player.gd calls interact(self));
	# prefer it over the _ready() lookup.
	if by and by.has_method("set_player_control_enabled"):
		_player = by

	_start_decryption()


func _show_locked(gate: Dictionary) -> void:
	prompt_text = LOCKED_PROMPT
	var dbox = get_tree().root.find_child("DialogueBox", true, false) if is_inside_tree() and get_tree().root else null
	if dbox == null or not dbox.has_method("show_transient_line"):
		return
	if int(gate["clues_got"]) < int(gate["clues_total"]):
		dbox.show_transient_line(
			"AARAV",
			"Locked. %d of %d clues logged — the Ledger won't open until the case is complete." % [int(gate["clues_got"]), int(gate["clues_total"])],
			Color(0.95, 0.45, 0.2),
			4.0
		)
	else:
		dbox.show_transient_line(
			"AARAV",
			"Locked. All clues logged — form the master theory on the evidence board [B] first.",
			Color(0.95, 0.45, 0.2),
			4.0
		)


func _start_decryption() -> void:
	_decryption_active = true
	_time_left = DECRYPTION_DURATION
	_last_shown_second = -1
	_set_decryption_objective(60)

	var dbox = get_tree().root.find_child("DialogueBox", true, false) if is_inside_tree() and get_tree().root else null
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(
			"AARAV",
			"Black Ledger partition located — decryption started. Sixty seconds to the exit.",
			Color(0.35, 0.75, 0.95),
			4.0
		)
		var taunt_timer := get_tree().create_timer(4.5)
		taunt_timer.timeout.connect(_show_zero_taunt)

	var exit_pos: Vector3 = ESCAPE_EXIT_POS
	if _exit_trigger is Node3D:
		exit_pos = (_exit_trigger as Node3D).global_position
	var om = ObjectiveManagerScript.instance
	if om:
		om.set_waypoint(exit_pos + Vector3(0.0, 0.5, 0.0), "EXIT — SERVER WING")

	# The guard patrols faster and detects slightly faster while
	# the decryption runs — pressure, not an instant catch.
	if _guard and _guard.has_method("set_alertness_boost"):
		_guard.set_alertness_boost(true)


func _show_zero_taunt() -> void:
	if not _decryption_active or not is_inside_tree():
		return
	var dbox = get_tree().root.find_child("DialogueBox", true, false)
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(
			"ZERO",
			"Sixty seconds, detective. Run.",
			Color(0.30, 0.95, 0.50),
			4.0
		)


func _set_decryption_objective(seconds: int) -> void:
	var om = ObjectiveManagerScript.instance
	if om:
		om.set_objective("DECRYPTION %ds // DATA LEKAR EXIT TAK PAHUNCHO" % seconds)


## GuardManager calls this when the player reaches the exit trigger
## while a decryption is running. That — and only that — ends Ch. 1.
func is_decryption_active() -> bool:
	return _decryption_active


func complete_escape() -> void:
	if not _decryption_active:
		return
	_decryption_active = false
	if _guard and _guard.has_method("set_alertness_boost"):
		_guard.set_alertness_boost(false)
	var om = ObjectiveManagerScript.instance
	if om:
		om.clear_waypoint()
	# Freeze the player for the ending card, like the old ending did.
	if _player and _player.has_method("set_player_control_enabled"):
		_player.set_player_control_enabled(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_prototype_card()


func _on_decryption_failed() -> void:
	_decryption_active = false
	_inspected = false
	if _guard and _guard.has_method("set_alertness_boost"):
		_guard.set_alertness_boost(false)
	if _guard and _guard.has_method("return_to_far_waypoint"):
		_guard.return_to_far_waypoint()
	var om = ObjectiveManagerScript.instance
	if om:
		om.set_objective("DECRYPTION FAILED — RETURN TO THE BLACK LEDGER CORE")
		om.clear_waypoint()
	var dbox = get_tree().root.find_child("DialogueBox", true, false) if is_inside_tree() and get_tree().root else null
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(
			"AARAV",
			"Decryption failed — the partition locked itself again. Back to the core.",
			Color(0.95, 0.45, 0.2),
			4.0
		)
	_update_prompt()


func _show_prototype_card() -> void:
	if not is_inside_tree() or _card_shown:
		return
	_card_shown = true
	if _narrative_ui and _narrative_ui.has_method("display_prototype_complete"):
		_narrative_ui.display_prototype_complete(_on_prototype_card_finished)
	else:
		# NarrativeMessage missing (or Patch 1's card not applied):
		# still finish cleanly — objective + control restore — instead
		# of leaving the player frozen.
		_on_prototype_card_finished()


func _on_prototype_card_finished() -> void:
	var om = ObjectiveManagerScript.instance
	if om:
		om.set_objective("PROTOTYPE COMPLETE // THANK YOU FOR PLAYING")
	# Patch 5: the card is no longer the end — show the end screen
	# (Restart Chapter 1 / Quit to Menu) instead of handing control
	# back immediately. Control stays frozen and the mouse stays
	# visible until the player picks R or Q on that screen.
	if _narrative_ui and _narrative_ui.has_method("display_prototype_end_options"):
		_narrative_ui.display_prototype_end_options()
		return
	# Fallback (older NarrativeMessage without the end screen):
	# restore control exactly as Patch 4 did.
	if _player and _player.has_method("set_player_control_enabled"):
		_player.set_player_control_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
