## EntranceGuardTrigger — One-time authorization sequence when Detective Aarav enters National Reserve Main Hall
## Exact sequence: Gate visibly opens -> InsideGuard approaches Aarav -> stops at conversational distance ->
## 3-line dialogue with two-shot framing -> InsideGuard steps aside -> walks away into Reserve interior -> Aarav regains control.
extends Area3D

signal entrance_dialogue_started()
signal entrance_dialogue_completed()

const DialogueManagerScript := preload("res://scripts/narrative/dialogue_manager.gd")

enum SequencePhase {
	IDLE,
	PRE_APPROACHING,
	APPROACHING,
	DIALOGUE,
	STEPPING_ASIDE,
	LEAVING,
	COMPLETED,
}

const CONVERSATION_DIST_M: float = 1.85
const APPROACH_SPEED_MPS: float = 2.95
const STEP_ASIDE_SPEED_MPS: float = 2.65
const LEAVE_SPEED_MPS: float = 2.80
const APPROACH_TIMEOUT_SEC: float = 3.2
const STEP_ASIDE_TIMEOUT_SEC: float = 1.8
const LEAVE_EXIT_TIMEOUT_SEC: float = 1.1

var has_triggered: bool = false
var _in_progress: bool = false
var _phase: SequencePhase = SequencePhase.IDLE
var _phase_elapsed: float = 0.0
var _restore_started: bool = false

var _player_node: Node3D = null
var _inside_guard: CharacterBody3D = null
var _south_door: Node = null
var _conversation_stop_local: Vector3 = Vector3(0.0, 0.05, 16.0)
var _step_aside_local: Vector3 = Vector3(2.5, 0.05, 16.0)
var _interior_post_local: Vector3 = Vector3(5.2, 0.05, 5.5)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_resolve_scene_refs()
	call_deferred("_resolve_scene_refs")


func resolve_scene_references() -> void:
	_resolve_scene_refs()


func _resolve_scene_refs() -> void:
	var reserve_root := get_parent()
	if not reserve_root:
		return
	if not _inside_guard:
		_inside_guard = reserve_root.get_node_or_null("InsideGuard") as CharacterBody3D
	if not _south_door:
		_south_door = reserve_root.find_child("SouthEntranceSecurityDoor", true, false)
	if _south_door and _south_door.has_signal("door_opened"):
		if not _south_door.door_opened.is_connected(_on_south_door_opened):
			_south_door.door_opened.connect(_on_south_door_opened)


func _is_gate_visibly_open() -> bool:
	_resolve_scene_refs()
	if not _south_door:
		return false
	var reserve_root := get_parent()
	if reserve_root:
		var ext_cp := reserve_root.get_node_or_null("ExteriorCheckpointTrigger")
		if ext_cp and ext_cp.has_method("is_in_progress") and ext_cp.is_in_progress():
			return false
	return bool(_south_door.get("is_open")) and not bool(_south_door.get("is_animating"))


func _on_south_door_opened() -> void:
	if has_triggered or _in_progress or _phase != SequencePhase.IDLE:
		return
	if not _is_gate_visibly_open():
		return

	# If Aarav is already inside the threshold when the gate finishes opening, begin immediately.
	for body in get_overlapping_bodies():
		if _is_valid_active_player(body):
			trigger_entrance_dialogue(body)
			return

	# Otherwise, start InsideGuard approaching toward the open entrance right away.
	_resolve_scene_refs()
	var reserve_root := get_parent() as Node3D
	if _inside_guard and reserve_root:
		_phase = SequencePhase.PRE_APPROACHING
		if _inside_guard.has_method("set_interaction_enabled"):
			_inside_guard.set_interaction_enabled(false)
		var staging_world := reserve_root.to_global(Vector3(0.0, 0.05, 16.4))
		var portal_outside := reserve_root.to_global(Vector3(0.0, 0.05, 22.0))
		if _inside_guard.has_method("move_to_world_position"):
			_inside_guard.move_to_world_position(staging_world, APPROACH_SPEED_MPS, 0.25, portal_outside)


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


func _on_body_entered(body: Node3D) -> void:
	if has_triggered or _in_progress:
		return
	if not _is_valid_active_player(body):
		return
	if not _is_gate_visibly_open():
		return

	trigger_entrance_dialogue(body)


func trigger_entrance_dialogue(player_node: Node) -> void:
	if has_triggered or _in_progress:
		return
	if not _is_gate_visibly_open():
		return

	_resolve_scene_refs()
	has_triggered = true
	_in_progress = true
	_phase = SequencePhase.APPROACHING
	_phase_elapsed = 0.0
	_restore_started = false
	_player_node = player_node as Node3D
	entrance_dialogue_started.emit()

	if _player_node and _player_node.has_method("set_player_control_enabled"):
		_player_node.set_player_control_enabled(false)

	var reserve_root := get_parent() as Node3D
	if _inside_guard and _player_node and reserve_root:
		if _inside_guard.has_method("set_interaction_enabled"):
			_inside_guard.set_interaction_enabled(false)
		_turn_player_model_toward(_player_node, _inside_guard.global_position)

		var res_scale: float = maxf(reserve_root.global_basis.get_scale().x, 0.01)
		var conv_local_dist := CONVERSATION_DIST_M / res_scale
		var p_local := reserve_root.to_local(_player_node.global_position)
		var stop_x := clampf(p_local.x, -2.0, 2.0)
		var stop_z := clampf(p_local.z - conv_local_dist, 11.5, 18.0)
		_conversation_stop_local = Vector3(stop_x, 0.05, stop_z)
		var stop_world := reserve_root.to_global(_conversation_stop_local)

		if _inside_guard.has_method("move_to_world_position"):
			_inside_guard.move_to_world_position(
				stop_world,
				APPROACH_SPEED_MPS,
				0.22,
				_player_node.global_position,
				_on_inside_guard_arrived
			)
		else:
			_on_inside_guard_arrived()
	else:
		_on_inside_guard_arrived()


func _process(delta: float) -> void:
	if not _in_progress:
		return

	_phase_elapsed += delta

	match _phase:
		SequencePhase.APPROACHING:
			if _player_node and is_instance_valid(_player_node) and _inside_guard and is_instance_valid(_inside_guard):
				_turn_player_model_toward(_player_node, _inside_guard.global_position, true)
			if _phase_elapsed >= APPROACH_TIMEOUT_SEC:
				if _inside_guard and _inside_guard.has_method("cancel_scripted_movement"):
					_inside_guard.cancel_scripted_movement()
				_on_inside_guard_arrived()

		SequencePhase.STEPPING_ASIDE:
			if _phase_elapsed >= STEP_ASIDE_TIMEOUT_SEC:
				if _inside_guard and _inside_guard.has_method("cancel_scripted_movement"):
					_inside_guard.cancel_scripted_movement()
				_on_inside_guard_stepped_aside()

		SequencePhase.LEAVING:
			if not _restore_started:
				var exited_area := false
				var reserve_root := get_parent() as Node3D
				if _inside_guard and is_instance_valid(_inside_guard) and reserve_root:
					var g_local := reserve_root.to_local(_inside_guard.global_position)
					var dist_p := _inside_guard.global_position.distance_to(_player_node.global_position) if (_player_node and is_instance_valid(_player_node)) else 99.0
					if g_local.z <= 14.5 and dist_p >= 2.3:
						exited_area = true
				else:
					exited_area = true

				if exited_area or _phase_elapsed >= LEAVE_EXIT_TIMEOUT_SEC:
					_begin_camera_restore()


func _on_inside_guard_arrived() -> void:
	if _phase != SequencePhase.APPROACHING:
		return
	_phase = SequencePhase.DIALOGUE
	_phase_elapsed = 0.0

	var reserve_root := get_parent() as Node3D
	if _inside_guard and is_instance_valid(_inside_guard) and _player_node and is_instance_valid(_player_node):
		var look_pt: Vector3 = _player_node.global_position
		look_pt.y = _inside_guard.global_position.y
		if _inside_guard.global_position.distance_to(look_pt) > 0.2:
			_inside_guard.look_at(look_pt, Vector3.UP)
		if _inside_guard.has_method("set_face_world_target"):
			_inside_guard.set_face_world_target(_player_node.global_position)
		_turn_player_model_toward(_player_node, _inside_guard.global_position)
		if "has_greeted" in _inside_guard:
			_inside_guard.has_greeted = true

	var cutscene := get_tree().root.find_child("CutsceneController", true, false) if is_inside_tree() and get_tree().root else null
	if cutscene and cutscene.has_method("begin_dialogue_framing") and _player_node and _inside_guard:
		var cam_xform := _compute_two_shot_transform(reserve_root, _player_node, _inside_guard)
		cutscene.begin_dialogue_framing("reserve_entrance_guard", cam_xform, 0.38, 52.0, "NATIONAL RESERVE // MAIN HALL")

	var dm = DialogueManagerScript.instance
	var lines: Array = [
		{
			"speaker": "RESERVE GUARD",
			"text": "Who's there?",
			"color": Color(0.95, 0.85, 0.40, 1.0),
			"voice_stream": null
		},
		{
			"speaker": "DETECTIVE AARAV",
			"text": "I'm Detective Aarav. I've been assigned to investigate the robbery. I'm here to find the thief.",
			"color": Color(0.35, 0.78, 0.95, 1.0),
			"voice_stream": null
		},
		{
			"speaker": "RESERVE GUARD",
			"text": "Welcome, Detective. Sorry for the interruption. Please, go ahead.",
			"color": Color(0.95, 0.85, 0.40, 1.0),
			"voice_stream": null
		}
	]

	if dm and dm.has_method("play_dialogue_sequence"):
		dm.play_dialogue_sequence("reserve_entrance_guard", lines, _on_dialogue_sequence_finished)
	else:
		_on_dialogue_sequence_finished()


func _on_dialogue_sequence_finished() -> void:
	if _phase != SequencePhase.DIALOGUE:
		return
	_phase = SequencePhase.STEPPING_ASIDE
	_phase_elapsed = 0.0

	var reserve_root := get_parent() as Node3D
	if _inside_guard and is_instance_valid(_inside_guard) and reserve_root:
		var p_local := reserve_root.to_local(_player_node.global_position) if (_player_node and is_instance_valid(_player_node)) else Vector3.ZERO
		var step_dir: float = 1.0 if p_local.x <= 0.2 else -1.0
		var side_x := clampf(p_local.x + step_dir * 2.5, -4.2, 4.2)
		var side_z := clampf(_conversation_stop_local.z - 0.3, 12.0, 17.5)
		_step_aside_local = Vector3(side_x, 0.05, side_z)
		_interior_post_local = Vector3(5.2 * step_dir, 0.05, 5.5)

		var side_world := reserve_root.to_global(_step_aside_local)
		if _inside_guard.has_method("move_to_world_position"):
			_inside_guard.move_to_world_position(
				side_world,
				STEP_ASIDE_SPEED_MPS,
				0.22,
				Vector3.INF,
				_on_inside_guard_stepped_aside
			)
		else:
			_on_inside_guard_stepped_aside()
	else:
		_on_inside_guard_stepped_aside()


func _on_inside_guard_stepped_aside() -> void:
	if _phase != SequencePhase.STEPPING_ASIDE:
		return
	_phase = SequencePhase.LEAVING
	_phase_elapsed = 0.0

	var reserve_root := get_parent() as Node3D
	if _inside_guard and is_instance_valid(_inside_guard) and reserve_root:
		var post_world := reserve_root.to_global(_interior_post_local)
		var hall_center := reserve_root.to_global(Vector3(0.0, 0.05, 8.0))
		if _inside_guard.has_method("move_to_world_position"):
			_inside_guard.move_to_world_position(
				post_world,
				LEAVE_SPEED_MPS,
				0.30,
				hall_center,
				_on_inside_guard_reached_post
			)


func _on_inside_guard_reached_post() -> void:
	if _inside_guard and is_instance_valid(_inside_guard):
		if "has_greeted" in _inside_guard:
			_inside_guard.has_greeted = true
		if "custom_greeting" in _inside_guard:
			_inside_guard.custom_greeting = "Welcome, Detective. Please, go ahead — the main hall is clear for your investigation."
		if _inside_guard.has_method("set_interaction_enabled"):
			_inside_guard.set_interaction_enabled(true)


func _begin_camera_restore() -> void:
	if _restore_started:
		return
	_restore_started = true

	var cutscene := get_tree().root.find_child("CutsceneController", true, false) if is_inside_tree() and get_tree().root else null
	if cutscene and cutscene.has_method("end_dialogue_framing"):
		cutscene.end_dialogue_framing(0.38, _complete_sequence)
	else:
		_complete_sequence()


func _complete_sequence() -> void:
	_phase = SequencePhase.COMPLETED
	_in_progress = false
	if _player_node and is_instance_valid(_player_node):
		if _player_node.has_method("set_player_control_enabled"):
			_player_node.set_player_control_enabled(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	entrance_dialogue_completed.emit()


func _turn_player_model_toward(player_node: Node3D, target_world: Vector3, immediate_if_close: bool = false) -> void:
	var model := player_node.get_node_or_null("Model") as Node3D
	if not model:
		return
	var flat := target_world - player_node.global_position
	flat.y = 0.0
	if flat.length_squared() < 0.01:
		return
	var desired_yaw := atan2(-flat.x, -flat.z) - player_node.global_rotation.y
	var target_yaw := model.rotation.y + angle_difference(model.rotation.y, desired_yaw)
	if immediate_if_close or DisplayServer.get_name() == "headless":
		model.rotation.y = lerpf(model.rotation.y, target_yaw, 0.25) if immediate_if_close else target_yaw
	else:
		var tw := create_tween()
		tw.tween_property(model, "rotation:y", target_yaw, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _compute_two_shot_transform(reserve_root: Node3D, player_node: Node3D, inside_guard: Node3D) -> Transform3D:
	var p_head_node := player_node.find_child("Head", true, false) as Node3D
	var g_head_node := inside_guard.find_child("Head", true, false) as Node3D
	var res_scale: float = reserve_root.global_basis.get_scale().y if reserve_root else 1.0
	var p_head: Vector3 = p_head_node.global_position if p_head_node else (player_node.global_position + Vector3(0.0, 0.55, 0.0))
	var g_head: Vector3 = g_head_node.global_position if g_head_node else (inside_guard.global_position + Vector3(0.0, 1.55, 0.0))
	# Aim slightly below head height so both characters' heads & torsos stay above the bottom DialogueBox.
	var p_aim := p_head + Vector3(0.0, -0.18, 0.0)
	var g_aim := g_head + Vector3(0.0, -0.18, 0.0)
	var mid_aim := (p_aim + g_aim) * 0.5

	var axis := g_aim - p_aim
	axis.y = 0.0
	if axis.length_squared() < 0.01:
		axis = Vector3(0.0, 0.0, -1.0)
	else:
		axis = axis.normalized()
	# axis.cross(UP) points East (+X) when axis = -Z; negate for West (-X).
	var side_east := axis.cross(Vector3.UP).normalized()
	var side_west := -side_east

	var candidate_worlds: Array[Vector3] = [
		mid_aim - axis * 0.75 + side_west * 2.65 + Vector3(0.0, 0.14, 0.0),
		mid_aim - axis * 0.45 + side_west * 2.95 + Vector3(0.0, 0.16, 0.0),
		mid_aim - axis * 0.75 + side_east * 2.65 + Vector3(0.0, 0.14, 0.0),
		mid_aim + axis * 0.65 + side_west * 2.75 + Vector3(0.0, 0.16, 0.0),
		mid_aim + axis * 0.65 + side_east * 2.75 + Vector3(0.0, 0.16, 0.0),
	]
	if reserve_root:
		candidate_worlds.append(reserve_root.to_global(Vector3(-3.8, 2.1, 16.5)))
		candidate_worlds.append(reserve_root.to_global(Vector3(3.8, 2.1, 16.5)))

	var chosen_cam: Vector3 = candidate_worlds[0]
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() and get_world_3d() else null

	var excl: Array[RID] = []
	if player_node is CollisionObject3D:
		excl.append((player_node as CollisionObject3D).get_rid())
	if inside_guard is CollisionObject3D:
		excl.append((inside_guard as CollisionObject3D).get_rid())

	var min_char_dist := 2.05
	var best_score: float = -1e9
	var fallback_los_cam := chosen_cam
	var has_los_fallback := false

	for test_cam in candidate_worlds:
		var dist_p := test_cam.distance_to(p_head)
		var dist_g := test_cam.distance_to(g_head)
		if dist_p < min_char_dist or dist_g < min_char_dist:
			continue
		if space:
			var qg := PhysicsRayQueryParameters3D.create(test_cam, g_head)
			qg.collision_mask = 1
			qg.exclude = excl
			var qp := PhysicsRayQueryParameters3D.create(test_cam, p_head)
			qp.collision_mask = 1
			qp.exclude = excl
			var side_off := Vector3(0.22 * res_scale, 0.0, 0.0)
			var qg_side := PhysicsRayQueryParameters3D.create(test_cam + side_off, g_head + side_off)
			qg_side.collision_mask = 1
			qg_side.exclude = excl
			if not space.intersect_ray(qg).is_empty() or not space.intersect_ray(qp).is_empty() or not space.intersect_ray(qg_side).is_empty():
				continue
		if not has_los_fallback:
			fallback_los_cam = test_cam
			has_los_fallback = true

		var vp := p_aim - test_cam
		var vg := g_aim - test_cam
		var sep_deg := rad_to_deg(absf(angle_difference(atan2(vp.x, vp.z), atan2(vg.x, vg.z))))
		if sep_deg < 12.0 or sep_deg > 46.0:
			continue
		var sep_score := 22.0 - absf(sep_deg - 30.0) * 0.7
		var dist_score := minf(minf(dist_p, dist_g), 3.6) * 0.6
		var score := sep_score + dist_score
		if score > best_score:
			best_score = score
			chosen_cam = test_cam

	if best_score < -1e8 and has_los_fallback:
		chosen_cam = fallback_los_cam

	# Angular bisector places both characters symmetrically inside the camera frustum.
	var dir_p := (p_aim - chosen_cam).normalized()
	var dir_g := (g_aim - chosen_cam).normalized()
	var avg_dir := (dir_p + dir_g).normalized()
	if avg_dir.length_squared() < 0.01:
		avg_dir = (mid_aim - chosen_cam).normalized()
	var mid_dist := (chosen_cam.distance_to(p_aim) + chosen_cam.distance_to(g_aim)) * 0.5
	var look_mid := chosen_cam + avg_dir * mid_dist
	return Transform3D(Basis.IDENTITY, chosen_cam).looking_at(look_mid, Vector3.UP)
