## BlackLedgerTerminal — Server Wing Black Ledger Objective Anchor
## Provides tangible interaction at BlackLedgerCoreMarker without finalizing the ending.
extends Interactable

const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")

var _inspected: bool = false


func _ready() -> void:
	super._ready()
	prompt_text = "Inspect Black Ledger Core"


func interact(by: Node) -> void:
	if by is Node3D and (by as Node3D).global_position.distance_to(global_position) > 3.2:
		return

	_inspected = true
	interacted.emit(by)

	var dbox = get_tree().root.find_child("DialogueBox", true, false) if is_inside_tree() and get_tree().root else null
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(
			"AARAV",
			"Black Ledger partition located — hardware encryption active. Decryption & extraction continue in Phase 2.",
			Color(0.35, 0.75, 0.95),
			4.2
		)

	var om = ObjectiveManagerScript.instance
	if om:
		om.set_objective("BLACK LEDGER CORE LOCATED // DECRYPTION MODULE PENDING (PHASE 2)")
