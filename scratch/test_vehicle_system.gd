## test_vehicle_system.gd — Phase 1 Verification for Aarav's Personal Vehicle (DetectiveSedan)
extends SceneTree

var _passed := 0
var _failed := 0


func _init() -> void:
	print("\n=================================================================")
	print("THE LAST MOVE — AARAV'S PERSONAL VEHICLE (PHASE 1) VALIDATION")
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
	_assert(change_scene_to_file(main_scene) == OK, "nexus_city.tscn loads cleanly")
	await process_frame
	await process_frame
	await physics_frame

	var city := current_scene as Node3D
	var player := get_first_node_in_group("player") as CharacterBody3D
	var sedan := city.get_node_or_null("DetectiveSedan") as CharacterBody3D
	var streamer := city.get_node_or_null("NexusCityStreamer")

	_assert(player != null and sedan != null, "Player & DetectiveSedan both present in NexusCity")
	_assert(sedan.global_position.y >= -0.08 and sedan.global_position.y <= 0.12,
		"DetectiveSedan grounded cleanly on asphalt road (y=%.3f)" % sedan.global_position.y)

	# Verify centerline X=0 remains clear for street traffic / corridor check
	var space := city.get_world_3d().direct_space_state
	var q_center := PhysicsRayQueryParameters3D.create(Vector3(0.0, 0.8, 22.0), Vector3(0.0, 0.8, 6.0))
	_assert(space.intersect_ray(q_center).is_empty(), "Hero Street centerline X=0.0 remains clear next to parked car")

	# Walk Aarav next to driver door (-3.9, 1.05, 14.5) and verify Interactable detection + LOS
	player.global_position = Vector3(-3.95, 1.05, 14.5)
	for _i in range(4):
		await physics_frame
		await process_frame
	_assert(player.current_interactable != null and player.current_interactable.prompt_text == "Enter Vehicle",
		"Interactable detected at driver door with prompt: '%s'" % (player.current_interactable.prompt_text if player.current_interactable else ""))
	_assert(player.prompt_label.text == "[E] Enter Vehicle", "HUD prompt shows '[E] Enter Vehicle'")

	# Enter vehicle via existing Interactable framework
	player.current_interactable.interact(player)
	await process_frame
	_assert(sedan.is_occupied, "Player entered DetectiveSedan cleanly")
	_assert(not player.visible and not player.control_enabled, "Player hidden and on-foot movement disabled while driving")
	_assert(player.prompt_label.text == "", "On-foot interaction prompt clears immediately while driving")
	_assert(sedan.cam != null and sedan.cam.current, "Vehicle third-person follow camera active")
	_assert(sedan.drive_hud != null and sedan.drive_hud.visible, "Vehicle driving HUD visible while inside")

	# Forward acceleration test (W)
	var start_z := sedan.global_position.z
	Input.action_press("move_forward")
	for _f in range(55):
		await physics_frame
		await process_frame
	Input.action_release("move_forward")
	_assert(sedan.get_forward_speed() > 4.0 and sedan.global_position.z < start_z - 2.0,
		"Forward acceleration advances car cleanly (speed=%.1f m/s, dz=%.1fm)" % [sedan.get_forward_speed(), sedan.global_position.z - start_z])
	_assert(player.global_position.distance_to(sedan.global_position) < 2.0,
		"Hidden player syncs to vehicle position for chunk streaming & HUD")

	# Exit while driving fast must be blocked safely
	_assert(not sedan.attempt_exit(), "Exit safely blocked while moving above max_exit_speed")
	_assert(sedan.is_occupied, "Player remains inside car after blocked fast-exit")

	# Steering test (A = steer left)
	var start_yaw := sedan.rotation.y
	Input.action_press("move_forward")
	Input.action_press("move_left")
	for _f in range(30):
		await physics_frame
		await process_frame
	Input.action_release("move_left")
	Input.action_release("move_forward")
	_assert(absf(sedan.rotation.y - start_yaw) > 0.08,
		"Steering rotates car smoothly while moving (dyaw=%.3f rad)" % (sedan.rotation.y - start_yaw))

	# Handbrake + Reverse test (Space, then S)
	Input.action_press("handbrake")
	for _f in range(45):
		await physics_frame
		await process_frame
	Input.action_release("handbrake")
	_assert(absf(sedan.get_forward_speed()) < 0.3,
		"Handbrake brings vehicle to crisp stop (speed=%.2f m/s)" % sedan.get_forward_speed())

	Input.action_press("move_back")
	for _f in range(35):
		await physics_frame
		await process_frame
	Input.action_release("move_back")
	_assert(sedan.get_forward_speed() < -1.0,
		"Reverse throttle moves car backward cleanly (speed=%.2f m/s)" % sedan.get_forward_speed())

	# Stop completely and verify safe exit
	Input.action_press("handbrake")
	for _f in range(35):
		await physics_frame
		await process_frame
	Input.action_release("handbrake")

	sedan.rotation.y = 0.0
	sedan.global_position = Vector3(-2.65, 0.02, -52.0)
	streamer.force_update_streaming(sedan.global_position)
	await physics_frame
	await process_frame

	_assert(sedan.attempt_exit(), "Exit succeeds when vehicle is stationary")
	await process_frame
	await physics_frame
	var p_cam := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	_assert(not sedan.is_occupied and player.visible and player.control_enabled,
		"Player restored on foot and visible after exiting")
	_assert(p_cam != null and p_cam.current, "Player camera restored after exiting vehicle")
	_assert(player.global_position.distance_to(sedan.global_position) >= 1.1 and player.global_position.y >= 0.8 and player.global_position.y <= 1.3 and sedan.global_position.y >= -0.08 and sedan.global_position.y <= 0.25,
		"Player & car remain grounded cleanly after exit (player=%s, sedan=%s)" % [str(player.global_position), str(sedan.global_position)])

	# Collision check: drive nose-first into West building facade (-9.5, 14.5) and verify no tunneling
	sedan.rotation.y = PI * 0.5  # Face West (-X)
	sedan.global_position = Vector3(-4.0, 0.20, 14.5)
	streamer.force_update_streaming(sedan.global_position)
	await physics_frame
	sedan.enter_vehicle(player)
	Input.action_press("move_forward")
	for _f in range(55):
		await physics_frame
		await process_frame
	Input.action_release("move_forward")
	_assert(sedan.global_position.x > -10.5, "Vehicle collides solidly with building walls without tunneling (x=%.2f)" % sedan.global_position.x)
	sedan._forward_speed = 0.0
	sedan.attempt_exit()
	await physics_frame

	# Chunk streaming stability check: leave car parked in (0,0) and teleport far away to (192, 0)
	sedan.global_position = Vector3(-2.65, 0.02, 14.5)
	sedan.rotation = Vector3.ZERO
	player.global_position = Vector3(192.0, 1.05, 0.0)
	streamer.force_update_streaming(player.global_position)
	for _f in range(25):
		await physics_frame
		await process_frame
	_assert(sedan.global_position.y >= -0.1 and sedan.global_position.y <= 0.3,
		"Empty car parked outside active chunk ring remains stable (y=%.3f)" % sedan.global_position.y)

	print("\n=================================================================")
	print("VEHICLE SYSTEM RESULTS: %d PASSED, %d FAILED" % [_passed, _failed])
	print("=================================================================\n")
	quit(1 if _failed > 0 else 0)
