extends CanvasLayer

const InvestigationManagerScript = preload("res://scripts/investigation/investigation_manager.gd")
const DeductionManagerScript = preload("res://scripts/investigation/deduction_manager.gd")
const EvidenceData = preload("res://scripts/investigation/evidence_data.gd")
const DeductionData = preload("res://scripts/investigation/deduction_data.gd")

@onready var modal_panel: PanelContainer = $Backdrop/ModalPanel
@onready var close_button: Button = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/Header/CloseButton
@onready var progress_label: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/Header/ProgressBadge/Margin/ProgressLabel
@onready var status_badge_label: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/Header/StatusBadge/Margin/StatusLabel
@onready var board_workspace: Control = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/Workspace
@onready var empty_board_label: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/Workspace/EmptyBoardLabel
@onready var connection_lines_layer: Control = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/Workspace/LinesLayer
@onready var cards_container: Control = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/Workspace/CardsContainer

@onready var feedback_panel: PanelContainer = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/FeedbackSection/FeedbackPanel
@onready var feedback_headline: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/FeedbackSection/FeedbackPanel/Margin/VBox/FeedbackHeadline
@onready var feedback_text: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/FeedbackSection/FeedbackPanel/Margin/VBox/FeedbackText
@onready var form_master_button: Button = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/FeedbackSection/MasterAction/FormMasterButton
@onready var master_theory_card: PanelContainer = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/FeedbackSection/MasterTheoryCard
@onready var master_theory_title: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/FeedbackSection/MasterTheoryCard/Margin/VBox/MasterTitle
@onready var master_theory_summary: Label = $Backdrop/ModalPanel/MarginContainer/VBoxContainer/FeedbackSection/MasterTheoryCard/Margin/VBox/MasterSummary

var is_open: bool = false
var selected_card_id: String = ""
var prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var card_controls: Dictionary = {} # id -> Button / PanelContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	close_button.pressed.connect(close_board)
	form_master_button.pressed.connect(_on_form_master_pressed)
	connection_lines_layer.draw.connect(_on_draw_lines)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("evidence_board"):
		toggle_board()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed("case_log"):
		# Mutual exclusion: Close board, allow CaseLog to receive event
		close_board()
	elif is_open and event.is_action_pressed("ui_cancel"):
		close_board()
		get_viewport().set_input_as_handled()


func toggle_board() -> void:
	if is_open:
		close_board()
	else:
		open_board()


func open_board() -> void:
	if is_open:
		return
	var player = get_tree().get_first_node_in_group("player")
	if not _is_driving_vehicle():
		if player and "control_enabled" in player and not player.control_enabled:
			return
	elif _is_blocked_by_overlay_ui():
		return

	# Ensure CaseLog and NavigationHUD map are closed if currently open
	var clog = get_node_or_null("../CaseLog")
	if clog and clog.is_open:
		clog.close_log()
	var navhud = get_node_or_null("../NavigationHUD")
	if navhud and "is_map_open" in navhud and navhud.is_map_open:
		navhud.close_map()

	is_open = true
	prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	visible = true
	selected_card_id = ""
	
	_show_initial_feedback()
	_refresh_board()
	
	var dm = DeductionManagerScript.instance
	if dm:
		dm.board_toggled.emit(true)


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


func close_board() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	selected_card_id = ""
	get_tree().paused = false
	Input.mouse_mode = prev_mouse_mode
	
	var dm = DeductionManagerScript.instance
	if dm:
		dm.board_toggled.emit(false)


func _show_initial_feedback() -> void:
	feedback_headline.text = "INVESTIGATIVE WORKSPACE"
	feedback_headline.modulate = Color(0.7, 0.8, 0.9)
	feedback_text.text = "Click an evidence card to select it, then click a second card to evaluate the connection."
	feedback_panel.visible = true


func _refresh_board() -> void:
	var im = InvestigationManagerScript.instance
	var dm = DeductionManagerScript.instance
	
	if not im or not dm:
		return

	# Update progress counts
	var solved_count: int = dm.get_solved_count()
	var total_deductions: int = dm.get_total_deductions_count()
	progress_label.text = "DEDUCTIONS: %d / %d" % [solved_count, total_deductions]

	# Update status badge
	if dm.is_master_theory_complete():
		status_badge_label.text = "CASE THEORY COMPLETE"
		status_badge_label.modulate = Color(0.3, 0.9, 0.4)
	elif dm.can_form_master_theory():
		status_badge_label.text = "MASTER THEORY AVAILABLE"
		status_badge_label.modulate = Color(1.0, 0.8, 0.2)
	else:
		status_badge_label.text = "INVESTIGATION ACTIVE"
		status_badge_label.modulate = Color(0.5, 0.7, 0.9)

	# Update Master Theory controls
	if dm.is_master_theory_complete():
		form_master_button.visible = false
		master_theory_card.visible = true
		master_theory_title.text = dm.MASTER_THEORY_TITLE
		master_theory_summary.text = dm.MASTER_THEORY_SUMMARY
	elif dm.can_form_master_theory():
		form_master_button.visible = true
		master_theory_card.visible = false
	else:
		form_master_button.visible = false
		master_theory_card.visible = false

	# Clean existing card controls
	for child in cards_container.get_children():
		cards_container.remove_child(child)
		child.queue_free()
	card_controls.clear()

	var collected_count: int = im.get_collected_count()
	if collected_count == 0:
		empty_board_label.visible = true
		connection_lines_layer.queue_redraw()
		return

	empty_board_label.visible = false

	# Populate cards for discovered evidence
	var all_ev: Array = im.get_all_evidence()
	for ev in all_ev:
		if im.is_discovered(ev.id):
			var card: Control = _create_evidence_card(ev)
			cards_container.add_child(card)
			card_controls[ev.id] = card
			card.position = ev.board_position

	connection_lines_layer.queue_redraw()


func _create_evidence_card(ev: EvidenceData) -> Control:
	var dm = DeductionManagerScript.instance
	var card_btn := Button.new()
	card_btn.custom_minimum_size = Vector2(260, 110)
	card_btn.size = Vector2(260, 110)
	card_btn.name = "Card_" + ev.id
	
	# Check if connected to any solved canonical deduction
	var is_in_solved: bool = false
	if dm:
		for pair in dm.solved_connections:
			if pair.has(ev.id):
				is_in_solved = true
				break

	var is_selected: bool = (selected_card_id == ev.id)

	# Build custom flat style box
	var style := StyleBoxFlat.new()
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10

	if is_selected:
		style.bg_color = Color(0.12, 0.18, 0.25, 0.95)
		style.border_color = Color(0.3, 0.85, 1.0, 1.0)
		style.border_width_left = 2
		style.border_width_right = 2
		style.border_width_top = 2
		style.border_width_bottom = 2
	elif is_in_solved:
		style.bg_color = Color(0.10, 0.12, 0.14, 0.92)
		style.border_color = Color(0.85, 0.65, 0.2, 0.9)
		style.border_width_left = 2
		style.border_width_right = 2
		style.border_width_top = 2
		style.border_width_bottom = 2
	else:
		style.bg_color = Color(0.08, 0.10, 0.13, 0.90)
		style.border_color = Color(0.25, 0.32, 0.40, 0.7)
		style.border_width_left = 1
		style.border_width_right = 1
		style.border_width_top = 1
		style.border_width_bottom = 1

	card_btn.add_theme_stylebox_override("normal", style)
	card_btn.add_theme_stylebox_override("hover", style)
	card_btn.add_theme_stylebox_override("pressed", style)
	card_btn.add_theme_stylebox_override("focus", style)

	# Content layout
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	card_btn.add_child(vbox)

	# Tag / Location
	var tag_label := Label.new()
	tag_label.text = "[ %s ]" % ev.location_name.to_upper()
	tag_label.add_theme_font_size_override("font_size", 10)
	tag_label.modulate = Color(0.85, 0.65, 0.2, 0.9) if is_in_solved else Color(0.3, 0.8, 0.9, 0.8)
	vbox.add_child(tag_label)

	# Title
	var title_label := Label.new()
	title_label.text = ev.display_name
	title_label.add_theme_font_size_override("font_size", 13)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title_label)

	# Observation
	var obs_label := Label.new()
	obs_label.text = "\"" + ev.discovery_text + "\""
	obs_label.add_theme_font_size_override("font_size", 10)
	obs_label.modulate = Color(0.75, 0.78, 0.82, 0.85)
	obs_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obs_label.max_lines_visible = 2
	vbox.add_child(obs_label)

	var clue_id: String = ev.id
	card_btn.pressed.connect(func(): _on_card_clicked(clue_id))

	return card_btn


func _on_card_clicked(clue_id: String) -> void:
	var im = InvestigationManagerScript.instance
	var dm = DeductionManagerScript.instance
	if not im or not dm:
		return

	var clicked_data: EvidenceData = im.get_evidence_data(clue_id)
	if not clicked_data:
		return

	# Case 1: No card selected yet -> select this one
	if selected_card_id.is_empty():
		selected_card_id = clue_id
		feedback_headline.text = "CLUE SELECTED"
		feedback_headline.modulate = Color(0.3, 0.85, 1.0)
		feedback_text.text = "Selected \"%s\". Select a second clue to evaluate their connection." % clicked_data.display_name
		_refresh_board()

	# Case 2: Clicked the same card -> deselect
	elif selected_card_id == clue_id:
		selected_card_id = ""
		feedback_headline.text = "SELECTION CLEARED"
		feedback_headline.modulate = Color(0.7, 0.8, 0.9)
		feedback_text.text = "Select two clues to evaluate a connection."
		_refresh_board()

	# Case 3: Clicked second card -> attempt connection
	else:
		var first_id: String = selected_card_id
		var second_id: String = clue_id
		selected_card_id = "" # reset selection

		var result: Dictionary = dm.evaluate_connection(first_id, second_id)
		var status: String = result.get("status", "")

		if status == "canonical_solved":
			feedback_headline.text = "DEDUCTION FORMED: " + str(result.get("title", ""))
			feedback_headline.modulate = Color(0.95, 0.8, 0.25)
			feedback_text.text = "\"" + str(result.get("message", "")) + "\""

		elif status == "already_solved":
			feedback_headline.text = "LINK ALREADY ESTABLISHED"
			feedback_headline.modulate = Color(0.85, 0.65, 0.2)
			feedback_text.text = str(result.get("message", ""))

		elif status == "tentative":
			feedback_headline.text = "TENTATIVE OBSERVATION"
			feedback_headline.modulate = Color(0.65, 0.72, 0.82)
			feedback_text.text = "\"" + str(result.get("message", "")) + "\""

		_refresh_board()


func _on_form_master_pressed() -> void:
	var dm = DeductionManagerScript.instance
	if not dm:
		return
	if dm.form_master_theory():
		feedback_headline.text = "MASTER THEORY FORMED"
		feedback_headline.modulate = Color(0.3, 0.95, 0.5)
		feedback_text.text = "All investigative threads converge. Detective Aarav has established the overarching motive."
		_refresh_board()


func _on_draw_lines() -> void:
	var dm = DeductionManagerScript.instance
	if not dm:
		return

	var solved_color := Color(0.90, 0.72, 0.22, 0.90)
	var line_width := 2.5

	for pair in dm.solved_connections:
		if pair.size() != 2:
			continue
		var id_a: String = pair[0]
		var id_b: String = pair[1]

		if not card_controls.has(id_a) or not card_controls.has(id_b):
			continue

		var c_a: Control = card_controls[id_a]
		var c_b: Control = card_controls[id_b]

		var p1: Vector2 = c_a.position + c_a.size * 0.5
		var p2: Vector2 = c_b.position + c_b.size * 0.5

		# Draw connecting line
		connection_lines_layer.draw_line(p1, p2, solved_color, line_width, true)

		# Draw anchor joint pins
		connection_lines_layer.draw_circle(p1, 4.0, Color(1.0, 0.85, 0.4))
		connection_lines_layer.draw_circle(p2, 4.0, Color(1.0, 0.85, 0.4))
