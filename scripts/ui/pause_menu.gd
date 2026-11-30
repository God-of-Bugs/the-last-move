extends CanvasLayer

signal paused_changed(is_paused: bool)

const MissionFlowScript := preload("res://scripts/narrative/mission_flow.gd")
const InvestigationManagerScript := preload("res://scripts/investigation/investigation_manager.gd")
const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")

var is_open: bool = false
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED

var _root: Control = null
var _main_card: PanelContainer = null
var _controls_card: PanelContainer = null
var _settings_card: PanelContainer = null
var _status_lbl: Label = null

var _vol_slider: HSlider = null
var _vol_value_lbl: Label = null
var _sens_slider: HSlider = null
var _sens_value_lbl: Label = null
var _fullscreen_btn: CheckButton = null


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return

	if is_open:
		if _controls_card.visible or _settings_card.visible:
			_show_main_panel()
		else:
			close_pause()
		get_viewport().set_input_as_handled()
		return

	if _is_blocked_by_other_ui():
		return

	open_pause()
	get_viewport().set_input_as_handled()


func open_pause() -> void:
	if is_open or not is_inside_tree():
		return
	is_open = true
	_prev_mouse_mode = Input.mouse_mode
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_main_panel()
	_refresh_status()
	_sync_settings_widgets()
	paused_changed.emit(true)


func close_pause() -> void:
	if not is_open or not is_inside_tree():
		return
	is_open = false
	visible = false
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _prev_mouse_mode == Input.MOUSE_MODE_CAPTURED else _prev_mouse_mode
	paused_changed.emit(false)


func _show_main_panel() -> void:
	_main_card.visible = true
	_controls_card.visible = false
	_settings_card.visible = false


func _refresh_status() -> void:
	if not _status_lbl:
		return
	var im = InvestigationManagerScript.instance
	var om = ObjectiveManagerScript.instance
	var clues_text := "0/5"
	if im:
		clues_text = "%d/%d" % [im.get_collected_count(), im.get_total_count()]
	var obj_text := "EXPLORE NEXUS CITY"
	if om and not om.get_current_objective().is_empty():
		obj_text = om.get_current_objective()
	_status_lbl.text = "CLUES %s  //  %s" % [clues_text, obj_text]


func _is_blocked_by_other_ui() -> bool:
	var root := get_tree().root if is_inside_tree() else null
	if not root:
		return true

	for node_name in ["TitleBriefingUI", "BlackLedgerPuzzle", "EndingChoiceUI", "EndingScreen", "CutsceneController"]:
		var n = root.find_child(node_name, true, false)
		if n and n.has_method("is_blocking_gameplay") and n.is_blocking_gameplay():
			return true
		if n and "is_open" in n and n.is_open:
			return true
		if n and "is_active" in n and n.is_active:
			return true

	for modal_name in ["CaseLog", "EvidenceBoard", "InspectionModal"]:
		var m = root.find_child(modal_name, true, false)
		if m and "is_open" in m and m.is_open:
			return true

	var nav = root.find_child("NavigationHUD", true, false)
	if nav and "is_map_open" in nav and nav.is_map_open:
		return true

	var mf = MissionFlowScript.instance
	if mf and mf.has_method("is_transitioning") and mf.is_transitioning():
		return true

	return false


func _sync_settings_widgets() -> void:
	var mf = MissionFlowScript.instance
	if not mf:
		return
	if _vol_slider:
		_vol_slider.value = mf.master_volume_db
		_vol_value_lbl.text = "MUTED" if mf.master_volume_db <= -29.5 else "%.0f dB" % mf.master_volume_db
	if _sens_slider:
		_sens_slider.value = mf.mouse_sensitivity_scale
		_sens_value_lbl.text = "%.2fx" % mf.mouse_sensitivity_scale
	if _fullscreen_btn:
		_fullscreen_btn.set_pressed_no_signal(mf.fullscreen_enabled)


func _on_restart_pressed() -> void:
	close_pause()
	var mf = MissionFlowScript.instance
	if mf and mf.has_method("restart_case"):
		mf.restart_case(false)
	else:
		get_tree().paused = false
		get_tree().reload_current_scene()


func _on_main_menu_pressed() -> void:
	close_pause()
	var mf = MissionFlowScript.instance
	if mf and mf.has_method("restart_case"):
		mf.restart_case(true)
	else:
		get_tree().paused = false
		get_tree().reload_current_scene()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.03, 0.06, 0.72)
	_root.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	# ── Main Pause Panel ────────────────────────────────────────────────────
	_main_card = _make_card(440)
	center.add_child(_main_card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_main_card.add_child(col)

	var title := Label.new()
	title.text = "PAUSED // CASE DOSSIER"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	col.add_child(title)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.82, 0.96))
	col.add_child(_status_lbl)

	col.add_child(HSeparator.new())

	var resume_btn := _make_btn("RESUME", true)
	resume_btn.pressed.connect(close_pause)
	col.add_child(resume_btn)

	var ctrl_btn := _make_btn("CONTROLS", false)
	ctrl_btn.pressed.connect(func():
		_main_card.visible = false
		_controls_card.visible = true
	)
	col.add_child(ctrl_btn)

	var set_btn := _make_btn("SETTINGS", false)
	set_btn.pressed.connect(func():
		_main_card.visible = false
		_settings_card.visible = true
		_sync_settings_widgets()
	)
	col.add_child(set_btn)

	var restart_btn := _make_btn("RESTART CASE", false)
	restart_btn.pressed.connect(_on_restart_pressed)
	col.add_child(restart_btn)

	var menu_btn := _make_btn("RETURN TO MAIN MENU", false)
	menu_btn.pressed.connect(_on_main_menu_pressed)
	col.add_child(menu_btn)

	var quit_btn := _make_btn("QUIT", false)
	quit_btn.pressed.connect(func(): get_tree().quit())
	col.add_child(quit_btn)

	# ── Controls Subpanel ───────────────────────────────────────────────────
	_controls_card = _make_card(480)
	_controls_card.visible = false
	center.add_child(_controls_card)

	var ctrl_col := VBoxContainer.new()
	ctrl_col.add_theme_constant_override("separation", 10)
	_controls_card.add_child(ctrl_col)

	var ctrl_h := Label.new()
	ctrl_h.text = "FIELD CONTROLS"
	ctrl_h.add_theme_font_size_override("font_size", 20)
	ctrl_h.add_theme_color_override("font_color", Color(0.45, 0.82, 0.96))
	ctrl_col.add_child(ctrl_h)

	var ctrl_body := Label.new()
	ctrl_body.text = "W A S D  —  Move / Drive Sedan\nMouse  —  Camera Look\nShift  —  Sprint / Boost\nCtrl or C  —  Crouch (Stealth Cover)\nE  —  Interact / Enter & Exit Vehicle\nTab  —  Case Log\nB  —  Evidence & Deduction Board\nM  —  City Map\nEsc  —  Pause / Resume"
	ctrl_body.add_theme_font_size_override("font_size", 14)
	ctrl_col.add_child(ctrl_body)

	var ctrl_back := _make_btn("BACK", false)
	ctrl_back.pressed.connect(_show_main_panel)
	ctrl_col.add_child(ctrl_back)

	# ── Settings Subpanel ───────────────────────────────────────────────────
	_settings_card = _make_card(460)
	_settings_card.visible = false
	center.add_child(_settings_card)

	var set_col := VBoxContainer.new()
	set_col.add_theme_constant_override("separation", 12)
	_settings_card.add_child(set_col)

	var set_h := Label.new()
	set_h.text = "SETTINGS"
	set_h.add_theme_font_size_override("font_size", 20)
	set_h.add_theme_color_override("font_color", Color(0.92, 0.72, 0.34))
	set_col.add_child(set_h)

	var vol_row := HBoxContainer.new()
	set_col.add_child(vol_row)
	var v_lbl := Label.new()
	v_lbl.text = "Master Volume"
	v_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_row.add_child(v_lbl)
	_vol_value_lbl = Label.new()
	_vol_value_lbl.text = "0 dB"
	vol_row.add_child(_vol_value_lbl)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = -30.0
	_vol_slider.max_value = 0.0
	_vol_slider.step = 1.0
	_vol_slider.value_changed.connect(func(v: float):
		var mf = MissionFlowScript.instance
		if mf:
			mf.set_audio_volume_db(v)
		_vol_value_lbl.text = "MUTED" if v <= -29.5 else "%.0f dB" % v
	)
	set_col.add_child(_vol_slider)

	var sens_row := HBoxContainer.new()
	set_col.add_child(sens_row)
	var s_lbl := Label.new()
	s_lbl.text = "Mouse Sensitivity"
	s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_row.add_child(s_lbl)
	_sens_value_lbl = Label.new()
	_sens_value_lbl.text = "1.00x"
	sens_row.add_child(_sens_value_lbl)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.4
	_sens_slider.max_value = 2.0
	_sens_slider.step = 0.05
	_sens_slider.value_changed.connect(func(v: float):
		var mf = MissionFlowScript.instance
		if mf:
			mf.set_mouse_sensitivity_scale(v)
		_sens_value_lbl.text = "%.2fx" % v
	)
	set_col.add_child(_sens_slider)

	_fullscreen_btn = CheckButton.new()
	_fullscreen_btn.text = "Fullscreen Display"
	_fullscreen_btn.toggled.connect(func(p: bool):
		var mf = MissionFlowScript.instance
		if mf:
			mf.set_fullscreen_enabled(p)
	)
	set_col.add_child(_fullscreen_btn)

	var set_back := _make_btn("BACK", false)
	set_back.pressed.connect(_show_main_panel)
	set_col.add_child(set_back)


func _make_card(min_w: int) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(min_w, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.11, 0.95)
	sb.border_color = Color(0.85, 0.62, 0.24, 0.72)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func _make_btn(txt: String, accent: bool) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(0, 40)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.76, 0.54, 0.19, 0.92) if accent else Color(0.11, 0.15, 0.22, 0.92)
	sb.border_color = Color(0.95, 0.78, 0.38, 1.0) if accent else Color(0.32, 0.45, 0.62, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.88, 0.65, 0.24, 1.0) if accent else Color(0.18, 0.25, 0.36, 0.98)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.08) if accent else Color(0.92, 0.95, 0.98))
	btn.add_theme_font_size_override("font_size", 14)
	return btn
