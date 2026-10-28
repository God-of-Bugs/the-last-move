extends CanvasLayer

const InvestigationManager = preload("res://scripts/investigation/investigation_manager.gd")

@onready var container: PanelContainer = $Container
@onready var header_label: Label = $Container/MarginContainer/VBoxContainer/HeaderLabel
@onready var title_label: Label = $Container/MarginContainer/VBoxContainer/TitleLabel
@onready var body_label: Label = $Container/MarginContainer/VBoxContainer/BodyLabel
@onready var hint_label: Label = $Container/MarginContainer/VBoxContainer/HintLabel

var current_tween: Tween = null
var notification_queue: Array[Dictionary] = []
var is_displaying := false


func _ready() -> void:
	container.modulate.a = 0.0
	container.visible = false
	if InvestigationManager.instance:
		InvestigationManager.instance.evidence_discovered.connect(_on_evidence_discovered)
		InvestigationManager.instance.all_evidence_collected.connect(_on_all_evidence_collected)


func _on_evidence_discovered(evidence: EvidenceData) -> void:
	var payload := {
		"header": "// EVIDENCE DISCOVERED",
		"title": evidence.display_name,
		"body": "\"" + evidence.discovery_text + "\"",
		"hint": "[ RECORDED IN CASE LOG — PRESS TAB ]",
		"accent": Color(0.92, 0.72, 0.28, 1.0) # subtle warm amber
	}
	notification_queue.append(payload)
	_process_queue()


func _on_all_evidence_collected() -> void:
	# Avoid showing stale evidence notice if player already confirmed Master Theory
	var dm_script = preload("res://scripts/investigation/deduction_manager.gd")
	if dm_script.instance and dm_script.instance.is_master_theory_complete():
		return

	var payload := {
		"header": "// EVIDENCE COMPLETE",
		"title": "All Primary Evidence Logged (5 / 5)",
		"body": "Forensic clues recorded. Open the Evidence Board to reconstruct the operation.",
		"hint": "[ PRESS B TO OPEN EVIDENCE BOARD ]",
		"accent": Color(0.35, 0.85, 0.65, 1.0) # subtle mint green
	}
	notification_queue.append(payload)
	_process_queue()


func clear_queue() -> void:
	notification_queue.clear()
	if current_tween and current_tween.is_valid():
		current_tween.kill()
	container.visible = false
	container.modulate.a = 0.0
	is_displaying = false


func _process_queue() -> void:
	if is_displaying or notification_queue.is_empty():
		return
	
	is_displaying = true
	var item: Dictionary = notification_queue.pop_front()
	
	header_label.text = item["header"]
	header_label.modulate = item["accent"]
	title_label.text = item["title"]
	body_label.text = item["body"]
	hint_label.text = item["hint"]
	
	container.visible = true
	container.modulate.a = 0.0
	
	if current_tween and current_tween.is_valid():
		current_tween.kill()
		
	current_tween = create_tween()
	# Fade in (0.3s)
	current_tween.tween_property(container, "modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Hold (3.5s)
	current_tween.tween_interval(3.5)
	# Fade out (0.5s)
	current_tween.tween_property(container, "modulate:a", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	current_tween.tween_callback(func():
		container.visible = false
		is_displaying = false
		_process_queue()
	)
