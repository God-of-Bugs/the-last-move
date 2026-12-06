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
	print("=== BATCH 3: BLACK LEDGER GATING & DECRYPTION PUZZLE TEST ===")
	change_scene_to_file("res://scene/levels/nexus_city.tscn")
	await process_frame
	await process_frame
	await process_frame

	var player = get_first_node_in_group("player")
	var reserve = root.find_child("NationalReserveBuilding", true, false)
	var im := root.get_node_or_null("InvestigationManager")
	var dm := root.get_node_or_null("DeductionManager")
	var om := root.get_node_or_null("ObjectiveManager")
	var mf_script := preload("res://scripts/narrative/mission_flow.gd")
	var mf = mf_script.instance

	player.global_position = Vector3(0.0, 1.05, -80.0)
	for _i in range(6):
		await physics_frame
		await process_frame

	var ledger = reserve.find_child("BlackLedgerInteractable", true, false)
	var dossier = reserve.find_child("RanaDossierInteractable", true, false)
	var zfc = reserve.find_child("ZeroFirstContact", true, false)
	var term = reserve.find_child("TerminalInteractable", true, false)
	var puzzle = root.find_child("BlackLedgerPuzzle", true, false)

	assert_true(ledger != null and puzzle != null and dossier != null and zfc != null and term != null, "Ledger, Puzzle UI, ZFC, Terminal, and Sealed Archive dossier present")

	var decrypt_signals: Array[int] = [0]
	ledger.decryption_completed.connect(func(_by): decrypt_signals[0] += 1)

	# 1. Premature interaction tests
	player.global_position = ledger.global_position + Vector3(0, 0, 1.5)
	ledger.interact(player)
	assert_true(not ledger._inspected and not puzzle.is_open, "0/5 clues: Black Ledger stays locked")

	for cid in ["blackout_11_seconds", "vault_alarm_missing", "cleaner_pattern", "cleaner_absent", "dead_identity"]:
		im.discover_evidence(cid)
	ledger.interact(player)
	assert_true(not ledger._inspected and not puzzle.is_open, "5/5 clues without Master Theory: Black Ledger stays locked")

	dm.evaluate_connection("blackout_11_seconds", "vault_alarm_missing")
	dm.evaluate_connection("cleaner_pattern", "cleaner_absent")
	dm.evaluate_connection("cleaner_pattern", "dead_identity")
	dm.form_master_theory()
	ledger.interact(player)
	assert_true(not ledger._inspected and not puzzle.is_open, "Master Theory without Control Room/Service Wing: Black Ledger stays locked")

	# 2. Optional Checkmate dossier clue
	player.global_position = dossier.global_position + Vector3(0, 0, 1.2)
	dossier.interact(player)
	await process_frame
	assert_true(mf.rana_dossier_discovered and dossier.is_collected, "Optional 15-year Rana dossier discovered cleanly")

	# 3. Satisfy Control Room + Service Access + Stealth prerequisites -> unlock Black Ledger
	zfc.control_room_logged = true
	term.is_investigated = true
	term.service_access_logged = true
	var guard_mgr = reserve.find_child("GuardManager", true, false)
	if guard_mgr and guard_mgr.has_method("_on_stealth_exit_entered"):
		guard_mgr._on_stealth_exit_entered(player)
	player.global_position = ledger.global_position + Vector3(0, 0, 1.5)
	ledger.interact(player)
	await process_frame
	assert_true(ledger._inspected and puzzle.is_open, "BlackLedgerInteractable opens puzzle once all prerequisites are met")

	# 4. Wrong puzzle inputs rejected cleanly
	puzzle.select_layer1("04 sec", "01:40 AM")
	assert_true(not puzzle.submit_current_stage() and puzzle.current_stage == 0, "Layer 1 rejects wrong parameters cleanly")
	puzzle.select_layer1("11 sec", "02:17 AM")
	assert_true(puzzle.submit_current_stage() and puzzle.current_stage == 1, "Layer 1 accepts 11 sec @ 02:17 AM")

	puzzle.select_layer2("30 Days", "Thermal Vault Cut / Alarm Active")
	assert_true(not puzzle.submit_current_stage() and puzzle.current_stage == 1, "Layer 2 rejects wrong telemetry cleanly")
	puzzle.select_layer2("90 Days", "Door Never Opened / 0 Alarms")
	assert_true(puzzle.submit_current_stage() and puzzle.current_stage == 2, "Layer 2 accepts 90 Days + unopened vault telemetry")

	puzzle.select_layer3_node("LEDGER_EXTRACT")
	puzzle.select_layer3_node("DEAD_ID_0217")
	puzzle.select_layer3_node("GRID_DROP_11S")
	assert_true(not puzzle.submit_current_stage() and not puzzle._selected_route_order.size() > 0, "Layer 3 rejects wrong routing order & resets choices cleanly")

	puzzle.select_layer3_node("GRID_DROP_11S")
	puzzle.select_layer3_node("DEAD_ID_0217")
	puzzle.select_layer3_node("LEDGER_EXTRACT")
	assert_true(puzzle.submit_current_stage(), "Layer 3 accepts canonical forensic execution order")
	await process_frame

	# Allow retry after wrong inputs & ensure puzzle completes exactly once
	assert_true(not puzzle.is_open and mf.puzzle_solved and ledger._decrypted, "Black Ledger puzzle completes cleanly and marks puzzle_solved")
	assert_true("CONFRONT ZERO" in om.get_current_objective(), "Objective advances to Black Ledger confrontation")
	ledger._on_puzzle_completed()
	assert_true(decrypt_signals[0] == 1, "Puzzle completion updates mission state & emits decryption_completed exactly once (%d)" % decrypt_signals[0])

	print("RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	quit(1 if failed > 0 else 0)
