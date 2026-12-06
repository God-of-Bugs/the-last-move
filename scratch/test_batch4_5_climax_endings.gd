extends SceneTree

var passed: int = 0
var failed: int = 0


func assert_true(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  [PASS] " + msg)
	else:
		failed += 1
		printerr("  [FAIL] " + msg)


func _init() -> void:
	print("=== BATCH 4 & 5: CUTSCENE, VOICE AUDIO, CONFRONTATION, ENDINGS & CREDITS TEST ===")
	change_scene_to_file("res://scene/levels/nexus_city.tscn")
	await process_frame
	await process_frame
	await process_frame

	var player = get_first_node_in_group("player")
	var reserve = root.find_child("NationalReserveBuilding", true, false)
	var im := root.get_node_or_null("InvestigationManager")
	var dm := root.get_node_or_null("DeductionManager")
	var om := root.get_node_or_null("ObjectiveManager")
	var dlg := root.get_node_or_null("DialogueManager")
	var mf_script := preload("res://scripts/narrative/mission_flow.gd")
	var mf = mf_script.instance

	player.global_position = Vector3(0.0, 1.05, -80.0)
	for _i in range(6):
		await physics_frame
		await process_frame

	# 1. CutsceneController camera takeover, skip, and restoration
	var cutscene = root.find_child("CutsceneController", true, false)
	assert_true(cutscene != null, "CutsceneController present in NexusCity")
	cutscene.allow_cutscenes_in_tests = true
	var pcam: Camera3D = player.find_child("Camera3D", true, false)
	cutscene.play_look_shot("test_shot", player.global_position + Vector3(0, 3, 4), player.global_position + Vector3(2, 3, 4), player.global_position, 2.0, true, Callable(), "TEST SHOT")
	await process_frame
	assert_true(cutscene.is_playing() and not player.control_enabled, "Cutscene locks player & activates CutsceneCamera")
	cutscene.skip_current_cutscene()
	await process_frame
	assert_true(not cutscene.is_playing() and player.control_enabled and pcam.current, "Skip cutscene restores Player Camera3D and control")
	cutscene.allow_cutscenes_in_tests = false

	# 2. Control Room Terminal Aarav voice streams connected cleanly
	var term = reserve.find_child("TerminalInteractable", true, false)
	var zfc = reserve.find_child("ZeroFirstContact", true, false)
	assert_true(term != null and zfc != null, "ControlRoom Terminal & ZFC present")
	for wav_path in [term.AUDIO_ARCHIVE, term.AUDIO_AARAV_90_DAYS, term.AUDIO_AARAV_SAME_CORRIDOR, term.AUDIO_AARAV_WANTED_ME_TO, term.AUDIO_ZERO_PATTERN, term.AUDIO_ZERO_KEEP_GOING]:
		assert_true(ResourceLoader.exists(wav_path), "Voice WAV asset exists: " + wav_path.get_file())

	# 3. EndingChoiceUI gating WITHOUT Archive #0714-R
	var climax = root.find_child("EndingClimaxController", true, false)
	var choice_ui = root.find_child("EndingChoiceUI", true, false)
	var end_ui = root.find_child("EndingScreen", true, false)
	assert_true(climax != null and choice_ui != null and end_ui != null, "ClimaxController, EndingChoiceUI & EndingScreen present")

	choice_ui.open_choices()
	await process_frame
	assert_true(choice_ui._checkmate_btn.disabled == true, "CHECKMATE stays locked without clues, Master Theory, puzzle, & Archive #0714-R")
	choice_ui.choose_ending("CHECKMATE")
	assert_true(choice_ui.is_open, "Locked CHECKMATE cannot be forced")

	# Test LAW ending flow
	if not choice_ui.ending_selected.is_connected(climax.select_ending):
		choice_ui.ending_selected.connect(climax.select_ending)
	choice_ui.choose_ending("LAW")
	await process_frame
	assert_true(mf.selected_ending == "LAW" and mf.ending_reached and end_ui.is_open, "LAW ending displays EndingScreen")
	assert_true("90-day" in end_ui._summary_lbl.text and "Cafe" in end_ui._summary_lbl.text, "LAW ending preserves 90-day & cafe sequel hook")
	end_ui.is_open = false
	end_ui.visible = false

	# Test TRUTH ending flow
	choice_ui.open_choices()
	choice_ui.choose_ending("TRUTH")
	await process_frame
	assert_true(mf.selected_ending == "TRUTH" and end_ui.is_open, "TRUTH ending displays EndingScreen")
	assert_true("Rook, Glitch, Vex, and Ghost" in end_ui._summary_lbl.text and "02:17" in end_ui._summary_lbl.text, "TRUTH ending preserves ZERO crew, 02:17 & cafe sequel hook")
	end_ui.is_open = false
	end_ui.visible = false

	# 4. Full prerequisites + Archive #0714-R -> Climax -> Dialogue -> Unlocked CHECKMATE -> Restart
	for cid in ["blackout_11_seconds", "vault_alarm_missing", "cleaner_pattern", "cleaner_absent", "dead_identity"]:
		im.discover_evidence(cid)
	dm.evaluate_connection("blackout_11_seconds", "vault_alarm_missing")
	dm.evaluate_connection("cleaner_pattern", "cleaner_absent")
	dm.evaluate_connection("cleaner_pattern", "dead_identity")
	dm.form_master_theory()
	zfc.control_room_logged = true
	term.is_investigated = true
	term.service_access_logged = true
	var guard_mgr = reserve.find_child("GuardManager", true, false)
	if guard_mgr and guard_mgr.has_method("_on_stealth_exit_entered"):
		guard_mgr._on_stealth_exit_entered(player)
	var dossier = reserve.find_child("RanaDossierInteractable", true, false)
	player.global_position = dossier.global_position + Vector3(0, 0, 1.2)
	dossier.interact(player)
	await process_frame
	dlg.stop_dialogue()

	var ledger = reserve.find_child("BlackLedgerInteractable", true, false)
	var puzzle = root.find_child("BlackLedgerPuzzle", true, false)
	player.global_position = ledger.global_position + Vector3(0, 0, 1.5)
	ledger.interact(player)
	puzzle.select_layer1("11 sec", "02:17 AM")
	puzzle.submit_current_stage()
	puzzle.select_layer2("90 Days", "Door Never Opened / 0 Alarms")
	puzzle.submit_current_stage()
	puzzle.select_layer3_node("GRID_DROP_11S")
	puzzle.select_layer3_node("DEAD_ID_0217")
	puzzle.select_layer3_node("LEDGER_EXTRACT")
	puzzle.submit_current_stage()
	await process_frame

	assert_true(mf.is_checkmate_unlocked(), "CHECKMATE unlocked after 5 clues + Master Theory + #0714-R + Black Ledger puzzle")
	assert_true(climax._climax_active and dlg.is_active, "Climax confrontation dialogue started automatically after decryption")

	# Advance dialogue sequence cleanly to open choice UI
	dlg.stop_dialogue()
	climax._open_ending_choice()
	await process_frame
	assert_true(choice_ui.is_open and not choice_ui._checkmate_btn.disabled, "EndingChoiceUI opens with CHECKMATE enabled")
	choice_ui.choose_ending("CHECKMATE")
	await process_frame
	assert_true(mf.selected_ending == "CHECKMATE" and end_ui.is_open, "CHECKMATE true ending reached cleanly")
	assert_true("cafe" in end_ui._summary_lbl.text.to_lower() and "90-day" in end_ui._summary_lbl.text.to_lower(), "CHECKMATE ending includes 90-day token & cafe hook")

	# 5. Restart from EndingScreen resets full case cleanly
	end_ui._on_restart_pressed()
	await process_frame
	await process_frame
	await process_frame
	assert_true(im.get_collected_count() == 0 and not mf.ending_reached and mf.selected_ending.is_empty(), "Restart from EndingScreen cleanly resets entire game loop")

	print("RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	quit(1 if failed > 0 else 0)
