extends Node

signal climax_started
signal choice_opened
signal ending_triggered(ending_id: String)

const DialogueManagerScript := preload("res://scripts/narrative/dialogue_manager.gd")
const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")
const MissionFlowScript := preload("res://scripts/narrative/mission_flow.gd")
const EndingChoiceScene := preload("res://scene/ui/ending_choice_ui.tscn")
const EndingScreenScene := preload("res://scene/ui/ending_screen.tscn")

var _climax_active: bool = false
var _player_ref: Node = null


func start_climax(by_player: Node = null) -> void:
	if _climax_active or not is_inside_tree():
		return
	_climax_active = true
	_player_ref = by_player if by_player else get_tree().get_first_node_in_group("player")
	if _player_ref and _player_ref.has_method("set_player_control_enabled"):
		_player_ref.set_player_control_enabled(false)

	climax_started.emit()

	var mf = MissionFlowScript.instance
	if mf and mf.has_method("play_ui_cue"):
		mf.play_ui_cue("climax")

	var ledger_core := get_tree().root.find_child("BlackLedgerCore", true, false) as Node3D
	var cutscene := get_tree().root.find_child("CutsceneController", true, false)
	if cutscene and cutscene.has_method("play_look_shot") and ledger_core and is_instance_valid(ledger_core):
		var target := ledger_core.global_position + Vector3(0.0, 1.35, 0.0)
		var cam_start := target + Vector3(-1.4, 0.9, 2.8)
		var cam_end := target + Vector3(1.1, 0.65, 2.2)
		cutscene.play_look_shot(
			"black_ledger_confrontation",
			cam_start,
			cam_end,
			target,
			1.6,
			true,
			func(): _play_confrontation_dialogue(),
			"SERVER WING // BLACK LEDGER CORE EXPOSED",
			false
		)
	else:
		_play_confrontation_dialogue()


func _play_confrontation_dialogue() -> void:
	var mf = MissionFlowScript.instance
	var has_dossier: bool = mf != null and mf.rana_dossier_discovered

	var lines: Array = [
		{
			"speaker": "BLACK LEDGER ARCHIVE",
			"text": "PARTITION 01 DECRYPTED: Rs. 2,000 CRORE TRANSFERRED OUT OF RESERVES ON PAPER — PHYSICAL VAULT TELEMETRY: NEVER OPENED.",
			"color": Color(0.96, 0.74, 0.28),
			"voice_stream": null
		},
		{
			"speaker": "AARAV",
			"text": "The vault was never breached. The robbery was staged inside a 11-second blackout just to point everyone away from the Black Ledger server.",
			"color": Color(0.35, 0.78, 0.95),
			"voice_stream": null
		},
		{
			"speaker": "ZERO",
			"text": "\"Sharp as ever, Detective. Rook killed the grid lines, Glitch looped the vault sensors, Vex borrowed a dead cleaner's 90-day badge — and Ghost cleared our exit.\"",
			"color": Color(0.30, 0.95, 0.52),
			"voice_stream": null
		},
		{
			"speaker": "ZERO",
			"text": "\"And you walked through every door with your own Cyber Crime clearance to unlock Partition 01 on record. Why break a vault when the detective opens the truth?\"",
			"color": Color(0.30, 0.95, 0.52),
			"voice_stream": null
		},
		{
			"speaker": "AARAV",
			"text": "\"Wait... these Ledger accounts date back fifteen years. The investigation Commissioner Rana buried — that was my father's case.\"",
			"color": Color(0.35, 0.78, 0.95),
			"voice_stream": null
		},
		{
			"speaker": "ZERO",
			"text": "\"Commissioner Rana buried your father's probe to protect his seat and erase his own son's trail. I let you catch up to the board, Aarav. Now make your move.\"",
			"color": Color(0.30, 0.95, 0.52),
			"voice_stream": null
		}
	]

	if has_dossier:
		lines.append({
			"speaker": "AARAV",
			"text": "\"And I already pulled Rana's sealed 15-year-old order #0714-R from Control Room. You're Rana's son — and now I hold the signature connecting you both.\"",
			"color": Color(0.98, 0.80, 0.36),
			"voice_stream": null
		})

	var dm = DialogueManagerScript.instance
	if dm and dm.has_method("play_dialogue_sequence"):
		dm.play_dialogue_sequence("black_ledger_confrontation", lines, _open_ending_choice)
	else:
		_open_ending_choice()


func _open_ending_choice() -> void:
	choice_opened.emit()
	var choice_ui := _ensure_choice_ui()
	if choice_ui:
		if not choice_ui.ending_selected.is_connected(select_ending):
			choice_ui.ending_selected.connect(select_ending)
		choice_ui.open_choices()


func select_ending(ending_id: String) -> void:
	var mf = MissionFlowScript.instance
	if mf:
		mf.selected_ending = ending_id
		mf.ending_reached = true
		if mf.has_method("play_ui_cue"):
			mf.play_ui_cue("confirm")

	var om = ObjectiveManagerScript.instance
	if om:
		om.set_objective("CASE RESOLVED // ENDING: %s" % ending_id)
		om.clear_waypoint()

	ending_triggered.emit(ending_id)

	var cutscene := get_tree().root.find_child("CutsceneController", true, false)
	var ledger_core := get_tree().root.find_child("BlackLedgerCore", true, false) as Node3D
	if cutscene and cutscene.has_method("play_look_shot") and ledger_core and is_instance_valid(ledger_core):
		var target := ledger_core.global_position + Vector3(0.0, 1.5, 0.0)
		cutscene.play_look_shot(
			"ending_epilogue_" + ending_id.to_lower(),
			target + Vector3(0.8, 0.9, 2.2),
			target + Vector3(2.8, 2.4, 5.2),
			target,
			1.5,
			true,
			func(): _show_ending_screen(ending_id),
			"FINAL TRANSMISSION // " + ending_id,
			false
		)
	else:
		_show_ending_screen(ending_id)


func _show_ending_screen(ending_id: String) -> void:
	var cutscene := get_tree().root.find_child("CutsceneController", true, false)
	if cutscene and cutscene.has_method("restore_player_camera_and_control"):
		cutscene.restore_player_camera_and_control()
	if _player_ref and is_instance_valid(_player_ref) and _player_ref.has_method("set_player_control_enabled"):
		_player_ref.set_player_control_enabled(false)

	var end_ui := _ensure_ending_screen()
	if end_ui and end_ui.has_method("show_ending"):
		end_ui.show_ending(ending_id)


func _ensure_choice_ui() -> CanvasLayer:
	var existing := get_tree().root.find_child("EndingChoiceUI", true, false) as CanvasLayer
	if existing:
		return existing
	var inst := EndingChoiceScene.instantiate() as CanvasLayer
	_attach_ui_node(inst)
	return inst


func _ensure_ending_screen() -> CanvasLayer:
	var existing := get_tree().root.find_child("EndingScreen", true, false) as CanvasLayer
	if existing:
		return existing
	var inst := EndingScreenScene.instantiate() as CanvasLayer
	_attach_ui_node(inst)
	return inst


func _attach_ui_node(n: Node) -> void:
	if not n or not is_inside_tree():
		return
	var ui_parent := get_tree().current_scene.get_node_or_null("UI") if get_tree().current_scene else null
	if ui_parent:
		ui_parent.add_child(n)
	elif get_tree().current_scene:
		get_tree().current_scene.add_child(n)
	else:
		get_tree().root.add_child(n)
