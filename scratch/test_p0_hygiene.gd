## test_p0_hygiene.gd — Focused P0 Gameplay Hygiene Regression Checks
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
	print("=== P0 GAMEPLAY HYGIENE REGRESSION SUITE ===")
	call_deferred("_run_all")


func _run_all() -> void:
	change_scene_to_file("res://scene/levels/nexus_city.tscn")
	await process_frame
	await process_frame
	await physics_frame

	var city := current_scene as Node3D
	var player := get_first_node_in_group("player") as CharacterBody3D
	var sedan := city.get_node_or_null("DetectiveSedan") as CharacterBody3D
	var nav := city.find_child("NavigationHUD", true, false)
	var board := city.find_child("EvidenceBoard", true, false)
	var clog := city.find_child("CaseLog", true, false)
	var pause_menu := city.find_child("PauseMenu", true, false)
	var lighting := city.get_node_or_null("StreetLightingController")
	var inspect_modal := city.find_child("InspectionModal", true, false)
	var reserve := city.get_node_or_null("NationalReserveBuilding") as Node3D
	var om := root.get_node_or_null("ObjectiveManager")
	var im := root.get_node_or_null("InvestigationManager")
	var dm := root.get_node_or_null("DeductionManager")

	assert_true(city != null and player != null and sedan != null, "NexusCity, Player & DetectiveSedan loaded")

	# ── 1. M / B / Tab while seated in DetectiveSedan ────────────────────────
	sedan.enter_vehicle(player)
	await process_frame
	assert_true(sedan.is_occupied and not player.control_enabled, "Vehicle entered cleanly; player control disabled")
	assert_true(not player.is_physics_processing(), "Player physics remain disabled while seated")

	var ev_m := InputEventAction.new()
	ev_m.action = "toggle_map"
	ev_m.pressed = true
	nav._unhandled_input(ev_m)
	await process_frame
	assert_true(nav.is_map_open and paused, "[M] NavigationHUD map opens while seated in vehicle")
	assert_true(not player.is_physics_processing() and not player.control_enabled, "Player stays disabled while map open in vehicle")

	# ── 7. Reserve chunk label while waypoint inactive ───────────────────────
	var prev_wp: Dictionary = om.get_waypoint()
	om.clear_waypoint()
	nav._update_navigation_math()
	assert_true(nav.map_target_label.text == "Reserve Entrance: (0, -2)",
		"NavigationHUD fallback Reserve chunk label shows (0, -2) (got '%s')" % nav.map_target_label.text)
	if prev_wp.get("active", false):
		om.set_waypoint(prev_wp["world_pos"], prev_wp["label"])
	nav.close_map()
	await process_frame

	var ev_b := InputEventAction.new()
	ev_b.action = "evidence_board"
	ev_b.pressed = true
	board._unhandled_input(ev_b)
	await process_frame
	assert_true(board.is_open and paused, "[B] EvidenceBoard opens while seated in vehicle")
	board.close_board()
	await process_frame

	var ev_tab := InputEventAction.new()
	ev_tab.action = "case_log"
	ev_tab.pressed = true
	clog._unhandled_input(ev_tab)
	await process_frame
	assert_true(clog.is_open and paused, "[Tab] CaseLog opens while seated in vehicle")
	clog.close_log()
	await process_frame

	# ── 2. Esc opens PauseMenu while driving ─────────────────────────────────
	var ev_esc := InputEventAction.new()
	ev_esc.action = "ui_cancel"
	ev_esc.pressed = true
	# Simulate sedan receiving input before PauseMenu would inspect; sedan must not swallow it
	sedan._unhandled_input(ev_esc)
	pause_menu._unhandled_input(ev_esc)
	await process_frame
	assert_true(pause_menu.is_open and paused, "[Esc] opens PauseMenu while driving DetectiveSedan")
	pause_menu.close_pause()
	await process_frame
	assert_true(not pause_menu.is_open and not paused and sedan.is_occupied, "Closing PauseMenu keeps vehicle occupied cleanly")

	# Exit vehicle cleanly for remaining checks
	sedan._exit_vehicle_at(Transform3D(Basis.IDENTITY, Vector3(-5.8, 1.05, 18.0)))
	await process_frame

	# ── 4. Debug lighting keys disabled in normal gameplay ───────────────────
	assert_true(lighting != null and lighting.current_preset == lighting.Preset.NIGHT, "Initial lighting preset is NIGHT")
	for k in [KEY_2, KEY_3, KEY_4]:
		var kev := InputEventKey.new()
		kev.keycode = k
		kev.pressed = true
		lighting._input(kev)
	assert_true(lighting.current_preset == lighting.Preset.NIGHT, "KEY_2/3/4 do not switch lighting preset in normal gameplay")

	# ── 5. Mouse-mode restoration (CaseLog, InspectionModal, BlackLedgerPuzzle) ─
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clog.open_log()
	await process_frame
	clog.close_log()
	await process_frame
	assert_true(clog.prev_mouse_mode == Input.MOUSE_MODE_VISIBLE and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
		"CaseLog captures and restores previous mouse mode instead of hardcoding CAPTURED")

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var test_lines: Array[String] = ["LINE 1"]
	inspect_modal.open_inspection("TEST LOG", test_lines, "Note", "", "Test", player)
	await process_frame
	inspect_modal.close_inspection()
	await process_frame
	assert_true(inspect_modal._prev_mouse_mode == Input.MOUSE_MODE_VISIBLE and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
		"InspectionModal captures and restores previous mouse mode instead of hardcoding CAPTURED")

	# ── 3 & 6. Mount Reserve: test ZERO lighting isolation & stealth bypass ───
	reserve.force_mount_interior()
	await process_frame
	await physics_frame

	var city_dir := city.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	var city_env := city.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var orig_city_dir_e := city_dir.light_energy
	var orig_city_amb_e := city_env.environment.ambient_light_energy

	var zfc := reserve.find_child("ZeroFirstContact", true, false)
	assert_true(zfc != null and zfc.dir_light == null and zfc.world_env == null,
		"ZeroFirstContact does not bind NexusCity global DirectionalLight3D or WorldEnvironment")

	var int_light_sample: Light3D = zfc._interior_lights[0]["light"] if not zfc._interior_lights.is_empty() else null
	var orig_int_e: float = float(zfc._interior_lights[0]["energy"]) if not zfc._interior_lights.is_empty() else 0.0

	zfc._execute_blackout()
	assert_true(is_equal_approx(city_dir.light_energy, orig_city_dir_e) and is_equal_approx(city_env.environment.ambient_light_energy, orig_city_amb_e),
		"ZERO blackout leaves NexusCity global outdoor directional & ambient energy unchanged")
	zfc._on_narrative_sequence_complete()
	assert_true(int_light_sample == null or is_equal_approx(int_light_sample.light_energy, orig_int_e),
		"Reserve interior lighting restores exact original energy after ZERO sequence")

	# BlackLedgerPuzzle mouse capture verification
	var puzzle := city.find_child("BlackLedgerPuzzle", true, false)
	if puzzle:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		puzzle.open_puzzle(player)
		assert_true(puzzle._prev_mouse_mode == Input.MOUSE_MODE_VISIBLE, "BlackLedgerPuzzle records _prev_mouse_mode on open")
		puzzle.abort_puzzle()

	# ── 6. South Server stealth bypass rejected ──────────────────────────────
	for cid in ["blackout_11_seconds", "vault_alarm_missing", "cleaner_pattern", "cleaner_absent", "dead_identity"]:
		im.discover_evidence(cid)
	dm.evaluate_connection("blackout_11_seconds", "vault_alarm_missing")
	dm.evaluate_connection("cleaner_pattern", "cleaner_absent")
	dm.evaluate_connection("cleaner_pattern", "dead_identity")
	dm.form_master_theory()

	var term := reserve.find_child("TerminalInteractable", true, false)
	var guard_mgr := reserve.find_child("GuardManager", true, false)
	var ledger := reserve.find_child("BlackLedgerInteractable", true, false)
	zfc.control_room_logged = true
	term.is_investigated = true
	term.service_access_logged = true
	assert_true(not bool(guard_mgr.get("_stealth_complete")), "GuardManager._stealth_complete is false prior to StealthExitTrigger")

	player.global_position = ledger.global_position + Vector3(0.0, 0.0, 1.5)
	var missing: Array[String] = ledger.get_missing_prerequisites()
	assert_true(not missing.is_empty(), "BlackLedgerTerminal rejects access when only service_access_logged is true (stealth incomplete)")

	ledger.interact(player)
	await process_frame
	assert_true(not ledger._inspected and (puzzle == null or not puzzle.is_open),
		"Interacting with BlackLedgerTerminal stays blocked without verified stealth completion")
	assert_true(not bool(guard_mgr.get("_stealth_complete")),
		"Interacting with BlackLedgerTerminal does not silently mark _stealth_complete=true")

	guard_mgr._on_stealth_exit_entered(player)
	assert_true(ledger.are_prerequisites_met(), "Verified StealthExitTrigger completion unlocks BlackLedgerTerminal")

	print("P0 HYGIENE RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	quit(1 if failed > 0 else 0)
