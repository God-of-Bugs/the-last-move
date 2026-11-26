extends CharacterBody3D

@export var walk_speed := 2.6
@export var sprint_speed := 5.4
@export var accel := 10.0
@export var mouse_sens := 0.002

@onready var pivot: Node3D = $CameraPivot
@onready var spring: SpringArm3D = $CameraPivot/SpringArm3D
@onready var model: Node3D = $Model
@onready var interact_area: Area3D = $Model/InteractArea
@onready var prompt_label: Label = $CanvasLayer/PromptLabel

# Limb Rig Nodes for Procedural & Rigged Locomotion Animation
@onready var spine: Node3D = get_node_or_null("Model/Mannequin/Spine") as Node3D
@onready var chest: MeshInstance3D = get_node_or_null("Model/Mannequin/Spine/Chest") as MeshInstance3D
@onready var neck: Node3D = get_node_or_null("Model/Mannequin/Spine/Neck") as Node3D
@onready var shoulder_l: Node3D = get_node_or_null("Model/Mannequin/Spine/ShoulderL") as Node3D
@onready var shoulder_r: Node3D = get_node_or_null("Model/Mannequin/Spine/ShoulderR") as Node3D
@onready var hip_l: Node3D = get_node_or_null("Model/Mannequin/HipL") as Node3D
@onready var hip_r: Node3D = get_node_or_null("Model/Mannequin/HipR") as Node3D
@onready var anim_player: AnimationPlayer = get_node_or_null("Model/AnimationPlayer") as AnimationPlayer

var current_interactable: Interactable = null
var control_enabled: bool = true
var _last_interact_time: float = 0.0
const INTERACTION_COOLDOWN: float = 0.35

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Animation state variables
var _locomotion_phase: float = 0.0
var _move_weight: float = 0.0        # 0.0 = idle, 1.0 = moving
var _sprint_weight: float = 0.0      # 0.0 = walk, 1.0 = sprint
var _idle_time: float = 0.0
var _prev_model_rotation_y: float = 0.0
var _angular_velocity_y: float = 0.0
var _base_spine_pos_y: float = 0.05


func _ready() -> void:
	add_to_group("player")
	_setup_inputs()

	# Bind starting transform to PlayerSpawn marker if present in scene
	var parent_node := get_parent()
	if parent_node:
		var spawn := parent_node.get_node_or_null("PlayerSpawn") as Marker3D
		if spawn:
			global_transform = spawn.global_transform

	spring.add_excluded_object(get_rid())
	var cam := spring.get_node_or_null("Camera3D") as Camera3D
	if cam:
		cam.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	interact_area.collision_layer = 0
	interact_area.collision_mask = 2
	prompt_label.text = ""
	floor_snap_length = 0.3
	floor_constant_speed = true

	if spine:
		_base_spine_pos_y = spine.position.y

	if anim_player and anim_player.has_animation("idle"):
		anim_player.play("idle")


func _setup_inputs() -> void:
	var keys := {
		"move_forward": KEY_W,
		"move_back": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"sprint": KEY_SHIFT,
		"handbrake": KEY_SPACE,
		"interact": KEY_E,
		"case_log": KEY_TAB,
		"evidence_board": KEY_B,
		"toggle_map": KEY_M,
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventKey.new()
			ev.physical_keycode = keys[action]
			InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if not control_enabled:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation.y -= event.relative.x * mouse_sens
		pivot.rotation.x = clamp(
			pivot.rotation.x - event.relative.y * mouse_sens,
			deg_to_rad(-60), deg_to_rad(40)
		)

	if event.is_action_pressed("interact") and current_interactable:
		var now := Time.get_ticks_msec() / 1000.0
		if now - _last_interact_time >= INTERACTION_COOLDOWN:
			if _has_line_of_sight(current_interactable):
				_last_interact_time = now
				current_interactable.interact(self)

	if event.is_action_pressed("ui_cancel"):  # Esc = mouse free/capture
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_player_control_enabled(enable: bool) -> void:
	control_enabled = enable
	if not enable:
		velocity.x = 0.0
		velocity.z = 0.0
		current_interactable = null
		if prompt_label:
			prompt_label.text = ""


func set_vehicle_mode(in_vehicle: bool) -> void:
	set_player_control_enabled(not in_vehicle)
	visible = not in_vehicle
	velocity = Vector3.ZERO
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if in_vehicle:
		set_physics_process(false)
		if col:
			col.disabled = true
	else:
		# Defer collision re-enable 1 frame so Jolt syncs new exit position before waking capsule
		if col:
			col.set_deferred("disabled", false)
		set_physics_process.call_deferred(true)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if not control_enabled:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (Basis(Vector3.UP, pivot.global_rotation.y) * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed

	if dir != Vector3.ZERO:
		velocity.x = lerp(velocity.x, dir.x * speed, accel * delta)
		velocity.z = lerp(velocity.z, dir.z * speed, accel * delta)
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-dir.x, -dir.z), 10.0 * delta)
	else:
		velocity.x = lerp(velocity.x, 0.0, accel * delta)
		velocity.z = lerp(velocity.z, 0.0, accel * delta)

	# Low curb / step-up handling (up to 0.25m curbs/daises)
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if is_on_floor() and horiz_vel.length_squared() > 0.01:
		var step_check_dist := horiz_vel * delta
		var col := KinematicCollision3D.new()
		if test_move(global_transform, step_check_dist, col):
			var step_height := 0.25
			var up_trans := global_transform.translated(Vector3(0, step_height, 0))
			if not test_move(up_trans, step_check_dist):
				var down_col := KinematicCollision3D.new()
				if test_move(up_trans.translated(step_check_dist), Vector3(0, -step_height, 0), down_col):
					var new_y := up_trans.origin.y + down_col.get_travel().y
					if new_y > global_position.y:
						global_position.y = new_y

	move_and_slide()


func _process(delta: float) -> void:
	if control_enabled:
		_update_interactable()
	else:
		current_interactable = null
		if prompt_label:
			prompt_label.text = ""
	_update_character_animation(delta)


## Comprehensive Locomotion & Character Animation System
func _update_character_animation(delta: float) -> void:
	if not spine or not hip_l or not hip_r or not shoulder_l or not shoulder_r:
		return

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	var is_moving := is_on_floor() and horiz_speed > 0.15 and control_enabled
	var target_move_weight := 1.0 if is_moving else 0.0
	var target_sprint_weight := 1.0 if (is_moving and horiz_speed > (walk_speed + 0.5)) else 0.0

	# Smooth transition blending (responsive, no snapping)
	_move_weight = lerpf(_move_weight, target_move_weight, 10.0 * delta)
	_sprint_weight = lerpf(_sprint_weight, target_sprint_weight, 7.0 * delta)

	# Angular velocity & Turn banking
	var current_rot_y := model.rotation.y
	var delta_rot := wrapf(current_rot_y - _prev_model_rotation_y, -PI, PI)
	_angular_velocity_y = lerpf(_angular_velocity_y, delta_rot / maxf(delta, 0.001), 10.0 * delta)
	_prev_model_rotation_y = current_rot_y
	var turn_bank := clampf(-_angular_velocity_y * 0.03, -0.10, 0.10) * _move_weight

	# Locomotion cadence & Phase accumulator
	if is_moving:
		var stride_length := lerpf(1.85, 2.55, _sprint_weight)
		var cycle_speed := (horiz_speed / stride_length) * TAU
		_locomotion_phase = wrapf(_locomotion_phase + cycle_speed * delta, 0.0, TAU)
	else:
		_locomotion_phase = lerp_angle(_locomotion_phase, 0.0, 5.0 * delta)

	var sin_phase := sin(_locomotion_phase)
	var cos_phase := cos(_locomotion_phase)

	# 1. Lower Body: Leg Swings & Controlled Stride
	var leg_swing_amp := lerpf(0.26, 0.44, _sprint_weight) * _move_weight
	hip_l.rotation.x = sin_phase * leg_swing_amp
	hip_r.rotation.x = -sin_phase * leg_swing_amp
	hip_l.rotation.z = -0.015 * (1.0 - _move_weight)
	hip_r.rotation.z = 0.015 * (1.0 - _move_weight)

	# 2. Upper Body: Arm Swings & Natural Posture
	# Right arm forward when left leg forward
	var arm_swing_amp := lerpf(0.18, 0.38, _sprint_weight) * _move_weight
	var resting_arm_x := lerpf(0.05, 0.16, _sprint_weight)
	var resting_arm_z_l := -0.04
	var resting_arm_z_r := 0.04

	shoulder_l.rotation.x = -sin_phase * arm_swing_amp + resting_arm_x
	shoulder_r.rotation.x = sin_phase * arm_swing_amp + resting_arm_x

	# Natural elbow bend during forward swing
	shoulder_l.rotation.y = sin_phase * 0.03 * _move_weight
	shoulder_r.rotation.y = -sin_phase * 0.03 * _move_weight
	shoulder_l.rotation.z = resting_arm_z_l + cos_phase * 0.02 * _move_weight
	shoulder_r.rotation.z = resting_arm_z_r - cos_phase * 0.02 * _move_weight

	# 3. Torso, Spine & Respiration
	_idle_time += delta
	var breath_cycle := sin(_idle_time * 1.5)

	if chest:
		chest.scale = Vector3(
			1.0 + breath_cycle * 0.008 * (1.0 - _move_weight),
			1.0 + breath_cycle * 0.012 * (1.0 - _move_weight),
			1.0 + breath_cycle * 0.020 * (1.0 - _move_weight)
		)

	var forward_lean := lerpf(-0.02, -0.11, _sprint_weight) * _move_weight
	var spine_yaw := sin_phase * 0.025 * _move_weight
	var vertical_bounce := -absf(sin_phase) * lerpf(0.014, 0.032, _sprint_weight) * _move_weight
	var idle_bob := breath_cycle * 0.003 * (1.0 - _move_weight)
	spine.position.y = _base_spine_pos_y + vertical_bounce + idle_bob

	var idle_sway := sin(_idle_time * 0.7) * 0.005 * (1.0 - _move_weight)
	spine.rotation = Vector3(forward_lean, spine_yaw, turn_bank + idle_sway)

	# 4. Head & Neck: Lead in Turns & Idle Environmental Gaze
	if neck:
		var head_turn_lead := clampf(-_angular_velocity_y * 0.04, -0.15, 0.15) * _move_weight
		var idle_head_yaw := sin(_idle_time * 0.35) * 0.035 * (1.0 - _move_weight)
		var idle_head_pitch := sin(_idle_time * 0.6) * 0.012 * (1.0 - _move_weight)

		neck.rotation.y = head_turn_lead + idle_head_yaw
		neck.rotation.x = idle_head_pitch
		neck.rotation.z = -turn_bank * 0.5  # Stabilize horizon

	# 5. AnimationPlayer Sync
	if anim_player:
		var target_anim := "run" if _sprint_weight > 0.5 else ("walk" if _move_weight > 0.1 else "idle")
		if anim_player.current_animation != target_anim:
			anim_player.play(target_anim)


func _update_interactable() -> void:
	var closest: Interactable = null
	var best := INF
	for a in interact_area.get_overlapping_areas():
		if a is Interactable:
			var candidate := a as Interactable
			if not candidate.prompt_text.is_empty():
				var d := global_position.distance_to(a.global_position)
				if d < best and d <= 2.8:
					if _has_line_of_sight(candidate):
						best = d
						closest = candidate
	current_interactable = closest
	prompt_label.text = ("[E] " + closest.prompt_text) if (closest and not closest.prompt_text.is_empty()) else ""


func _has_line_of_sight(target: Interactable) -> bool:
	if not is_inside_tree() or not target or not target.is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	if not space:
		return true

	var from_pos := global_position + Vector3(0.0, 1.2, 0.0)
	var to_pos := target.global_position
	var col := target.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		to_pos = col.global_position

	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	query.collision_mask = 1  # Solid world geometry (layer 1)
	query.exclude = [get_rid()]

	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true

	var hit_collider: Object = hit.get("collider")
	if hit_collider:
		if hit_collider == target or hit_collider.get_parent() == target or hit_collider.get_parent() == target.get_parent():
			return true

	var hit_pos: Vector3 = hit.get("position", Vector3.ZERO)
	if hit_pos.distance_to(to_pos) < 0.35:
		return true

	return false
