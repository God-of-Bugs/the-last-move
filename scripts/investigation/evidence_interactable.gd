class_name EvidenceInteractable
extends Interactable

const InvestigationManager = preload("res://scripts/investigation/investigation_manager.gd")

@export var evidence_data: EvidenceData
@export var prompt_uninspected := "Investigate"
@export var prompt_inspected := "Examine (Logged)"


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
		prompt_text = prompt_inspected + " " + evidence_data.display_name
		inspect_text = "[Logged] " + evidence_data.display_name + ": " + evidence_data.discovery_text
	else:
		prompt_text = prompt_uninspected + " " + evidence_data.display_name
		inspect_text = evidence_data.display_name + ": " + evidence_data.discovery_text


func interact(by: Node) -> void:
	if evidence_data and InvestigationManager.instance:
		InvestigationManager.instance.discover_evidence(evidence_data.id)
		_update_prompt()
	super.interact(by)


func _on_evidence_discovered(data: EvidenceData) -> void:
	if evidence_data and data.id == evidence_data.id:
		_update_prompt()
