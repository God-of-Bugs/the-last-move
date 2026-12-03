## ExteriorCheckpointTrigger — One-time formal security checkpoint dialogue with ExteriorGuard
## Triggers when Detective Aarav reaches the Reserve exterior security line before the gate opens.
extends Area3D

signal checkpoint_dialogue_started()
signal checkpoint_dialogue_completed()

const DialogueManagerScript := preload("res://scripts/narrative/dialogue_manager.gd")

var has_triggered: bool = false
var _in_progress: bool = false

var _player_node: Node3D = null
var _ext_guard: CharacterBody3D = null
var _south_door: Node = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_resolve_scene_refs()
	call_deferred("_resolve_scene_refs")


func _resolve_scene_refs() -> void:
	var reserve_root := get_parent()
	if not reserve_root:
		return
	if not _ext_guard:
		_ext_guard = reserve_root.get_node_or_null("ExteriorGuard") as CharacterBody3D
	if not _south_door:
		_south_door = reserve_root.find_child("SouthEntranceSecurityDoor", true, false)


func is_in_progress() -> bool:
	return _in_progress


func _is_valid_active_player(body: Node) -> bool:
	if not body or not (body is Node3D):
		return false
	if not (body.is_in_group("player") or body.name == "Player"):
		return false
	if "control_enabled" in body and not body.control_enabled:
		return false
	if "visible" in body and not body.visible:
		return false
	return true


func _can_trigger() -> bool:
	if has_triggered or _in_progress:
		return false
	_resolve_scene_refs()
	# Do not trigger if gate is already opening/open, or if InsideGuard sequence / another dialogue is active.
	if _south_door and (bool(_south_door.get("is_open")) or bool(_south_door.get("is_animating"))):
		return false
	var reserve_root := get_parent()
	if reserve_root:
		var entrance_trig := reserve_root.get_node_or_null("EntranceGuardTrigger")
		if entrance_trig and (bool(entrance_trig.get("has_triggered")) or bool(entrance_trig.get("_in_progress"))):
			return false
	var dm = DialogueManagerScript.instance
	if dm and dm.has_method("is_dialogue_active") and dm.is_dialogue_active():
		return false
	return true


func _on_body_entered(body: Node3D) -> void:
	if not _is_valid_active_player(body):
		return
	if not _can_trigger():
		return
	trigger_checkpoint_dialogue(body)


func _physics_process(_delta: float) -> void:
	# Handles case where Aarav exits the Detective Sedan directly inside the checkpoint zone.
	if has_triggered or _in_progress:
		return
	for body in get_overlapping_bodies():
		if _is_valid_active_player(body) and _can_trigger():
			trigger_checkpoint_dialogue(body)
			return


func trigger_checkpoint_dialogue(player_node: Node) -> void:
	if not _can_trigger():
		return

	_resolve_scene_refs()
	has_triggered = true
	_in_progress = true
	_player_node = player_node as Node3D
	checkpoint_dialogue_started.emit()

	if _player_node and _player_node.has_method("set_player_control_enabled"):
		_player_node.set_player_control_enabled(false)

	if _ext_guard and is_instance_valid(_ext_guard) and _player_node:
		if _ext_guard.has_method("set_face_world_target"):
			_ext_guard.set_face_world_target(_player_node.global_position)
		if DisplayServer.get_name() == "headless":
			var look_pt := _player_node.global_position
			look_pt.y = _ext_guard.global_position.y
			if _ext_guard.global_position.distance_to(look_pt) > 0.2:
				_ext_guard.look_at(look_pt, Vector3.UP)
		_turn_player_model_toward(_player_node, _ext_guard.global_position)
		if "has_greeted" in _ext_guard:
			_ext_guard.has_greeted = true

	var reserve_root := get_parent() as Node3D
	var cutscene := get_tree().root.find_child("CutsceneController", true, false) if is_inside_tree() and get_tree().root else null
	if cutscene and cutscene.has_method("begin_dialogue_framing") and _player_node and _ext_guard:
		var cam_xform := _compute_two_shot_transform(reserve_root, _player_node, _ext_guard)
		cutscene.begin_dialogue_framing("reserve_exterior_checkpoint", cam_xform, 0.35, 54.0, "NATIONAL RESERVE // SECURITY CHECKPOINT")

	var dm = DialogueManagerScript.instance
	var lines: Array = [
		{
			"speaker": "CHECKPOINT GUARD",
			"text": "Good evening, sir. Please stop at the security line.",
			"color": Color(0.95, 0.85, 0.40, 1.0),
			"voice_stream": null
		},
		{
			"speaker": "DETECTIVE AARAV",
			"text": "I'm Detective Aarav. I've been assigned to the Reserve investigation.",
			"color": Color(0.35, 0.78, 0.95, 1.0),
			"voice_stream": null
		},
		{
			"speaker": "CHECKPOINT GUARD",
			"text": "Understood, Detective. Please verify your authorization at the biometric terminal. The officer inside will take over from here.",
			"color": Color(0.95, 0.85, 0.40, 1.0),
			"voice_stream": null
		}
	]

	if dm and dm.has_method("play_dialogue_sequence"):
		dm.play_dialogue_sequence("reserve_exterior_checkpoint", lines, _on_dialogue_finished)
	else:
		_on_dialogue_finished()


func _on_dialogue_finished() -> void:
	if _ext_guard and is_instance_valid(_ext_guard):
		if "has_greeted" in _ext_guard:
			_ext_guard.has_greeted = true
		if "custom_greeting" in _ext_guard:
			_ext_guard.custom_greeting = "Please verify your authorization at the biometric terminal, Detective. The officer inside will take over from here."
		var reserve_root := get_parent() as Node3D
		if reserve_root and _ext_guard.has_method("set_face_world_target"):
			_ext_guard.set_face_world_target(reserve_root.to_global(Vector3(0.0, 0.05, 32.0)))

	var cutscene := get_tree().root.find_child("CutsceneController", true, false) if is_inside_tree() and get_tree().root else null
	if cutscene and cutscene.has_method("end_dialogue_framing"):
		cutscene.end_dialogue_framing(0.32, _complete_checkpoint_dialogue)
	else:
		_complete_checkpoint_dialogue()


func _complete_checkpoint_dialogue() -> void:
	_in_progress = false
	if _player_node and is_instance_valid(_player_node):
		if _player_node.has_method("set_player_control_enabled"):
			_player_node.set_player_control_enabled(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	checkpoint_dialogue_completed.emit()


func _turn_player_model_toward(player_node: Node3D, target_world: Vector3) -> void:
	var model := player_node.get_node_or_null("Model") as Node3D
	if not model:
		return
	var flat := target_world - player_node.global_position
	flat.y = 0.0
	if flat.length_squared() < 0.01:
		return
	var desired_yaw := atan2(-flat.x, -flat.z) - player_node.global_rotation.y
	var target_yaw := model.rotation.y + angle_difference(model.rotation.y, desired_yaw)
	if DisplayServer.get_name() == "headless":
		model.rotation.y = target_yaw
	else:
		var tw := create_tween()
		tw.tween_property(model, "rotation:y", target_yaw, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _compute_two_shot_transform(reserve_root: Node3D, player_node: Node3D, ext_guard: Node3D) -> Transform3D:
	var p_head_node := player_node.find_child("Head", true, false) as Node3D
	var g_head_node := ext_guard.find_child("Head", true, false) as Node3D
	var p_head: Vector3 = p_head_node.global_position if p_head_node else (player_node.global_position + Vector3(0.0, 0.55, 0.0))
	var g_head: Vector3 = g_head_node.global_position if g_head_node else (ext_guard.global_position + Vector3(0.0, 1.55, 0.0))
	var p_aim := p_head + Vector3(0.0, -0.18, 0.0)
	var g_aim := g_head + Vector3(0.0, -0.18, 0.0)
	var mid_aim := (p_aim + g_aim) * 0.5

	var axis := g_aim - p_aim
	axis.y = 0.0
	if axis.length_squared() < 0.01:
		axis = Vector3(1.0, 0.0, -0.5).normalized()
	else:
		axis = axis.normalized()
	var right_vec := axis.cross(Vector3.UP).normalized()
	var south_dir := reserve_root.to_global(Vector3(0, 0, 1)) - reserve_root.to_global(Vector3(0, 0, 0)) if reserve_root else Vector3(0, 0, 1)
	south_dir.y = 0.0
	south_dir = south_dir.normalized() if south_dir.length_squared() > 0.01 else Vector3(0, 0, 1)
	# Prefer camera on the south (forecourt) side looking north-east so Reserve South Entrance & scanner stay in frame.
	var front_side := right_vec if right_vec.dot(south_dir) >= 0.0 else -right_vec

	var candidate_worlds: Array[Vector3] = [
		mid_aim - axis * 0.75 + front_side * 2.85 + Vector3(0.0, 0.22, 0.0),
		mid_aim - axis * 0.35 + front_side * 3.15 + Vector3(0.0, 0.24, 0.0),
		mid_aim + axis * 0.65 + front_side * 2.95 + Vector3(0.0, 0.22, 0.0),
		mid_aim - axis * 0.75 - front_side * 2.85 + Vector3(0.0, 0.22, 0.0),
	]
	if reserve_root:
		candidate_worlds.append(reserve_root.to_global(Vector3(-2.6, 2.2, 26.8)))

	var chosen_cam: Vector3 = candidate_worlds[0]
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() and get_world_3d() else null
	var excl: Array[RID] = []
	if player_node is CollisionObject3D:
		excl.append((player_node as CollisionObject3D).get_rid())
	if ext_guard is CollisionObject3D:
		excl.append((ext_guard as CollisionObject3D).get_rid())

	var best_score: float = -1e9
	for test_cam in candidate_worlds:
		var dist_p := test_cam.distance_to(p_head)
		var dist_g := test_cam.distance_to(g_head)
		if dist_p < 2.0 or dist_g < 2.0:
			continue
		if space:
			var qp := PhysicsRayQueryParameters3D.create(test_cam, p_head)
			qp.collision_mask = 1
			qp.exclude = excl
			var qg := PhysicsRayQueryParameters3D.create(test_cam, g_head)
			qg.collision_mask = 1
			qg.exclude = excl
			if not space.intersect_ray(qp).is_empty() or not space.intersect_ray(qg).is_empty():
				continue
		var vp := p_aim - test_cam
		var vg := g_aim - test_cam
		var sep_deg := rad_to_deg(absf(angle_difference(atan2(vp.x, vp.z), atan2(vg.x, vg.z))))
		if sep_deg < 10.0 or sep_deg > 52.0:
			continue
		var score := 22.0 - absf(sep_deg - 30.0) * 0.65 + minf(minf(dist_p, dist_g), 3.6) * 0.5
		if score > best_score:
			best_score = score
			chosen_cam = test_cam

	var dir_p := (p_aim - chosen_cam).normalized()
	var dir_g := (g_aim - chosen_cam).normalized()
	var avg_dir := (dir_p + dir_g).normalized()
	if avg_dir.length_squared() < 0.01:
		avg_dir = (mid_aim - chosen_cam).normalized()
	var mid_dist := (chosen_cam.distance_to(p_aim) + chosen_cam.distance_to(g_aim)) * 0.5
	return Transform3D(Basis.IDENTITY, chosen_cam).looking_at(chosen_cam + avg_dir * mid_dist, Vector3.UP)
