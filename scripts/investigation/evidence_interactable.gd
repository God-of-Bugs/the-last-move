class_name EvidenceInteractable
extends Interactable

const InvestigationManager = preload("res://scripts/investigation/investigation_manager.gd")

@export var evidence_data: EvidenceData
@export var source_title: String = ""
@export var raw_log_lines: Array[String] = []
@export var interpretation_note: String = ""
@export var neutral_action_prompt: String = ""


func _ready() -> void:
	super._ready()
	_update_prompt()
	if InvestigationManager.instance:
		InvestigationManager.instance.evidence_discovered.connect(_on_evidence_discovered)


func _update_prompt() -> void:
	if not evidence_data:
		return

	var is_found := false
	if InvestigationManager.instance:
		is_found = InvestigationManager.instance.is_discovered(evidence_data.id)

	if is_found:
		prompt_text = "Examine Log (Logged)"
		inspect_text = "[Logged] " + evidence_data.display_name + ": " + evidence_data.discovery_text
	else:
		if not neutral_action_prompt.is_empty():
			prompt_text = neutral_action_prompt
		else:
			prompt_text = _get_default_neutral_prompt()
		inspect_text = evidence_data.display_name + ": " + evidence_data.discovery_text


func _get_default_neutral_prompt() -> String:
	if not evidence_data:
		return "Inspect"
	match evidence_data.id:
		"blackout_11_seconds":
			return "Inspect Power Log"
		"vault_alarm_missing":
			return "Check Vault Security"
		"cleaner_pattern":
			return "Review Surveillance Archive"
		"cleaner_absent":
			return "Check Robbery-Night Record"
		"dead_identity":
			return "Verify Personnel ID"
		_:
			return "Inspect Terminal"


func interact(by: Node) -> void:
	if not evidence_data:
		return

	# Look for InspectionModal in the scene
	var root := get_tree().current_scene
	var modal = root.get_node_or_null("UI/InspectionModal") if root else null

	if modal and modal.has_method("open_inspection"):
		var title: String = source_title if not source_title.is_empty() else _get_default_source_title()
		var lines: Array[String] = raw_log_lines if not raw_log_lines.is_empty() else _get_default_raw_lines()
		var interp: String = interpretation_note if not interpretation_note.is_empty() else _get_default_aarav_note()
		var player_node: CharacterBody3D = by as CharacterBody3D

		modal.open_inspection(title, lines, interp, evidence_data.id, evidence_data.display_name, player_node)
	else:
		# Direct fallback (e.g. headless tests)
		if InvestigationManager.instance:
			InvestigationManager.instance.discover_evidence(evidence_data.id)

	_update_prompt()
	super.interact(by)


func _get_default_aarav_note() -> String:
	match evidence_data.id:
		"blackout_11_seconds":
			return "Eleven seconds."
		"vault_alarm_missing":
			return "No alarm."
		"cleaner_pattern":
			return "Same time."
		"cleaner_absent":
			return "He wasn't here."
		"dead_identity":
			return "Dead for eight years."
		_:
			return ""


func _get_default_source_title() -> String:
	match evidence_data.id:
		"blackout_11_seconds":
			return "POWER EVENT LOG"
		"vault_alarm_missing":
			return "VAULT SECURITY"
		"cleaner_pattern":
			return "CORRIDOR B ARCHIVE"
		"cleaner_absent":
			return "ROBBERY NIGHT"
		"dead_identity":
			return "PERSONNEL RECORD"
		_:
			return "FACILITY LOG"


func _get_default_raw_lines() -> Array[String]:
	match evidence_data.id:
		"blackout_11_seconds":
			var lines: Array[String] = [
				"02:17:00 — GRID LOSS",
				"02:17:11 — GRID RESTORED"
			]
			return lines
		"vault_alarm_missing":
			var lines: Array[String] = [
				"BREACH EVENTS: 0",
				"ALARM EVENTS: 0"
			]
			return lines
		"cleaner_pattern":
			var lines: Array[String] = [
				"DAY 12 — 02:17",
				"DAY 26 — 02:17",
				"DAY 41 — 02:17",
				"DAY 63 — 02:17",
				"DAY 89 — 02:17"
			]
			return lines
		"cleaner_absent":
			var lines: Array[String] = [
				"02:17 — NO MATCHING CLEANER ENTRY"
			]
			return lines
		"dead_identity":
			var lines: Array[String] = [
				"STATUS — DECEASED",
				"DATE — 8 YEARS AGO"
			]
			return lines
		_:
			var lines: Array[String] = ["RAW LOG DATA RECORDED"]
			return lines


func _on_evidence_discovered(data: EvidenceData) -> void:
	if evidence_data and data.id == evidence_data.id:
		_update_prompt()
