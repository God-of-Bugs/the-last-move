## Focused regression test for Task 3.3.1: Staged Reserve Mount & Chunk Unload Lifecycle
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


func _verify_reserve_wirings(reserve_root: Node, label: String) -> void:
	var terminal := reserve_root.get_node_or_null("TerminalInteractable")
	var service_trig := reserve_root.get_node_or_null("ServiceAccessTrigger") as Area3D
	var guard_mgr := reserve_root.get_node_or_null("GuardManager")
	var stealth_cp := reserve_root.get_node_or_null("StealthCheckpointTrigger") as Area3D
	var stealth_exit := reserve_root.get_node_or_null("StealthExitTrigger") as Area3D
	var mission_ctrl := reserve_root.get_node_or_null("MissionController")
	var ledger_interact := reserve_root.find_child("BlackLedgerInteractable", true, false)
	var zfc := reserve_root.get_node_or_null("ZeroFirstContact")
	var entry_trig := reserve_root.get_node_or_null("EntranceGuardTrigger")
	var south_door := reserve_root.find_child("SouthEntranceSecurityDoor", true, false)
	var inside_guard := reserve_root.get_node_or_null("InsideGuard")

	assert_true(
		service_trig != null and terminal != null and service_trig.body_entered.is_connected(Callable(terminal, "_on_service_access_entered")),
		"%s: ServiceAccessTrigger.body_entered connected to ControlRoomTerminal" % label
	)
	assert_true(
		stealth_cp != null and guard_mgr != null and stealth_cp.body_entered.is_connected(Callable(guard_mgr, "_on_checkpoint_trigger_entered")),
		"%s: StealthCheckpointTrigger.body_entered connected to GuardManager" % label
	)
	assert_true(
		stealth_exit != null and guard_mgr != null and stealth_exit.body_entered.is_connected(Callable(guard_mgr, "_on_stealth_exit_entered")),
		"%s: StealthExitTrigger.body_entered connected to GuardManager" % label
	)
	assert_true(
		ledger_interact != null and mission_ctrl != null and ledger_interact.interacted.is_connected(Callable(mission_ctrl, "_on_black_ledger_inspected")),
		"%s: BlackLedgerInteractable.interacted connected to BlackoutMissionController" % label
	)
	assert_true(
		zfc != null and zfc.get("facility_voice_player") != null,
		"%s: ZeroFirstContact resolved Audio/FacilityVoicePlayer" % label
	)
	assert_true(
		entry_trig != null and south_door != null and south_door.door_opened.is_connected(Callable(entry_trig, "_on_south_door_opened")),
		"%s: SouthEntranceSecurityDoor.door_opened connected to EntranceGuardTrigger" % label
	)
	assert_true(
		entry_trig != null and inside_guard != null and entry_trig.get("_inside_guard") == inside_guard,
		"%s: EntranceGuardTrigger resolved InsideGuard" % label
	)

	# Re-running resolve hooks must not fail or duplicate signal connections
	for n in [entry_trig, zfc, terminal, guard_mgr, mission_ctrl]:
		if n and n.has_method("resolve_scene_references"):
			n.resolve_scene_references()
	assert_true(
		service_trig != null and terminal != null and service_trig.body_entered.is_connected(Callable(terminal, "_on_service_access_entered")),
		"%s: Post-mount re-resolution remains idempotent" % label
	)


func _test_standalone_playable() -> void:
	print("--- 1. Standalone blackout_playable.tscn ---")
	var err := change_scene_to_file("res://scene/levels/blackout_playable.tscn")
	assert_true(err == OK, "Standalone blackout_playable.tscn loads cleanly")
	await process_frame
	await process_frame
	_verify_reserve_wirings(current_scene, "Standalone")


func _test_streamed_mount_and_chunk_lifecycle() -> void:
	print("--- 2. Streamed NationalReserveBuilding + Chunk Lifecycle ---")
	var err := change_scene_to_file("res://scene/levels/nexus_city.tscn")
	assert_true(err == OK, "nexus_city.tscn loads cleanly")
	await process_frame
	await process_frame

	var city := current_scene as Node3D
	var player := get_first_node_in_group("player") as CharacterBody3D
	var reserve := city.find_child("NationalReserveBuilding", true, false)
	var streamer := city.get_node_or_null("NexusCityStreamer")
	assert_true(player != null and reserve != null and streamer != null, "NexusCity core nodes present")

	# Ensure threaded scene load settles, then step frame-by-frame to catch partial batch state
	for _i in range(4):
		await process_frame
	assert_true(not reserve.is_interior_mounted(), "Reserve starts unmounted at distant Hero spawn")

	# Move into Reserve streaming trigger zone cleanly without force_mount_interior()
	player.global_position = Vector3(0.0, 1.05, -40.0)
	var saw_pending_unmounted := false
	for _f in range(12):
		await process_frame
		if reserve.get("_mount_started") and not reserve.get("_pending_mount_batches").is_empty():
			if not reserve.is_interior_mounted():
				saw_pending_unmounted = true
		if reserve.is_interior_mounted():
			break

	assert_true(saw_pending_unmounted, "is_interior_mounted() stays false while staged batches are still pending")
	assert_true(reserve.is_interior_mounted(), "Reserve reaches mounted=true after final batch completes")
	assert_true(reserve.get("_pending_mount_batches").is_empty(), "No pending batches remain once mounted=true")

	var bank := reserve.get("_bank_instance") as Node
	assert_true(bank != null, "Streamed blackout_playable instance present")
	_verify_reserve_wirings(bank, "Streamed")

	# Verify Issue 5: staggered chunk unload clears colliders & street_lights, avoids duplicates on backtrack
	streamer.force_update_streaming(Vector3(0.0, 1.05, 0.0))
	await process_frame
	var loaded_at_0: int = streamer.get("_loaded_chunks").size()
	assert_true(loaded_at_0 == 9, "force_update_streaming spawns exact 3x3=9 chunks (got %d)" % loaded_at_0)

	# Step across chunk boundary (0,0) -> (0,-1) to queue 3 old chunks for staggered unload
	player.global_position = Vector3(0.0, 1.05, -42.0)
	await process_frame # triggers _sync_chunks_around staggered + pops 1 of 3 unloads

	var pending_unloads: Array = streamer.get("_pending_unload_chunks")
	assert_true(not pending_unloads.is_empty(), "Staggered boundary crossing queues chunks into _pending_unload_chunks")
	var off_tree_all := true
	for unode in pending_unloads:
		if is_instance_valid(unode) and unode.is_inside_tree():
			off_tree_all = false
	assert_true(off_tree_all, "Queued unload chunks are detached from SceneTree (no active colliders)")

	var pending_set := {}
	for unode in pending_unloads:
		pending_set[unode] = true
	var stale_light := false
	for sl in get_nodes_in_group("street_lights"):
		var cur: Node = sl
		while cur != null:
			if pending_set.has(cur):
				stale_light = true
				break
			cur = cur.get_parent()
		if stale_light:
			break
	assert_true(not stale_light, "No stale street_lights group members exist in _pending_unload_chunks")

	# Fast backtrack back into (0, 0) while unloads/spawns are pending -> no duplicate CityChunk names
	player.global_position = Vector3(0.0, 1.05, 0.0)
	for _i in range(12):
		await process_frame
	var loaded_names := {}
	var has_dup := false
	for ch in streamer.get_children():
		if loaded_names.has(ch.name):
			has_dup = true
		loaded_names[ch.name] = true
	assert_true(not has_dup, "Fast backtracking reuses chunks cleanly without duplicate CityChunk children")

	streamer.force_update_streaming(Vector3(0.0, 1.05, 0.0))
	assert_true(streamer.get("_pending_unload_chunks").is_empty(), "force_update_streaming clears _pending_unload_chunks")


func _test_force_mount_interior() -> void:
	print("--- 3. force_mount_interior() Fresh Boot ---")
	var err := change_scene_to_file("res://scene/levels/nexus_city.tscn")
	assert_true(err == OK, "nexus_city.tscn reloads cleanly for force_mount check")
	await process_frame

	var city := current_scene as Node3D
	var reserve := city.find_child("NationalReserveBuilding", true, false)
	reserve.force_mount_interior()
	assert_true(reserve.is_interior_mounted(), "force_mount_interior() synchronously sets mounted=true")
	var bank := reserve.get("_bank_instance") as Node
	assert_true(bank != null and reserve.get("_pending_mount_batches").is_empty(), "force_mount_interior() flushes all batches")
	_verify_reserve_wirings(bank, "ForceMount")


func _init() -> void:
	print("\n=== STAGED RESERVE MOUNT & CHUNK UNLOAD LIFECYCLE TEST ===")
	await _test_standalone_playable()
	await _test_streamed_mount_and_chunk_lifecycle()
	await _test_force_mount_interior()
	print("\nLIFECYCLE RESULTS: %d PASSED, %d FAILED" % [passed, failed])
	quit(1 if failed > 0 else 0)
