## BlackLedgerTerminal — Server Wing Black Ledger Core Terminal
## Strictly gated behind Reserve investigation, Master Theory, Control Room Zero reveal,
## and Service Wing clearance; launches the cyber-forensics decryption puzzle and climax.
extends Interactable

signal decryption_completed(by: Node)

const InvestigationManagerScript := preload("res://scripts/investigation/investigation_manager.gd")
const DeductionManagerScript := preload("res://scripts/investigation/deduction_manager.gd")
const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")
const MissionFlowScript := preload("res://scripts/narrative/mission_flow.gd")
const BlackLedgerPuzzleScene := preload("res://scene/ui/black_ledger_puzzle.tscn")
const ClimaxControllerScene := preload("res://scene/narrative/ending_climax_controller.tscn")

var _inspected: bool = false
var _decrypted: bool = false
var _puzzle_ui: CanvasLayer = null
var _last_interactor: Node = null


func _ready() -> void:
	super._ready()
	prompt_text = "Access Black Ledger Core"


func get_missing_prerequisites() -> Array[String]:
	var missing: Array[String] = []
	var im = InvestigationManagerScript.instance
	var dm = DeductionManagerScript.instance

	if im == null or not im.is_investigation_complete():
		var cnt: int = im.get_collected_count() if im else 0
		var tot: int = im.get_total_count() if im else 5
		missing.append("Collect Reserve clues (%d/%d)" % [cnt, tot])

	if dm == null or not dm.is_master_theory_complete():
		missing.append("Form Master Theory on Evidence Board [B]")

	var reserve_root := _find_reserve_root()
	if reserve_root:
		var zfc := reserve_root.get_node_or_null("ZeroFirstContact")
		if zfc and not bool(zfc.get("control_room_logged")):
			missing.append("Reach Control Room & complete ZERO lockdown contact")

		var terminal := reserve_root.get_node_or_null("TerminalInteractable")
		if terminal and not bool(terminal.get("is_investigated")):
			missing.append("Inspect Control Room Security Archive terminal")

		var guard_mgr := reserve_root.get_node_or_null("GuardManager")
		var guard := reserve_root.get_node_or_null("Guard")
		var service_ok: bool = bool(terminal.get("service_access_logged")) if terminal else true
		var stealth_ok: bool = bool(guard_mgr.get("_stealth_complete")) if guard_mgr else true
		var in_alert: bool = false
		if guard and "current_state" in guard and "GuardState" in guard:
			in_alert = (guard.current_state == guard.GuardState.ALERT)

		if not stealth_ok and not service_ok:
			missing.append("Cross Control Room East door into Service Wing")
		elif in_alert:
			missing.append("Shake off active Security Pursuit before accessing Ledger")

	return missing


func are_prerequisites_met() -> bool:
	return get_missing_prerequisites().is_empty()


func interact(by: Node) -> void:
	if by is Node3D and (by as Node3D).global_position.distance_to(global_position) > 3.2:
		return

	var missing := get_missing_prerequisites()
	if not missing.is_empty():
		var dbox = get_tree().root.find_child("DialogueBox", true, false) if is_inside_tree() and get_tree().root else null
		if dbox and dbox.has_method("show_transient_line"):
			dbox.show_transient_line(
				"BLACK LEDGER LOCKED",
				"Encrypted Partition 01 blocked — %s." % missing[0],
				Color(0.95, 0.55, 0.25),
				4.2
			)
		return

	# If player navigated silently via South Server doorway after entering Service Access, finalize stealth section
	var reserve_root := _find_reserve_root()
	if reserve_root:
		var guard_mgr := reserve_root.get_node_or_null("GuardManager")
		if guard_mgr and not bool(guard_mgr.get("_stealth_complete")):
			if guard_mgr.has_method("_on_stealth_exit_entered"):
				guard_mgr._on_stealth_exit_entered(by)

	if _decrypted:
		_trigger_climax(by)
		return

	_inspected = true
	_last_interactor = by
	interacted.emit(by)

	var om = ObjectiveManagerScript.instance
	if om:
		om.set_objective("DECRYPT BLACK LEDGER PARTITION 01")

	var puzzle := _ensure_puzzle_ui()
	if puzzle:
		if not puzzle.puzzle_completed.is_connected(_on_puzzle_completed):
			puzzle.puzzle_completed.connect(_on_puzzle_completed)
		puzzle.open_puzzle(by)


func _on_puzzle_completed() -> void:
	if _decrypted:
		return
	_decrypted = true
	var mf = MissionFlowScript.instance
	if mf:
		mf.puzzle_solved = true
	prompt_text = "Confront ZERO at Black Ledger"

	var om = ObjectiveManagerScript.instance
	if om:
		om.set_objective("BLACK LEDGER EXPOSED // CONFRONT ZERO")

	decryption_completed.emit(_last_interactor)
	_trigger_climax(_last_interactor)


func _trigger_climax(by: Node) -> void:
	if not is_inside_tree() or not get_tree().root:
		return
	var climax := get_tree().root.find_child("EndingClimaxController", true, false)
	if not climax:
		climax = ClimaxControllerScene.instantiate()
		if climax:
			if get_tree().current_scene:
				get_tree().current_scene.add_child(climax)
			else:
				get_tree().root.add_child(climax)
	if climax and climax.has_method("start_climax"):
		climax.start_climax(by)


func _ensure_puzzle_ui() -> CanvasLayer:
	if _puzzle_ui and is_instance_valid(_puzzle_ui):
		return _puzzle_ui
	if is_inside_tree() and get_tree().root:
		var existing := get_tree().root.find_child("BlackLedgerPuzzle", true, false) as CanvasLayer
		if existing:
			_puzzle_ui = existing
			return _puzzle_ui
	var inst := BlackLedgerPuzzleScene.instantiate() as CanvasLayer
	if inst and is_inside_tree():
		var ui_parent := get_tree().current_scene.get_node_or_null("UI") if get_tree().current_scene else get_tree().current_scene
		if ui_parent:
			ui_parent.add_child(inst)
		else:
			get_tree().root.add_child(inst)
		_puzzle_ui = inst
	return _puzzle_ui


func _find_reserve_root() -> Node:
	var n: Node = self
	while n:
		if n.get_node_or_null("GuardManager") or n.get_node_or_null("ZeroFirstContact"):
			return n
		n = n.get_parent()
	return null
