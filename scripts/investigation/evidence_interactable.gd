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

	# Verification guard: distance & line of sight check
	if by is Node3D:
		var dist := (by as Node3D).global_position.distance_to(global_position)
		if dist > 3.2:
			return
		if is_inside_tree() and get_world_3d():
			var space := get_world_3d().direct_space_state
			if space:
				var from_pos: Vector3 = (by as Node3D).global_position + Vector3(0.0, 1.2, 0.0)
				var to_pos: Vector3 = global_position
				var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
				if col:
					to_pos = col.global_position
				var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
				query.collision_mask = 1
				if by is CollisionObject3D:
					query.exclude = [(by as CollisionObject3D).get_rid()]
				var hit := space.intersect_ray(query)
				if not hit.is_empty():
					var hit_col: Object = hit.get("collider")
					var hit_pos: Vector3 = hit.get("position", Vector3.ZERO)
					var is_prop: bool = false
					if hit_col and (hit_col == self or hit_col.get_parent() == self or hit_col.get_parent() == get_parent()):
						is_prop = true
					if not is_prop and hit_pos.distance_to(to_pos) >= 0.35:
						return  # Obstructed by wall, abort

	# Look for InspectionModal in the scene
	if by and by.has_method("play_interaction_anim"):
		by.play_interaction_anim("examine")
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
	interacted.emit(by)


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
		var mf_script := preload("res://scripts/narrative/mission_flow.gd")
		if mf_script and mf_script.instance and mf_script.instance.has_method("play_ui_cue"):
			mf_script.instance.play_ui_cue("clue")
