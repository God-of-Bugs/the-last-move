extends CanvasLayer

signal ending_selected(ending_id: String)

const MissionFlowScript := preload("res://scripts/narrative/mission_flow.gd")

var is_open: bool = false

var _checkmate_btn: Button = null
var _checkmate_status_lbl: Label = null


func _ready() -> void:
	layer = 42
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


func is_blocking_gameplay() -> bool:
	return is_open


func open_choices() -> void:
	if is_open or not is_inside_tree():
		return
	is_open = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var mf = MissionFlowScript.instance
	var unlocked: bool = mf != null and mf.is_checkmate_unlocked()
	_checkmate_btn.disabled = not unlocked
	if unlocked:
		_checkmate_btn.text = "EXECUTE CHECKMATE // TRAP BOTH RANA & ZERO"
		_checkmate_status_lbl.text = "UNLOCKED — Sealed Internal Affairs File #0714-R verified against decrypted Black Ledger."
		_checkmate_status_lbl.add_theme_color_override("font_color", Color(0.95, 0.78, 0.34))
		_style_btn(_checkmate_btn, Color(0.76, 0.54, 0.16, 0.96), Color(0.98, 0.82, 0.42), Color(0.05, 0.06, 0.08))
	else:
		_checkmate_btn.text = "CHECKMATE [LOCKED — MISSING ARCHIVE #0714-R]"
		_checkmate_status_lbl.text = "Requires discovering Rana's 15-year-old buried Archive #0714-R inside the Control Room."
		_checkmate_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.75))
		_style_btn(_checkmate_btn, Color(0.08, 0.1, 0.14, 0.75), Color(0.25, 0.3, 0.38), Color(0.5, 0.56, 0.64))


func choose_ending(ending_id: String) -> void:
	if not is_open:
		return
	var mf = MissionFlowScript.instance
	if ending_id == "CHECKMATE" and (mf == null or not mf.is_checkmate_unlocked()):
		return
	is_open = false
	visible = false
	ending_selected.emit(ending_id)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.03, 0.06, 0.86)
	root.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(740, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.1, 0.97)
	sb.border_color = Color(0.85, 0.62, 0.24, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	var tag := Label.new()
	tag.text = "FINAL DECISION // BLACK LEDGER TRANSMISSION"
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", Color(0.35, 0.8, 0.96))
	col.add_child(tag)

	var title := Label.new()
	title.text = "MAKE YOUR LAST MOVE"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.97, 0.97, 0.99))
	col.add_child(title)

	var sub := Label.new()
	sub.text = "ZERO opened the board so you would decrypt the Black Ledger for him. Decide where Partition 01 goes next."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	col.add_child(sub)

	col.add_child(HSeparator.new())

	# Option 1: LAW
	var law_btn := Button.new()
	law_btn.text = "LAW // SEAL LEDGER UNDER CYBER CRIME PROTOCOL"
	law_btn.custom_minimum_size = Vector2(0, 44)
	_style_btn(law_btn, Color(0.1, 0.18, 0.3, 0.95), Color(0.4, 0.72, 0.95), Color(0.94, 0.96, 0.99))
	law_btn.pressed.connect(func(): choose_ending("LAW"))
	col.add_child(law_btn)

	var law_desc := Label.new()
	law_desc.text = "File official arrests through Department channels — protecting chain of custody, even if Rana tries to bury the deeper files."
	law_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	law_desc.add_theme_font_size_override("font_size", 12)
	law_desc.add_theme_color_override("font_color", Color(0.68, 0.76, 0.85))
	col.add_child(law_desc)

	# Option 2: TRUTH
	var truth_btn := Button.new()
	truth_btn.text = "TRUTH // BROADCAST DECRYPTED LEDGER PUBLICLY"
	truth_btn.custom_minimum_size = Vector2(0, 44)
	_style_btn(truth_btn, Color(0.1, 0.28, 0.22, 0.95), Color(0.32, 0.9, 0.62), Color(0.94, 0.99, 0.96))
	truth_btn.pressed.connect(func(): choose_ending("TRUTH"))
	col.add_child(truth_btn)

	var truth_desc := Label.new()
	truth_desc.text = "Leak Partition 01 directly to public courts and city presses tonight — shattering Rana's cover while ZERO vanishes into the noise."
	truth_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	truth_desc.add_theme_font_size_override("font_size", 12)
	truth_desc.add_theme_color_override("font_color", Color(0.68, 0.76, 0.85))
	col.add_child(truth_desc)

	# Option 3: CHECKMATE
	_checkmate_btn = Button.new()
	_checkmate_btn.custom_minimum_size = Vector2(0, 46)
	_checkmate_btn.pressed.connect(func(): choose_ending("CHECKMATE"))
	col.add_child(_checkmate_btn)

	_checkmate_status_lbl = Label.new()
	_checkmate_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_checkmate_status_lbl.add_theme_font_size_override("font_size", 12)
	col.add_child(_checkmate_status_lbl)


func _style_btn(btn: Button, bg: Color, border: Color, font_col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_font_size_override("font_size", 14)
