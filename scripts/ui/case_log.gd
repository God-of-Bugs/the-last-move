extends CanvasLayer

const InvestigationManager = preload("res://scripts/investigation/investigation_manager.gd")

@onready var modal_panel: PanelContainer = $Backdrop/ModalPanel
@onready var close_button: Button = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/Header/CloseButton
@onready var progress_label: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/Header/ProgressBadge/Margin/ProgressLabel
@onready var evidence_list_container: VBoxContainer = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/ContentSplit/LeftColumn/ScrollContainer/EvidenceList
@onready var empty_details_label: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/ContentSplit/RightColumn/EmptyDetailsLabel
@onready var details_vbox: VBoxContainer = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/ContentSplit/RightColumn/DetailsVBox
@onready var detail_title: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/ContentSplit/RightColumn/DetailsVBox/DetailTitle
@onready var detail_location: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/ContentSplit/RightColumn/DetailsVBox/DetailLocation
@onready var detail_findings: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/ContentSplit/RightColumn/DetailsVBox/FindingsCard/Margin/FindingsText
@onready var detail_significance: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/ContentSplit/RightColumn/DetailsVBox/SignificanceCard/Margin/SignificanceText

var is_open: bool = false
var selected_evidence_id: String = ""
var prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	close_button.pressed.connect(close_log)
	if InvestigationManager.instance:
		InvestigationManager.instance.evidence_discovered.connect(_on_evidence_discovered)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("case_log"):
		toggle_log()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed("evidence_board"):
		# Mutual exclusion: close CaseLog, allow EvidenceBoard to open
		close_log()
	elif is_open and event.is_action_pressed("ui_cancel"):
		close_log()
		get_viewport().set_input_as_handled()


func toggle_log() -> void:
	if is_open:
		close_log()
	else:
		open_log()


func open_log() -> void:
	if is_open:
		return
	var player = get_tree().get_first_node_in_group("player")
	if not _is_driving_vehicle():
		if player and "control_enabled" in player and not player.control_enabled:
			return
	elif _is_blocked_by_overlay_ui():
		return
		
	# Ensure EvidenceBoard and NavigationHUD map are closed if currently open
	var eboard = get_node_or_null("../EvidenceBoard")
	if eboard and eboard.is_open:
		eboard.close_board()
	var navhud = get_node_or_null("../NavigationHUD")
	if navhud and "is_map_open" in navhud and navhud.is_map_open:
		navhud.close_map()

	is_open = true
	prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	visible = true
	_refresh_ui()
	if InvestigationManager.instance:
		InvestigationManager.instance.case_log_toggled.emit(true)


func _is_driving_vehicle() -> bool:
	if not is_inside_tree():
		return false
	for v in get_tree().get_nodes_in_group("vehicle"):
		if is_instance_valid(v) and "is_occupied" in v and v.is_occupied:
			return true
	var cur := get_tree().current_scene
	var sedan := cur.get_node_or_null("DetectiveSedan") if cur else null
	return sedan != null and "is_occupied" in sedan and sedan.is_occupied


func _is_blocked_by_overlay_ui() -> bool:
	var root := get_tree().root if is_inside_tree() else null
	if not root:
		return false
	for node_name in ["TitleBriefingUI", "PauseMenu", "BlackLedgerPuzzle", "EndingChoiceUI", "EndingScreen", "CutsceneController", "InspectionModal"]:
		var n := root.find_child(node_name, true, false)
		if n and n.has_method("is_blocking_gameplay") and n.is_blocking_gameplay():
			return true
		if n and "is_open" in n and n.is_open:
			return true
		if n and "is_active" in n and n.is_active:
			return true
	var dm_script := preload("res://scripts/narrative/dialogue_manager.gd")
	if dm_script and dm_script.instance and dm_script.instance.has_method("is_dialogue_active") and dm_script.instance.is_dialogue_active():
		return true
	return false


func close_log() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	get_tree().paused = false
	Input.mouse_mode = prev_mouse_mode
	if InvestigationManager.instance:
		InvestigationManager.instance.case_log_toggled.emit(false)


func _on_evidence_discovered(_data: EvidenceData) -> void:
	if is_open:
		_refresh_ui()


func _refresh_ui() -> void:
	if not InvestigationManager.instance:
		return
	
	var total: int = InvestigationManager.instance.get_total_count()
	var collected: int = InvestigationManager.instance.get_collected_count()
	progress_label.text = "EVIDENCE: %d / %d" % [collected, total]
	if collected >= total and total > 0:
		progress_label.modulate = Color(0.35, 0.85, 0.65, 1.0)
	else:
		progress_label.modulate = Color(0.92, 0.72, 0.28, 1.0)
	
	# Clear existing list items
	for child in evidence_list_container.get_children():
		child.queue_free()
	
	var all_items: Array = InvestigationManager.instance.get_all_evidence()
	var first_found_id := ""
	
	for item in all_items:
		var is_found: bool = InvestigationManager.instance.is_discovered(item.id)
		if is_found and first_found_id.is_empty():
			first_found_id = item.id
			
		var item_btn := Button.new()
		item_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item_btn.custom_minimum_size = Vector2(0, 48)
		
		if is_found:
			item_btn.text = "  [✓] " + item.display_name
			item_btn.tooltip_text = item.location_name
			item_btn.disabled = false
			var btn_id: String = item.id
			item_btn.pressed.connect(func(): _select_evidence(btn_id))
		else:
			item_btn.text = "  [ ? ] UNKNOWN EVIDENCE"
			item_btn.disabled = true
			item_btn.modulate = Color(0.5, 0.55, 0.65, 0.6)
		
		evidence_list_container.add_child(item_btn)
	
	if selected_evidence_id.is_empty() or not InvestigationManager.instance.is_discovered(selected_evidence_id):
		selected_evidence_id = first_found_id
	
	_update_details_view()


func _select_evidence(id: String) -> void:
	selected_evidence_id = id
	_update_details_view()


func _update_details_view() -> void:
	if not InvestigationManager.instance or selected_evidence_id.is_empty() or not InvestigationManager.instance.is_discovered(selected_evidence_id):
		empty_details_label.visible = true
		details_vbox.visible = false
		return
	
	var data: EvidenceData = InvestigationManager.instance.get_evidence_data(selected_evidence_id)
	if not data:
		empty_details_label.visible = true
		details_vbox.visible = false
		return
	
	empty_details_label.visible = false
	details_vbox.visible = true
	
	detail_title.text = data.display_name
	detail_location.text = "LOCATION: " + data.location_name.to_upper()
	detail_findings.text = "\"" + data.discovery_text + "\""
	detail_significance.text = data.significance
