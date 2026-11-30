extends CanvasLayer

signal puzzle_completed
signal puzzle_aborted

const MissionFlowScript := preload("res://scripts/narrative/mission_flow.gd")

var is_open: bool = false
var current_stage: int = 0 # 0 = Blackout Window, 1 = Vault & Dead-Man ID, 2 = Hash Sequence

var _selected_blackout_sec: String = ""
var _selected_sync_time: String = ""
var _selected_deadman_days: String = ""
var _selected_vault_status: String = ""
var _selected_route_order: Array[String] = []

var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _player_ref: Node = null

var _root: Control = null
var _stage_title_lbl: Label = null
var _stage_progress_lbl: Label = null
var _prompt_lbl: Label = null
var _feedback_lbl: Label = null
var _hint_lbl: Label = null

var _stage_containers: Array[Control] = []
var _layer1_sec_btns: Dictionary = {}
var _layer1_time_btns: Dictionary = {}
var _layer2_days_btns: Dictionary = {}
var _layer2_vault_btns: Dictionary = {}
var _layer3_node_btns: Dictionary = {}
var _layer3_order_lbl: Label = null


func _ready() -> void:
	layer = 38
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		abort_puzzle()
		get_viewport().set_input_as_handled()


func is_blocking_gameplay() -> bool:
	return is_open


func open_puzzle(by_player: Node = null) -> void:
	if is_open or not is_inside_tree():
		return
	is_open = true
	_player_ref = by_player
	if _player_ref == null:
		_player_ref = get_tree().get_first_node_in_group("player")
	if _player_ref and _player_ref.has_method("set_player_control_enabled"):
		_player_ref.set_player_control_enabled(false)

	_prev_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true

	reset_puzzle_state()


func reset_puzzle_state() -> void:
	current_stage = 0
	_selected_blackout_sec = ""
	_selected_sync_time = ""
	_selected_deadman_days = ""
	_selected_vault_status = ""
	_selected_route_order.clear()
	_refresh_all_button_states()
	_show_stage(0)
	_set_feedback("Authenticate three forensic parameters pulled from Reserve logs.", Color(0.45, 0.85, 0.95))


func abort_puzzle() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	if _player_ref and is_instance_valid(_player_ref) and _player_ref.has_method("set_player_control_enabled"):
		_player_ref.set_player_control_enabled(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	puzzle_aborted.emit()


func submit_current_stage() -> bool:
	match current_stage:
		0:
			if _selected_blackout_sec.is_empty() or _selected_sync_time.is_empty():
				_set_feedback("Select both blackout duration and sync timestamp before decrypting.", Color(0.95, 0.72, 0.24))
				return false
			if _selected_blackout_sec == "11 sec" and _selected_sync_time == "02:17 AM":
				_set_feedback("LAYER 1 VERIFIED // Blackout signature 11s @ 02:17 accepted.", Color(0.32, 0.92, 0.56))
				_show_stage(1)
				return true
			_set_feedback("PARITY ERROR // Check Case Log [TAB]: outage duration & nightly cleaner log time.", Color(0.95, 0.3, 0.25))
			return false
		1:
			if _selected_deadman_days.is_empty() or _selected_vault_status.is_empty():
				_set_feedback("Select both identity retention period and physical vault state.", Color(0.95, 0.72, 0.24))
				return false
			if _selected_deadman_days == "90 Days" and _selected_vault_status == "Door Never Opened / 0 Alarms":
				_set_feedback("LAYER 2 VERIFIED // Ghost employee credential & sealed vault telemetry matched.", Color(0.32, 0.92, 0.56))
				_show_stage(2)
				return true
			_set_feedback("TELEMETRY MISMATCH // Review the dead-employee roster & vault door alarm logs.", Color(0.95, 0.3, 0.25))
			return false
		2:
			if _selected_route_order.size() < 3:
				_set_feedback("Select all 3 routing nodes in exact chronological execution order.", Color(0.95, 0.72, 0.24))
				return false
			if _selected_route_order == ["GRID_DROP_11S", "DEAD_ID_0217", "LEDGER_EXTRACT"]:
				_complete_decryption()
				return true
			_selected_route_order.clear()
			_refresh_all_button_states()
			_set_feedback("ROUTING SEQUENCE REJECTED // Execute grid blackout first, then 02:17 shell ID, then Ledger extract.", Color(0.95, 0.3, 0.25))
			return false
	return false


func select_layer1(sec_label: String, time_label: String) -> void:
	_selected_blackout_sec = sec_label
	_selected_sync_time = time_label
	_refresh_all_button_states()


func select_layer2(days_label: String, vault_label: String) -> void:
	_selected_deadman_days = days_label
	_selected_vault_status = vault_label
	_refresh_all_button_states()


func select_layer3_node(node_id: String) -> void:
	if node_id in _selected_route_order:
		return
	_selected_route_order.append(node_id)
	_refresh_all_button_states()


func _complete_decryption() -> void:
	is_open = false
	visible = false
	var mf = MissionFlowScript.instance
	if mf:
		mf.puzzle_solved = true
	if _player_ref and is_instance_valid(_player_ref) and _player_ref.has_method("set_player_control_enabled"):
		_player_ref.set_player_control_enabled(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	puzzle_completed.emit()


func _show_stage(idx: int) -> void:
	current_stage = clampi(idx, 0, 2)
	for i in range(_stage_containers.size()):
		_stage_containers[i].visible = (i == current_stage)
	_stage_progress_lbl.text = "DECRYPTION LAYER %d / 3" % (current_stage + 1)

	match current_stage:
		0:
			_stage_title_lbl.text = "LAYER 1 // POWER ANOMALY & SCHEDULE CIPHER"
			_prompt_lbl.text = "Match the exact Reserve power interruption window and nightly log timestamp to unlock partition headers."
			_hint_lbl.text = "Hint: Recall the blackout duration clue and the recurring cleaner entry hour."
		1:
			_stage_title_lbl.text = "LAYER 2 // CREDENTIAL & VAULT AUDIT FILTER"
			_prompt_lbl.text = "Confirm how long the maintenance employee ID remained active post-mortem, plus true vault status."
			_hint_lbl.text = "Hint: 90-day HR death discrepancy & untouched vault door telemetry."
		2:
			_stage_title_lbl.text = "LAYER 3 // EXTRACTION PIPELINE RECONSTRUCTION"
			_prompt_lbl.text = "Click all 3 execution nodes in chronological order to expose the Black Ledger destination payload."
			_hint_lbl.text = "Sequence: Grid Cut -> Shell Credential Injection -> Partition Extraction."


func _set_feedback(msg: String, col: Color) -> void:
	if _feedback_lbl:
		_feedback_lbl.text = msg
		_feedback_lbl.add_theme_color_override("font_color", col)
	var mf = MissionFlowScript.instance
	if mf and mf.has_method("play_ui_cue") and is_open:
		if col.r > 0.85 and col.g < 0.45:
			mf.play_ui_cue("error")
		elif col.g > 0.85 and col.r < 0.45:
			mf.play_ui_cue("confirm")


func _refresh_all_button_states() -> void:
	for k in _layer1_sec_btns:
		_style_chip(_layer1_sec_btns[k], k == _selected_blackout_sec)
	for k in _layer1_time_btns:
		_style_chip(_layer1_time_btns[k], k == _selected_sync_time)
	for k in _layer2_days_btns:
		_style_chip(_layer2_days_btns[k], k == _selected_deadman_days)
	for k in _layer2_vault_btns:
		_style_chip(_layer2_vault_btns[k], k == _selected_vault_status)
	for k in _layer3_node_btns:
		var idx := _selected_route_order.find(k)
		_style_chip(_layer3_node_btns[k], idx >= 0)
		var base_txt := ""
		match k:
			"GRID_DROP_11S":
				base_txt = "GRID_DROP_11S (Power Outage Injection)"
			"DEAD_ID_0217":
				base_txt = "DEAD_ID_0217 (90-Day Ghost Auth)"
			"LEDGER_EXTRACT":
				base_txt = "LEDGER_EXTRACT (Black Ledger Mirror)"
		_layer3_node_btns[k].text = ("[%d] " % (idx + 1) if idx >= 0 else "") + base_txt

	if _layer3_order_lbl:
		if _selected_route_order.is_empty():
			_layer3_order_lbl.text = "SEQUENCE: [ _ ]  ->  [ _ ]  ->  [ _ ]"
		else:
			_layer3_order_lbl.text = "SEQUENCE: " + "  ->  ".join(_selected_route_order)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.04, 0.07, 0.84)
	_root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.07, 0.11, 0.97)
	sb.border_color = Color(0.22, 0.88, 0.72, 0.82)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	var top_bar := HBoxContainer.new()
	col.add_child(top_bar)
	var header := Label.new()
	header.text = "BLACK LEDGER CORE // SERVER PARTITION 01"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", Color(0.25, 0.92, 0.74))
	top_bar.add_child(header)

	_stage_progress_lbl = Label.new()
	_stage_progress_lbl.add_theme_font_size_override("font_size", 13)
	_stage_progress_lbl.add_theme_color_override("font_color", Color(0.92, 0.72, 0.34))
	top_bar.add_child(_stage_progress_lbl)

	_stage_title_lbl = Label.new()
	_stage_title_lbl.add_theme_font_size_override("font_size", 22)
	_stage_title_lbl.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
	col.add_child(_stage_title_lbl)

	_prompt_lbl = Label.new()
	_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_lbl.add_theme_font_size_override("font_size", 14)
	_prompt_lbl.add_theme_color_override("font_color", Color(0.84, 0.9, 0.95))
	col.add_child(_prompt_lbl)

	col.add_child(HSeparator.new())

	# ── Stage 0 ─────────────────────────────────────────────────────────────
	var s0 := VBoxContainer.new()
	s0.add_theme_constant_override("separation", 10)
	col.add_child(s0)
	_stage_containers.append(s0)

	var l1a := Label.new()
	l1a.text = "1. RESERVE BLACKOUT DURATION:"
	l1a.add_theme_font_size_override("font_size", 12)
	s0.add_child(l1a)
	var r1a := HBoxContainer.new()
	r1a.add_theme_constant_override("separation", 10)
	s0.add_child(r1a)
	for opt in ["04 sec", "11 sec", "27 sec", "90 sec"]:
		var b := _make_btn(opt)
		b.pressed.connect(func():
			_selected_blackout_sec = opt
			_refresh_all_button_states()
		)
		r1a.add_child(b)
		_layer1_sec_btns[opt] = b

	var l1b := Label.new()
	l1b.text = "2. NIGHTLY OVERRIDE TIMESTAMP:"
	l1b.add_theme_font_size_override("font_size", 12)
	s0.add_child(l1b)
	var r1b := HBoxContainer.new()
	r1b.add_theme_constant_override("separation", 10)
	s0.add_child(r1b)
	for opt in ["01:40 AM", "02:17 AM", "03:05 AM", "04:12 AM"]:
		var b := _make_btn(opt)
		b.pressed.connect(func():
			_selected_sync_time = opt
			_refresh_all_button_states()
		)
		r1b.add_child(b)
		_layer1_time_btns[opt] = b

	# ── Stage 1 ─────────────────────────────────────────────────────────────
	var s1 := VBoxContainer.new()
	s1.add_theme_constant_override("separation", 10)
	col.add_child(s1)
	_stage_containers.append(s1)

	var l2a := Label.new()
	l2a.text = "1. POST-MORTEM CREDENTIAL WINDOW (DEAD EMPLOYEE RECORD):"
	l2a.add_theme_font_size_override("font_size", 12)
	s1.add_child(l2a)
	var r2a := HBoxContainer.new()
	r2a.add_theme_constant_override("separation", 10)
	s1.add_child(r2a)
	for opt in ["15 Days", "30 Days", "90 Days", "365 Days"]:
		var b := _make_btn(opt)
		b.pressed.connect(func():
			_selected_deadman_days = opt
			_refresh_all_button_states()
		)
		r2a.add_child(b)
		_layer2_days_btns[opt] = b

	var l2b := Label.new()
	l2b.text = "2. VERIFIED VAULT TELEMETRY DURING OUTAGE:"
	l2b.add_theme_font_size_override("font_size", 12)
	s1.add_child(l2b)
	var r2b := VBoxContainer.new()
	r2b.add_theme_constant_override("separation", 8)
	s1.add_child(r2b)
	for opt in ["Thermal Vault Cut / Alarm Active", "Door Never Opened / 0 Alarms", "External Vault Breach / C4 Signature"]:
		var b := _make_btn(opt)
		b.pressed.connect(func():
			_selected_vault_status = opt
			_refresh_all_button_states()
		)
		r2b.add_child(b)
		_layer2_vault_btns[opt] = b

	# ── Stage 2 ─────────────────────────────────────────────────────────────
	var s2 := VBoxContainer.new()
	s2.add_theme_constant_override("separation", 10)
	col.add_child(s2)
	_stage_containers.append(s2)

	_layer3_order_lbl = Label.new()
	_layer3_order_lbl.add_theme_font_size_override("font_size", 13)
	_layer3_order_lbl.add_theme_color_override("font_color", Color(0.45, 0.85, 0.95))
	s2.add_child(_layer3_order_lbl)

	# Deliberately shuffled UI display order vs execution sequence!
	for node_id in ["DEAD_ID_0217", "LEDGER_EXTRACT", "GRID_DROP_11S"]:
		var b := _make_btn(node_id)
		b.pressed.connect(func(): select_layer3_node(node_id))
		s2.add_child(b)
		_layer3_node_btns[node_id] = b

	var clr_btn := _make_btn("CLEAR SEQUENCE")
	clr_btn.pressed.connect(func():
		_selected_route_order.clear()
		_refresh_all_button_states()
	)
	s2.add_child(clr_btn)

	# ── Feedback + Footer Actions ───────────────────────────────────────────
	_hint_lbl = Label.new()
	_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_lbl.add_theme_font_size_override("font_size", 12)
	_hint_lbl.add_theme_color_override("font_color", Color(0.62, 0.72, 0.82))
	col.add_child(_hint_lbl)

	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 13)
	col.add_child(_feedback_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	footer.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(footer)

	var abort_btn := _make_btn("CLOSE TERMINAL [ESC]")
	abort_btn.custom_minimum_size = Vector2(180, 40)
	abort_btn.pressed.connect(abort_puzzle)
	footer.add_child(abort_btn)

	var submit_btn := _make_btn("EXECUTE DECRYPTION")
	submit_btn.custom_minimum_size = Vector2(210, 40)
	_style_accent_btn(submit_btn)
	submit_btn.pressed.connect(submit_current_stage)
	footer.add_child(submit_btn)


func _make_btn(txt: String) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(0, 38)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_chip(btn, false)
	return btn


func _style_chip(btn: Button, selected: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.44, 0.38, 0.96) if selected else Color(0.09, 0.13, 0.19, 0.95)
	sb.border_color = Color(0.32, 0.95, 0.76, 1.0) if selected else Color(0.28, 0.4, 0.56, 0.7)
	sb.set_border_width_all(1 if not selected else 2)
	sb.set_corner_radius_all(5)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = sb.bg_color.lightened(0.12)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.add_theme_color_override("font_color", Color(0.96, 0.99, 0.98))
	btn.add_theme_font_size_override("font_size", 13)


func _style_accent_btn(btn: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.68, 0.54, 0.96)
	sb.border_color = Color(0.45, 0.98, 0.82, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(5)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_color_override("font_color", Color(0.04, 0.08, 0.08))
	btn.add_theme_font_size_override("font_size", 13)
