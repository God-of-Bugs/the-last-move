extends CanvasLayer

signal ending_closed

const MissionFlowScript := preload("res://scripts/narrative/mission_flow.gd")
const InvestigationManagerScript := preload("res://scripts/investigation/investigation_manager.gd")

const ENDING_DATA: Dictionary = {
	"LAW": {
		"badge": "ENDING 1 / 3  //  PROTOCOL FOLLOWED",
		"title": "THE LAW HELD — BARELY",
		"color": Color(0.42, 0.78, 0.96),
		"summary": "Aarav seals the decrypted Black Ledger inside Cyber Crime evidence vaults. Reserve insiders tied to the fake Rs. 2,000 crore robbery are indicted by sunrise, while the vault itself remains intact.\n\nYet before hearings begin, Commissioner Rana invokes classified jurisdiction over the 15-year-old pages — burying your father's file a second time.\n\nThree nights later, sitting alone in a rain-lit Nexus Cafe, an unencrypted 90-day dead-man maintenance packet pings your wrist terminal: '02:17 AM — STILL PLAYING BY HIS RULES, DETECTIVE?'"
	},
	"TRUTH": {
		"badge": "ENDING 2 / 3  //  RECKONING",
		"title": "TRUTH IN PLAIN SIGHT",
		"color": Color(0.32, 0.94, 0.62),
		"summary": "Aarav routes Partition 01 directly to public court dockets and city newsfeeds before Rana's suppression order can reach Server Wing. By dawn, Commissioner Rana faces emergency suspension over the 15-year buried corruption audit — and the world learns the Reserve vault never opened.\n\nIn the chaos, ZERO and his crew (Rook, Glitch, Vex, and Ghost) vanish cleanly across Nexus Harbor.\n\nOne week later at a quiet corner cafe in Nexus City, a waiter places an unpaid receipt beside your coffee — stamped 02:17 AM with a 90-day employee badge number: 'You cleared his board for me, Aarav. Your move next. — ZERO.'"
	},
	"CHECKMATE": {
		"badge": "TRUE ENDING 3 / 3  //  SECRET CHECKMATE",
		"title": "CHECKMATE IN NEXUS CITY",
		"color": Color(0.98, 0.78, 0.34),
		"summary": "Armed with File #0714-R from Control Room, Aarav refuses ZERO's rigged binary choice. Instead of sealing OR blindly leaking Partition 01, you cross-sign Rana's 15-year suppression hash onto ZERO's Ghost-extraction beacon inside a mirrored judicial warrant.\n\nWithin seconds, the Rs. 2,000 crore decoy routing freezes at the Reserve firewall, indicting Commissioner Rana cleanly AND burning Ghost's north-bridge escape corridor under biometric trace.\n\nTwenty-one days later at the rain-swept corner cafe, Aarav inspects a small brass pawn left beside an untouched espresso — etched on its base is a dead employee's 90-day token and one note: 'Check isn't checkmate, Detective. Coffee next Tuesday?'"
	}
}

var is_open: bool = false

var _badge_lbl: Label = null
var _title_lbl: Label = null
var _summary_lbl: RichTextLabel = null
var _stats_lbl: Label = null


func _ready() -> void:
	layer = 44
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


func is_blocking_gameplay() -> bool:
	return is_open


func show_ending(ending_id: String) -> void:
	if not is_inside_tree():
		return
	var data: Dictionary = ENDING_DATA.get(ending_id, ENDING_DATA["LAW"])
	is_open = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var mf = MissionFlowScript.instance
	var im = InvestigationManagerScript.instance
	if mf:
		mf.selected_ending = ending_id
		mf.ending_reached = true

	_badge_lbl.text = String(data["badge"])
	_badge_lbl.add_theme_color_override("font_color", data["color"])
	_title_lbl.text = String(data["title"])
	_summary_lbl.text = String(data["summary"])

	var clues: int = im.get_collected_count() if im else 0
	var tot: int = im.get_total_count() if im else 5
	var dossier_str := "YES (#0714-R)" if (mf and mf.rana_dossier_discovered) else "NO"
	var caught: int = mf.stealth_caught_count if mf else 0
	_stats_lbl.text = "FORENSIC CLUES: %d/%d   •   CONTROL ROOM ARCHIVE #0714-R: %s   •   STEALTH INTERCEPTIONS: %d" % [clues, tot, dossier_str, caught]


func _on_restart_pressed() -> void:
	is_open = false
	visible = false
	ending_closed.emit()
	var mf = MissionFlowScript.instance
	if mf and mf.has_method("restart_case"):
		mf.restart_case(false)


func _on_menu_pressed() -> void:
	is_open = false
	visible = false
	ending_closed.emit()
	var mf = MissionFlowScript.instance
	if mf and mf.has_method("restart_case"):
		mf.restart_case(true)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.05, 0.94)
	root.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.1, 0.98)
	sb.border_color = Color(0.86, 0.66, 0.28, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 30
	sb.content_margin_bottom = 30
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	_badge_lbl = Label.new()
	_badge_lbl.add_theme_font_size_override("font_size", 13)
	col.add_child(_badge_lbl)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 32)
	_title_lbl.add_theme_color_override("font_color", Color(0.97, 0.97, 0.99))
	col.add_child(_title_lbl)

	_summary_lbl = RichTextLabel.new()
	_summary_lbl.fit_content = true
	_summary_lbl.scroll_active = false
	_summary_lbl.add_theme_font_size_override("normal_font_size", 15)
	_summary_lbl.add_theme_color_override("default_color", Color(0.88, 0.91, 0.96))
	col.add_child(_summary_lbl)

	col.add_child(HSeparator.new())

	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", Color(0.45, 0.84, 0.95))
	col.add_child(_stats_lbl)

	var credits_box := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.02, 0.04, 0.07, 0.85)
	csb.border_color = Color(0.24, 0.34, 0.48, 0.6)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(5)
	csb.content_margin_left = 18
	csb.content_margin_right = 18
	csb.content_margin_top = 12
	csb.content_margin_bottom = 12
	credits_box.add_theme_stylebox_override("panel", csb)
	col.add_child(credits_box)

	var cred_lbl := Label.new()
	cred_lbl.text = "CREDITS  —  THE LAST MOVE\nDirected & Built on Godot 4.7 (GDScript)  •  Nexus City & National Reserve Act\nCharacters: Detective Aarav  •  ZERO  •  Commissioner Rana  •  Crew: Rook, Glitch, Vex, Ghost\nAudio Note: Features existing prototype voice acting lines; bespoke music/SFX stems can be slotted into Audio buses."
	cred_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cred_lbl.add_theme_font_size_override("font_size", 12)
	cred_lbl.add_theme_color_override("font_color", Color(0.7, 0.76, 0.84))
	credits_box.add_child(cred_lbl)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	footer.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(footer)

	var menu_btn := _make_btn("RETURN TO MAIN MENU", false)
	menu_btn.pressed.connect(_on_menu_pressed)
	footer.add_child(menu_btn)

	var restart_btn := _make_btn("RESTART CASE", true)
	restart_btn.pressed.connect(_on_restart_pressed)
	footer.add_child(restart_btn)


func _make_btn(txt: String, accent: bool) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.custom_minimum_size = Vector2(210, 42)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.76, 0.54, 0.19, 0.94) if accent else Color(0.11, 0.15, 0.22, 0.94)
	sb.border_color = Color(0.95, 0.78, 0.38, 1.0) if accent else Color(0.32, 0.45, 0.62, 0.75)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_color_override("font_color", Color(0.05, 0.06, 0.08) if accent else Color(0.92, 0.95, 0.98))
	btn.add_theme_font_size_override("font_size", 14)
	return btn
