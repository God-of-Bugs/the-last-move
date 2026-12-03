## BlackoutMissionController — Coordinates National Reserve objective & interior waypoint progression
## Bridges Exterior Entry -> Main Hall Investigation -> Vault Wing -> Evidence Board -> Control Room -> Service Wing -> Black Ledger
extends Node

const InvestigationManagerScript := preload("res://scripts/investigation/investigation_manager.gd")
const DeductionManagerScript := preload("res://scripts/investigation/deduction_manager.gd")
const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")

var _im = null
var _dm = null
var _om = null
var _ext_scanner: Node = null
var _vault_door: Node = null
var _card_reader: Node = null
var _prop_blackout: Node = null
var _zfc: Node = null
var _terminal: Node = null
var _service_trigger: Node = null
var _stealth_exit: Node = null
var _guard_mgr: Node = null
var _ledger_core: Node = null
var _ledger_interact: Node = null


func _ready() -> void:
	_im = InvestigationManagerScript.instance
	_dm = DeductionManagerScript.instance
	_om = ObjectiveManagerScript.instance

	resolve_scene_references()

	# Only initialize standalone entrance objective when blackout_playable.tscn is the root scene
	var root_playable := get_parent()
	var is_standalone := is_inside_tree() and get_tree().current_scene == root_playable
	if _om and is_standalone:
		if _om.get_current_objective().is_empty():
			_om.set_objective("NATIONAL RESERVE // VERIFY BIOMETRICS AT SOUTH ENTRANCE")
		if _ext_scanner is Node3D:
			_om.set_waypoint((_ext_scanner as Node3D).global_position + Vector3(0.0, 0.7, 0.0), "SOUTH ENTRANCE")


func resolve_scene_references() -> void:
	if _im == null:
		_im = InvestigationManagerScript.instance
	if _dm == null:
		_dm = DeductionManagerScript.instance
	if _om == null:
		_om = ObjectiveManagerScript.instance

	var root_playable := get_parent()
	if root_playable:
		_ext_scanner = root_playable.find_child("ExteriorBiometricReader", true, false)
		_vault_door = root_playable.find_child("VaultSecurityDoor", true, false)
		_card_reader = root_playable.find_child("CardReader", true, false)
		_prop_blackout = root_playable.find_child("Prop_Blackout11Seconds", true, false)
		_zfc = root_playable.get_node_or_null("ZeroFirstContact")
		_terminal = root_playable.get_node_or_null("TerminalInteractable")
		_service_trigger = root_playable.get_node_or_null("ServiceAccessTrigger")
		_stealth_exit = root_playable.get_node_or_null("StealthExitTrigger")
		_guard_mgr = root_playable.get_node_or_null("GuardManager")
		_ledger_core = root_playable.get_node_or_null("BlackLedgerCore")
		_ledger_interact = root_playable.find_child("BlackLedgerInteractable", true, false)

	if _ext_scanner and _ext_scanner.has_signal("access_granted") and not _ext_scanner.access_granted.is_connected(_on_exterior_access_granted):
		_ext_scanner.access_granted.connect(_on_exterior_access_granted)
	if _vault_door and _vault_door.has_signal("door_opened") and not _vault_door.door_opened.is_connected(_on_vault_door_opened):
		_vault_door.door_opened.connect(_on_vault_door_opened)
	if _zfc and _zfc.has_signal("sequence_completed") and not _zfc.sequence_completed.is_connected(_on_zero_sequence_completed):
		_zfc.sequence_completed.connect(_on_zero_sequence_completed)
	if _terminal and _terminal.has_signal("terminal_investigation_completed") and not _terminal.terminal_investigation_completed.is_connected(_on_terminal_completed):
		_terminal.terminal_investigation_completed.connect(_on_terminal_completed)
	if _terminal and _terminal.has_signal("service_access_reached") and not _terminal.service_access_reached.is_connected(_on_service_access_reached):
		_terminal.service_access_reached.connect(_on_service_access_reached)
	if _guard_mgr and _guard_mgr.has_signal("stealth_section_completed") and not _guard_mgr.stealth_section_completed.is_connected(_on_stealth_completed):
		_guard_mgr.stealth_section_completed.connect(_on_stealth_completed)
	if _ledger_interact and _ledger_interact.has_signal("interacted") and not _ledger_interact.interacted.is_connected(_on_black_ledger_inspected):
		_ledger_interact.interacted.connect(_on_black_ledger_inspected)

	if _im:
		if not _im.evidence_discovered.is_connected(_on_evidence_discovered):
			_im.evidence_discovered.connect(_on_evidence_discovered)
		if not _im.all_evidence_collected.is_connected(_on_all_evidence_collected):
			_im.all_evidence_collected.connect(_on_all_evidence_collected)


func _exit_tree() -> void:
	if _im:
		if _im.evidence_discovered.is_connected(_on_evidence_discovered):
			_im.evidence_discovered.disconnect(_on_evidence_discovered)
		if _im.all_evidence_collected.is_connected(_on_all_evidence_collected):
			_im.all_evidence_collected.disconnect(_on_all_evidence_collected)


func _on_exterior_access_granted() -> void:
	if not _om or not _im:
		return
	if _dm and _dm.is_master_theory_complete():
		return
	if _im.get_collected_count() == 0:
		_om.set_objective("INVESTIGATE MAIN HALL & SECURITY WING // CLUES (0 / %d)" % _im.get_total_count())
		_om.clear_waypoint()


func _on_vault_door_opened() -> void:
	if not _om or not _im:
		return
	if _dm and _dm.is_master_theory_complete():
		return
	if not _im.is_discovered("blackout_11_seconds"):
		_om.set_objective("INNER VAULT OPEN // INSPECT CRIME SCENE TERMINAL")
		if _prop_blackout is Node3D:
			_om.set_waypoint((_prop_blackout as Node3D).global_position + Vector3(0.0, 1.6, 0.0), "VAULT TERMINAL")


func _on_evidence_discovered(_evidence: EvidenceData) -> void:
	if not _om or not _im:
		return
	if _dm and _dm.is_master_theory_complete():
		return

	var count: int = _im.get_collected_count()
	var total: int = _im.get_total_count()
	if count >= total:
		return

	if _im.is_discovered("dead_identity") and not _im.is_discovered("blackout_11_seconds"):
		_om.set_objective("CLUES (%d / %d) // SCAN CREDENTIALS AT WEST VAULT AIRLOCK" % [count, total])
		if _card_reader is Node3D:
			_om.set_waypoint((_card_reader as Node3D).global_position + Vector3(0.0, 0.8, 0.0), "VAULT AIRLOCK")
	else:
		_om.set_objective("INVESTIGATE NATIONAL RESERVE // CLUES (%d / %d) [TAB]" % [count, total])


func _on_all_evidence_collected() -> void:
	if not _om:
		return
	if _dm and _dm.is_master_theory_complete():
		return
	_om.set_objective("ALL CLUES LOGGED // OPEN EVIDENCE BOARD [B]")
	_om.clear_waypoint()


func _on_zero_sequence_completed() -> void:
	if _om and _terminal is Node3D:
		_om.set_waypoint((_terminal as Node3D).global_position + Vector3(0.0, 0.8, 0.0), "SECURITY ARCHIVE")


func _on_terminal_completed() -> void:
	if _om and _service_trigger is Node3D:
		_om.set_waypoint((_service_trigger as Node3D).global_position + Vector3(0.0, 0.5, 0.0), "SERVICE SECTOR")


func _on_service_access_reached() -> void:
	if _om and _stealth_exit is Node3D:
		_om.set_waypoint((_stealth_exit as Node3D).global_position + Vector3(0.0, 0.5, 0.0), "SERVER WING ACCESS")


func _on_stealth_completed() -> void:
	if _om and _ledger_core is Node3D:
		_om.set_waypoint((_ledger_core as Node3D).global_position + Vector3(0.0, 2.1, 0.0), "BLACK LEDGER CORE")


func _on_black_ledger_inspected(_by: Node) -> void:
	if _om:
		_om.clear_waypoint()
