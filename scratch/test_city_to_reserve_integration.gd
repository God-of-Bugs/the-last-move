## test_city_to_reserve_integration.gd — Continuous Physical World Verification
## Verifies Hero Street -> Financial Avenue -> Reserve Forecourt -> South Entrance Gate ->
## Main Hall -> Vault Airlock -> Vault Door -> Inner Vault -> Control Room -> Server Wing
## INSIDE ONE CONTINUOUS NEXUS CITY SCENE (zero teleportation, zero duplicate Player/UI).
extends SceneTree

const Layout := preload("res://scene/nexus_street/scripts/nexus_city_layout.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	print("\n=================================================================")
	print("THE LAST MOVE — CONTINUOUS WORLD INTEGRATION VALIDATION")
	print("=================================================================")
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		printerr("  [FAIL] ", msg)


func _run_all() -> void:
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	_assert(main_scene == "res://scene/levels/nexus_city.tscn", "F5 main_scene is nexus_city.tscn")

	var err := change_scene_to_file(main_scene)
	_assert(err == OK, "nexus_city.tscn boots as active current_scene")
	await process_frame
	await process_frame
	await physics_frame

	var city := current_scene as Node3D
	_assert(city != null and city.name == "NexusCity", "NexusCity active")
	_assert(get_nodes_in_group("player").size() == 1, "Single Player in world (no duplicate player)")

	var player := get_first_node_in_group("player") as CharacterBody3D
	var streamer := city.get_node_or_null("NexusCityStreamer")
	var reserve := city.get_node_or_null("NationalReserveBuilding") as Node3D
	_assert(reserve != null, "NationalReserveBuilding present inside NexusCity")
	_assert(reserve.global_position.distance_to(Layout.NATIONAL_RESERVE_BUILDING_ORIGIN) < 0.05,
		"Reserve positioned at %s" % str(reserve.global_position))

	# Verify interior lazy-streams (unmounted at Hero Spawn Z=18, mounts on approaching Z <= -30)
	_assert(not reserve.is_interior_mounted(), "Reserve interior unmounted at distant Hero Spawn (0,0) for performance")

	# Simulate continuous Hero Street walk across Z=-6 -> -38 so chunk-order guard grounding is stress-tested!
	for z_walk in [-6.0, -15.0, -25.0, -38.0]:
		player.global_position = Vector3(-5.8, 1.05, z_walk)
		streamer.force_update_streaming(player.global_position)
		for _f in range(25):
			await physics_frame
			await process_frame

	_assert(reserve.is_interior_mounted(), "Reserve interior mounted cleanly when entering Financial Avenue (Z=-38)")
	_assert(get_nodes_in_group("player").size() == 1, "Still exactly 1 Player after Reserve interior mount")

	var ext_guard := reserve.find_child("ExteriorGuard", true, false) as CharacterBody3D
	_assert(ext_guard != null and ext_guard.is_visible_in_tree(), "South Gate ExteriorGuard restored and visible")
	_assert(ext_guard != null and ext_guard.global_position.y >= 0.05 and ext_guard.global_position.y <= 0.30,
		"ExteriorGuard grounded at South Gate forecourt (pos=%s)" % str(ext_guard.global_position if ext_guard else Vector3.ZERO))
	var guard_world_scale := ext_guard.global_transform.basis.get_scale() if ext_guard else Vector3.ZERO
	_assert(ext_guard != null and guard_world_scale.distance_to(Vector3.ONE) < 0.05,
		"ExteriorGuard scaled at 1:1 human proportions (%s)" % str(guard_world_scale))
	if ext_guard:
		var greeted_lines: Array[String] = []
		ext_guard.player_greeted.connect(func(msg: String): greeted_lines.append(msg), CONNECT_ONE_SHOT)
		ext_guard.interact(player)
		_assert(not greeted_lines.is_empty() and "blackout lockdown" in greeted_lines[0], "ExteriorGuard interactive lockdown greeting works")

	# Verify continuous solid floor probes from Forecourt -> MainHall -> Vault -> Control Room -> ServerWing
	player.global_position = Vector3(0.0, 1.05, -116.5)
	streamer.force_update_streaming(player.global_position)
	await process_frame
	await process_frame
	await physics_frame

	var space: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var excl: Array[RID] = [player.get_rid()]
	var ground_probes := [
		{"pos": Vector3(0.0, 2.0, -108.0), "label": "Reserve South Forecourt Walkway"},
		{"pos": Vector3(0.0, 2.0, -116.5), "label": "Reserve Plaza Threshold"},
		{"pos": reserve.to_global(Vector3(0.0, 2.0, 8.0)), "label": "Main Hall Marble Floor"},
		{"pos": reserve.to_global(Vector3(-17.0, 2.0, 8.0)), "label": "Vault Wing Airlock"},
		{"pos": reserve.to_global(Vector3(-23.0, 2.0, 8.0)), "label": "Inner Vault Chamber"},
		{"pos": reserve.to_global(Vector3(-4.0, 2.0, -24.0)), "label": "Control Room Floor"},
		{"pos": reserve.to_global(Vector3(19.0, 2.0, -11.5)), "label": "Server Wing Floor"},
	]
	for gp in ground_probes:
		var q := PhysicsRayQueryParameters3D.create(gp["pos"], gp["pos"] + Vector3(0, -3.5, 0))
		q.exclude = excl
		var hit: Dictionary = space.intersect_ray(q)
		_assert(not hit.is_empty() and hit.position.y >= 0.0 and hit.position.y <= 0.3,
			"Solid continuous floor at %s (y=%.3f)" % [gp["label"], hit.get("position", Vector3(0,-99,0)).y])

	# Verify ALL surrounding perimeter avenues & roads are 100% unobstructed by Reserve/Vault/Service wings
	for road_ray in [
		{"a": Vector3(-32.0, 1.8, -90.0), "b": Vector3(-32.0, 1.8, -162.0), "label": "West Perimeter Road (past VaultWing)"},
		{"a": Vector3(32.0, 1.8, -90.0), "b": Vector3(32.0, 1.8, -162.0), "label": "East Perimeter Road (past ServerWing)"},
		{"a": Vector3(-34.0, 1.8, -96.0), "b": Vector3(34.0, 1.8, -96.0), "label": "South E-W Cross Avenue (in front of Forecourt)"},
		{"a": Vector3(-34.0, 1.8, -160.0), "b": Vector3(34.0, 1.8, -160.0), "label": "North E-W Ring Road (behind ControlRoom)"},
	]:
		var rq := PhysicsRayQueryParameters3D.create(road_ray["a"], road_ray["b"])
		rq.collision_mask = 1
		var rhit: Dictionary = space.intersect_ray(rq)
		_assert(rhit.is_empty(), "Clear unobstructed road: %s" % road_ray["label"])

	# Verify physical South Entrance gate blocks entry until ExteriorBiometricReader clears
	var south_gate := reserve.find_child("SouthEntranceSecurityDoor", true, false)
	var ext_scanner := reserve.find_child("ExteriorBiometricReader", true, false)
	_assert(south_gate != null and ext_scanner != null, "SouthEntranceSecurityDoor & ExteriorBiometricReader present inside city Reserve")
	_assert(not south_gate.is_open and south_gate.is_locked, "South entrance physically locked from street")

	var gate_south := reserve.to_global(Vector3(0.0, 1.5, 22.0))
	var gate_north := reserve.to_global(Vector3(0.0, 1.5, 18.0))
	var q_locked := PhysicsRayQueryParameters3D.create(gate_south, gate_north)
	q_locked.collision_mask = 1
	var hit_locked: Dictionary = space.intersect_ray(q_locked)
	_assert(not hit_locked.is_empty(), "Closed South Entrance door physically blocks entry into Main Hall")

	# Unlock via ExteriorBiometricReader -> doorway opens continuously into MainHall
	_assert(ext_scanner.evaluate_authorization(), "ExteriorBiometricReader authorizes Aarav")
	ext_scanner._handle_access_granted()
	south_gate._on_open_finished()
	await physics_frame
	var hit_open: Dictionary = space.intersect_ray(q_locked)
	_assert(hit_open.is_empty(), "Open South Entrance doorway allows continuous physical walk into Main Hall")

	# Verify Investigation, Deduction, Vault Door Lock, Master Theory, Guard & BlackLedgerCore in same city scene
	var im := root.get_node_or_null("InvestigationManager")
	var dm := root.get_node_or_null("DeductionManager")
	var om := root.get_node_or_null("ObjectiveManager")
	var vault_door := reserve.find_child("VaultSecurityDoor", true, false)
	var card_reader := reserve.find_child("CardReader", true, false)
	var guard := reserve.find_child("Guard", true, false) as CharacterBody3D
	var guard_mgr := reserve.find_child("GuardManager", true, false)
	var ledger_interact := reserve.find_child("BlackLedgerInteractable", true, false) as Interactable

	_assert(vault_door != null and not vault_door.is_open and vault_door.is_locked, "Inner VaultSecurityDoor starts closed & locked")
	vault_door._on_interacted(player)
	_assert(not vault_door.is_open, "VaultSecurityDoor stays locked prior to dead_identity")

	im.discover_evidence("dead_identity")
	_assert(card_reader != null and card_reader.evaluate_authorization(), "Portal_VaultWing CardReader accepts dead_identity")
	vault_door._on_interacted(player)
	_assert(not vault_door.is_locked and vault_door.is_animating, "VaultSecurityDoor unlocks with dead_identity clearance")

	for cid in ["blackout_11_seconds", "vault_alarm_missing", "cleaner_pattern", "cleaner_absent"]:
		im.discover_evidence(cid)
	_assert(im.is_investigation_complete(), "All 5 forensic clues collected in Reserve inside Nexus City")

	dm.evaluate_connection("blackout_11_seconds", "vault_alarm_missing")
	dm.evaluate_connection("cleaner_pattern", "cleaner_absent")
	dm.evaluate_connection("cleaner_pattern", "dead_identity")
	_assert(dm.can_form_master_theory() and dm.form_master_theory(), "All 3 deductions & Master Theory solved")

	# Verify Guard patrol target world-space transform & GuardManager checkpoint world transform
	_assert(guard != null and guard.global_position.z < -100.0, "Stealth Guard positioned inside City Reserve (%s)" % str(guard.global_position if guard else Vector3.ZERO))
	_assert(guard_mgr != null and guard_mgr._checkpoint_reset_world_pos.z < -100.0, "GuardManager checkpoint reset resolved in Reserve world coords")

	var expected_ledger := reserve.to_global(Vector3(19.0, 1.1, -15.8))
	_assert(ledger_interact != null and ledger_interact.global_position.distance_to(expected_ledger) < 0.8,
		"BlackLedgerInteractable positioned in Server Wing inside City (%s)" % str(ledger_interact.global_position if ledger_interact else Vector3.ZERO))
	player.global_position = ledger_interact.global_position + Vector3(0, 0, 1.5)
	# Premature interaction before Control Room & Service Access must stay gated
	ledger_interact.interact(player)
	_assert(not ledger_interact._inspected, "BlackLedgerInteractable stays gated before Control Room & Service Access")
	# Advance required Control Room + Service Access flags, then unlock Black Ledger
	var zfc := reserve.find_child("ZeroFirstContact", true, false)
	var term := reserve.find_child("TerminalInteractable", true, false)
	if zfc:
		zfc.control_room_logged = true
	if term:
		term.is_investigated = true
		term.service_access_logged = true
	if guard_mgr and guard_mgr.has_method("_on_stealth_exit_entered"):
		guard_mgr._on_stealth_exit_entered(player)
	ledger_interact.interact(player)
	_assert(ledger_interact._inspected and "BLACK LEDGER" in om.get_current_objective(), "Black Ledger objective updates inside continuous world after prerequisites")

	print("\n=================================================================")
	print("CONTINUOUS WORLD RESULTS: %d PASSED, %d FAILED" % [_passed, _failed])
	print("=================================================================\n")
	quit(1 if _failed > 0 else 0)
