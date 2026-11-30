extends CanvasLayer

signal game_started
signal briefing_completed

const MissionFlowScript := preload("res://scripts/narrative/mission_flow.gd")

const BRIEFING_BEATS: Array[Dictionary] = [
	{
		"tag": "CASE DOSSIER // 02:17 AM",
		"title": "THE 11-SECOND BLACKOUT",
		"body": "Minutes ago, Nexus Grid suffered an eleven-second blackout around the National Reserve Depository. Two thousand crore rupees vanished from the night ledger — with zero mechanical breach."
	},
	{
		"tag": "DETECTIVE AARAV // CYBER CRIME",
		"title": "THE VAULT NEVER OPENED",
		"body": "Internal vault telemetry shows the titanium door stayed sealed and no floor alarms triggered. Whoever orchestrated tonight staged an impossible robbery to hide a deeper digital extraction."
	},
	{
		"tag": "FIELD ORDERS // HERO STREET",
		"title": "FIRST MOVE BEFORE DAWN",
		"body": "Commissioner Rana wants the Reserve sealed by morning. Take your sedan down Hero Street to the Reserve checkpoint, verify your biometrics, and trace the phantom inside the dark."
	}
]

var is_active: bool = false
var _in_briefing: bool = false
var _beat_index: int = 0
var _opening_cam: Camera3D = null
var _prev_gameplay_cam: Camera3D = null
var _hidden_hud_nodes: Array[CanvasItem] = []
var _cam_drift_time: float = 0.0

var _root: Control = null
var _bg_shade: ColorRect = null
var _title_panel: Control = null
var _subpanel_controls: PanelContainer = null
var _subpanel_settings: PanelContainer = null
var _briefing_panel: Control = null

var _beat_tag_lbl: Label = null
var _beat_title_lbl: Label = null
var _beat_body_lbl: RichTextLabel = null
var _beat_progress_lbl: Label = null
var _next_btn: Button = null

var _vol_slider: HSlider = null
var _vol_value_lbl: Label = null
var _sens_slider: HSlider = null
var _sens_value_lbl: Label = null
var _fullscreen_btn: CheckButton = null


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

	var mf = MissionFlowScript.instance
	var show_on_boot: bool = mf.should_show_title_on_boot() if mf and mf.has_method("should_show_title_on_boot") else false
	if show_on_boot:
		call_deferred("open_title_screen")
	else:
		visible = false
		is_active = false
		if mf:
			mf.has_started_game = true


func _process(delta: float) -> void:
	if not is_active or not _opening_cam or not is_instance_valid(_opening_cam):
		return
	_cam_drift_time += delta
	if not _in_briefing:
		var sway_x: float = sin(_cam_drift_time * 0.25) * 1.4
		var sway_y: float = cos(_cam_drift_time * 0.18) * 0.25
		_opening_cam.global_position = Vector3(sway_x, 5.1 + sway_y, 26.5)
		_opening_cam.look_at(Vector3(0.0, 3.8, -88.0), Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return

	if event.is_action_pressed("ui_cancel"):
		if _subpanel_controls and _subpanel_controls.visible:
			_subpanel_controls.visible = false
			get_viewport().set_input_as_handled()
			return
		if _subpanel_settings and _subpanel_settings.visible:
			_subpanel_settings.visible = false
			get_viewport().set_input_as_handled()
			return
		if _in_briefing:
			skip_briefing()
		get_viewport().set_input_as_handled()
		return

	if _in_briefing and (event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER))):
		_advance_briefing()
		get_viewport().set_input_as_handled()


func is_blocking_gameplay() -> bool:
	return is_active


func open_title_screen() -> void:
	if not is_inside_tree():
		return
	is_active = true
	_in_briefing = false
	_beat_index = 0
	visible = true

	var mf = MissionFlowScript.instance
	if mf:
		mf.has_started_game = false
	_sync_settings_widgets()

	_title_panel.visible = true
	_briefing_panel.visible = false
	_subpanel_controls.visible = false
	_subpanel_settings.visible = false
	_bg_shade.color = Color(0.03, 0.05, 0.08, 0.56)

	_lock_gameplay_for_title(true)
	_activate_opening_camera(Vector3(0.0, 5.1, 26.5), Vector3(0.0, 3.8, -88.0))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func start_briefing() -> void:
	if not is_active:
		open_title_screen()
	_in_briefing = true
	_beat_index = 0
	_title_panel.visible = false
	_subpanel_controls.visible = false
	_subpanel_settings.visible = false
	_briefing_panel.visible = true
	_bg_shade.color = Color(0.02, 0.04, 0.07, 0.42)
	_render_briefing_beat()


func skip_briefing() -> void:
	if not is_active:
		return
	finish_briefing_immediately()


func finish_briefing_immediately() -> void:
	if not is_active:
		return
	is_active = false
	_in_briefing = false
	visible = false
	_restore_gameplay_camera()
	_lock_gameplay_for_title(false)

	var mf = MissionFlowScript.instance
	if mf:
		mf.has_started_game = true

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	briefing_completed.emit()
	game_started.emit()


func _advance_briefing() -> void:
	_beat_index += 1
	if _beat_index >= BRIEFING_BEATS.size():
		_transition_out_to_gameplay()
		return
	_render_briefing_beat()


func _render_briefing_beat() -> void:
	var beat: Dictionary = BRIEFING_BEATS[_beat_index]
	_beat_tag_lbl.text = String(beat.get("tag", ""))
	_beat_title_lbl.text = String(beat.get("title", ""))
	_beat_body_lbl.text = String(beat.get("body", ""))
	_beat_progress_lbl.text = "BRIEFING %d / %d" % [_beat_index + 1, BRIEFING_BEATS.size()]
	_next_btn.text = "ENTER NEXUS CITY" if _beat_index == BRIEFING_BEATS.size() - 1 else "CONTINUE [SPACE]"

	if _opening_cam and is_instance_valid(_opening_cam):
		var target_pos: Vector3
		var target_look: Vector3
		match _beat_index:
			0:
				target_pos = Vector3(0.0, 5.8, 22.0)
				target_look = Vector3(0.0, 4.5, -108.0)
			1:
				target_pos = Vector3(3.4, 3.6, -24.0)
				target_look = Vector3(0.0, 5.2, -124.0)
			_:
				target_pos = Vector3(-9.5, 2.8, 22.5)
				target_look = Vector3(-3.8, 1.3, 14.8)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_opening_cam, "global_position", target_pos, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_method(func(look_pt: Vector3):
			if _opening_cam and is_instance_valid(_opening_cam):
				_opening_cam.look_at(look_pt, Vector3.UP)
		, target_look + Vector3(0, 0.2, -4.0), target_look, 1.15)


func _transition_out_to_gameplay() -> void:
	if not is_active:
		return
	if DisplayServer.get_name() == "headless":
		finish_briefing_immediately()
		return

	_briefing_panel.visible = false
	var target_cam := _find_gameplay_camera()
	if _opening_cam and is_instance_valid(_opening_cam) and target_cam and is_instance_valid(target_cam):
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_opening_cam, "global_transform", target_cam.global_transform, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(_bg_shade, "color:a", 0.0, 0.65)
		await tw.finished

	finish_briefing_immediately()


func _activate_opening_camera(pos: Vector3, look_target: Vector3) -> void:
	_prev_gameplay_cam = get_viewport().get_camera_3d()
	if not _opening_cam or not is_instance_valid(_opening_cam):
		_opening_cam = Camera3D.new()
		_opening_cam.name = "OpeningCamera3D"
		_opening_cam.fov = 58.0
		get_tree().current_scene.add_child(_opening_cam)
	_opening_cam.global_position = pos
	_opening_cam.look_at(look_target, Vector3.UP)
	_opening_cam.current = true


func _restore_gameplay_camera() -> void:
	if _opening_cam and is_instance_valid(_opening_cam):
		_opening_cam.current = false
		_opening_cam.queue_free()
		_opening_cam = null
	var cam := _find_gameplay_camera()
	if cam and is_instance_valid(cam):
		cam.current = true


func _find_gameplay_camera() -> Camera3D:
	if _prev_gameplay_cam and is_instance_valid(_prev_gameplay_cam) and _prev_gameplay_cam != _opening_cam:
		return _prev_gameplay_cam
	var player := get_tree().get_first_node_in_group("player")
	if player:
		var pcam := player.find_child("Camera3D", true, false) as Camera3D
		if pcam:
			return pcam
	return null


func _lock_gameplay_for_title(locked: bool) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(not locked)
	elif player and "control_enabled" in player:
		player.control_enabled = not locked

	if locked:
		_hidden_hud_nodes.clear()
		var hud_names: PackedStringArray = ["ObjectiveHUD", "NavigationHUD", "EvidenceNotification"]
		for hud_name in hud_names:
			var n = get_tree().root.find_child(hud_name, true, false)
			if n is CanvasItem and (n as CanvasItem).visible:
				(n as CanvasItem).visible = false
				_hidden_hud_nodes.append(n)
			elif n is CanvasLayer and (n as CanvasLayer).visible:
				(n as CanvasLayer).visible = false
	else:
		for n in _hidden_hud_nodes:
			if is_instance_valid(n):
				n.visible = true
		_hidden_hud_nodes.clear()
		var nav = get_tree().root.find_child("NavigationHUD", true, false)
		if nav and nav is CanvasLayer:
			(nav as CanvasLayer).visible = true
		var ohud = get_tree().root.find_child("ObjectiveHUD", true, false)
		if ohud and ohud is CanvasLayer:
			(ohud as CanvasLayer).visible = true
		var enotif = get_tree().root.find_child("EvidenceNotification", true, false)
		if enotif and enotif is CanvasLayer:
			(enotif as CanvasLayer).visible = true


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


func _on_volume_changed(val: float) -> void:
	var mf = MissionFlowScript.instance
	if mf:
		mf.set_audio_volume_db(val)
	if _vol_value_lbl:
		_vol_value_lbl.text = "MUTED" if val <= -29.5 else "%.0f dB" % val


func _on_sens_changed(val: float) -> void:
	var mf = MissionFlowScript.instance
	if mf:
		mf.set_mouse_sensitivity_scale(val)
	if _sens_value_lbl:
		_sens_value_lbl.text = "%.2fx" % val


func _on_fullscreen_toggled(pressed: bool) -> void:
	var mf = MissionFlowScript.instance
	if mf:
		mf.set_fullscreen_enabled(pressed)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_bg_shade = ColorRect.new()
	_bg_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_shade.color = Color(0.03, 0.05, 0.08, 0.56)
	_root.add_child(_bg_shade)

	# ── Title Main Card ─────────────────────────────────────────────────────
	_title_panel = MarginContainer.new()
	_title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_panel.add_theme_constant_override("margin_left", 72)
	_title_panel.add_theme_constant_override("margin_right", 72)
	_title_panel.add_theme_constant_override("margin_top", 64)
	_title_panel.add_theme_constant_override("margin_bottom", 64)
	_root.add_child(_title_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 36)
	_title_panel.add_child(hbox)

	var left_card := _make_panel_box(Color(0.04, 0.06, 0.1, 0.88), Color(0.85, 0.62, 0.24, 0.65))
	left_card.custom_minimum_size = Vector2(460, 0)
	left_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(left_card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	left_card.add_child(col)

	var eyebrow := Label.new()
	eyebrow.text = "CYBER CRIME DIVISION // DOSSIER 0217"
	eyebrow.add_theme_font_size_override("font_size", 12)
	eyebrow.add_theme_color_override("font_color", Color(0.35, 0.78, 0.94, 0.95))
	col.add_child(eyebrow)

	var title_lbl := Label.new()
	title_lbl.text = "THE LAST MOVE"
	title_lbl.add_theme_font_size_override("font_size", 44)
	title_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.98, 1.0))
	col.add_child(title_lbl)

	var tagline := Label.new()
	tagline.text = "Outsmart a criminal mastermind who is secretly outsmarting you."
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.add_theme_font_size_override("font_size", 15)
	tagline.add_theme_color_override("font_color", Color(0.86, 0.72, 0.42, 0.95))
	col.add_child(tagline)

	var sep := HSeparator.new()
	col.add_child(sep)

	var begin_btn := _make_button("BEGIN INVESTIGATION", true)
	begin_btn.pressed.connect(start_briefing)
	col.add_child(begin_btn)

	var controls_btn := _make_button("CONTROLS", false)
	controls_btn.pressed.connect(func():
		_subpanel_settings.visible = false
		_subpanel_controls.visible = not _subpanel_controls.visible
	)
	col.add_child(controls_btn)

	var settings_btn := _make_button("SETTINGS", false)
	settings_btn.pressed.connect(func():
		_subpanel_controls.visible = false
		_subpanel_settings.visible = not _subpanel_settings.visible
		_sync_settings_widgets()
	)
	col.add_child(settings_btn)

	var quit_btn := _make_button("QUIT", false)
	quit_btn.pressed.connect(func(): get_tree().quit())
	col.add_child(quit_btn)

	var footer := Label.new()
	footer.text = "NEXUS CITY  •  NATIONAL RESERVE  •  BLACK LEDGER"
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", Color(0.62, 0.7, 0.78, 0.78))
	col.add_child(footer)

	# ── Right Subpanels (Controls / Settings) ───────────────────────────────
	var right_holder := CenterContainer.new()
	right_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(right_holder)

	_subpanel_controls = _make_panel_box(Color(0.05, 0.07, 0.12, 0.92), Color(0.35, 0.78, 0.94, 0.55))
	_subpanel_controls.custom_minimum_size = Vector2(460, 0)
	_subpanel_controls.visible = false
	right_holder.add_child(_subpanel_controls)

	var ctrl_col := VBoxContainer.new()
	ctrl_col.add_theme_constant_override("separation", 10)
	_subpanel_controls.add_child(ctrl_col)

	var ctrl_h := Label.new()
	ctrl_h.text = "FIELD CONTROLS"
	ctrl_h.add_theme_font_size_override("font_size", 20)
	ctrl_h.add_theme_color_override("font_color", Color(0.35, 0.78, 0.94))
	ctrl_col.add_child(ctrl_h)

	var ctrl_txt := Label.new()
	ctrl_txt.text = "W A S D  —  Move / Steer Sedan\nMouse  —  Camera Look\nShift  —  Sprint / Acceleration Boost\nCtrl or C  —  Crouch (Reduced Detection)\nE  —  Interact / Enter & Exit Vehicle\nTab  —  Case Log & Clues\nB  —  Evidence & Deduction Board\nM  —  Nexus City Navigation Map\nEsc  —  Pause Menu / Release Cursor"
	ctrl_txt.add_theme_font_size_override("font_size", 14)
	ctrl_txt.add_theme_color_override("font_color", Color(0.9, 0.93, 0.97))
	ctrl_col.add_child(ctrl_txt)

	var ctrl_close := _make_button("CLOSE", false)
	ctrl_close.pressed.connect(func(): _subpanel_controls.visible = false)
	ctrl_col.add_child(ctrl_close)

	_subpanel_settings = _make_panel_box(Color(0.05, 0.07, 0.12, 0.92), Color(0.85, 0.62, 0.24, 0.55))
	_subpanel_settings.custom_minimum_size = Vector2(460, 0)
	_subpanel_settings.visible = false
	right_holder.add_child(_subpanel_settings)

	var set_col := VBoxContainer.new()
	set_col.add_theme_constant_override("separation", 12)
	_subpanel_settings.add_child(set_col)

	var set_h := Label.new()
	set_h.text = "SETTINGS"
	set_h.add_theme_font_size_override("font_size", 20)
	set_h.add_theme_color_override("font_color", Color(0.92, 0.72, 0.34))
	set_col.add_child(set_h)

	var vol_row := HBoxContainer.new()
	set_col.add_child(vol_row)
	var vol_lbl := Label.new()
	vol_lbl.text = "Master Volume"
	vol_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vol_row.add_child(vol_lbl)
	_vol_value_lbl = Label.new()
	_vol_value_lbl.text = "0 dB"
	vol_row.add_child(_vol_value_lbl)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = -30.0
	_vol_slider.max_value = 0.0
	_vol_slider.step = 1.0
	_vol_slider.value_changed.connect(_on_volume_changed)
	set_col.add_child(_vol_slider)

	var sens_row := HBoxContainer.new()
	set_col.add_child(sens_row)
	var sens_lbl := Label.new()
	sens_lbl.text = "Mouse Sensitivity"
	sens_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sens_row.add_child(sens_lbl)
	_sens_value_lbl = Label.new()
	_sens_value_lbl.text = "1.00x"
	sens_row.add_child(_sens_value_lbl)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.4
	_sens_slider.max_value = 2.0
	_sens_slider.step = 0.05
	_sens_slider.value_changed.connect(_on_sens_changed)
	set_col.add_child(_sens_slider)

	_fullscreen_btn = CheckButton.new()
	_fullscreen_btn.text = "Fullscreen Display"
	_fullscreen_btn.toggled.connect(_on_fullscreen_toggled)
	set_col.add_child(_fullscreen_btn)

	var set_close := _make_button("BACK", false)
	set_close.pressed.connect(func(): _subpanel_settings.visible = false)
	set_col.add_child(set_close)

	# ── Opening Briefing Overlay ────────────────────────────────────────────
	_briefing_panel = MarginContainer.new()
	_briefing_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_briefing_panel.offset_top = -310.0
	_briefing_panel.add_theme_constant_override("margin_left", 96)
	_briefing_panel.add_theme_constant_override("margin_right", 96)
	_briefing_panel.add_theme_constant_override("margin_bottom", 42)
	_briefing_panel.visible = false
	_root.add_child(_briefing_panel)

	var bcard := _make_panel_box(Color(0.04, 0.06, 0.1, 0.94), Color(0.85, 0.62, 0.24, 0.72))
	_briefing_panel.add_child(bcard)

	var bcol := VBoxContainer.new()
	bcol.add_theme_constant_override("separation", 10)
	bcard.add_child(bcol)

	var top_bar := HBoxContainer.new()
	bcol.add_child(top_bar)
	_beat_tag_lbl = Label.new()
	_beat_tag_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_beat_tag_lbl.add_theme_font_size_override("font_size", 12)
	_beat_tag_lbl.add_theme_color_override("font_color", Color(0.35, 0.78, 0.94))
	top_bar.add_child(_beat_tag_lbl)

	_beat_progress_lbl = Label.new()
	_beat_progress_lbl.add_theme_font_size_override("font_size", 12)
	_beat_progress_lbl.add_theme_color_override("font_color", Color(0.76, 0.8, 0.86))
	top_bar.add_child(_beat_progress_lbl)

	_beat_title_lbl = Label.new()
	_beat_title_lbl.add_theme_font_size_override("font_size", 26)
	_beat_title_lbl.add_theme_color_override("font_color", Color(0.97, 0.96, 0.94))
	bcol.add_child(_beat_title_lbl)

	_beat_body_lbl = RichTextLabel.new()
	_beat_body_lbl.fit_content = true
	_beat_body_lbl.scroll_active = false
	_beat_body_lbl.add_theme_font_size_override("normal_font_size", 16)
	_beat_body_lbl.add_theme_color_override("default_color", Color(0.87, 0.9, 0.95))
	bcol.add_child(_beat_body_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	bcol.add_child(btn_row)

	var skip_btn := _make_button("SKIP BRIEFING", false)
	skip_btn.custom_minimum_size = Vector2(180, 40)
	skip_btn.pressed.connect(skip_briefing)
	btn_row.add_child(skip_btn)

	_next_btn = _make_button("CONTINUE [SPACE]", true)
	_next_btn.custom_minimum_size = Vector2(220, 40)
	_next_btn.pressed.connect(_advance_briefing)
	btn_row.add_child(_next_btn)


func _make_panel_box(bg: Color, border: Color) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func _make_button(label_text: String, accent: bool) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(0, 42)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.76, 0.54, 0.19, 0.92) if accent else Color(0.11, 0.15, 0.22, 0.92)
	sb.border_color = Color(0.95, 0.78, 0.38, 1.0) if accent else Color(0.32, 0.45, 0.62, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	var sb_hover := sb.duplicate() as StyleBoxFlat
	sb_hover.bg_color = Color(0.88, 0.65, 0.24, 1.0) if accent else Color(0.18, 0.25, 0.36, 0.98)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_hover)
	btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.08) if accent else Color(0.92, 0.95, 0.98))
	btn.add_theme_font_size_override("font_size", 14)
	return btn
