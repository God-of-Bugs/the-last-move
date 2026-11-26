## DetectiveSedan — Aarav's Personal Vehicle (Phase 1 Modular Placeholder)
## Grounded CharacterBody3D unmarked detective sedan tuned for Nexus City streets,
## reusing existing Interactable triggers, Player locomotion toggle, and chunk streaming.
class_name DetectiveSedan
extends CharacterBody3D

signal driver_entered(driver: Node3D)
signal driver_exited(driver: Node3D)

@export_group("Handling")
@export var max_forward_speed: float = 18.0       # ~65 km/h urban detective pace
@export var max_reverse_speed: float = 6.5
@export var accel_rate: float = 10.5
@export var brake_rate: float = 20.0
@export var handbrake_rate: float = 32.0
@export var coast_drag: float = 5.5
@export var max_steer_rad: float = 0.48
@export var steer_speed: float = 4.2
@export var turn_response: float = 2.35
@export var max_exit_speed: float = 1.6

@export_group("Camera")
@export var camera_follow_lerp: float = 6.5
@export var camera_mouse_sens: float = 0.002

const INTERACT_COOLDOWN := 0.35
const CURB_STEP_HEIGHT := 0.18
const WHEEL_RADIUS := 0.33

@onready var chassis_visual: Node3D = $ChassisVisual
@onready var body_collision: CollisionShape3D = $BodyCollision
@onready var wheel_fl_pivot: Node3D = $ChassisVisual/Wheel_FL_Pivot
@onready var wheel_fr_pivot: Node3D = $ChassisVisual/Wheel_FR_Pivot
@onready var wheel_fl: Node3D = $ChassisVisual/Wheel_FL_Pivot/Wheel_FL
@onready var wheel_fr: Node3D = $ChassisVisual/Wheel_FR_Pivot/Wheel_FR
@onready var wheel_rl: Node3D = $ChassisVisual/Wheel_RL
@onready var wheel_rr: Node3D = $ChassisVisual/Wheel_RR
@onready var tail_light_mesh: MeshInstance3D = get_node_or_null("ChassisVisual/TailLightBar") as MeshInstance3D
@onready var head_light_spot: SpotLight3D = get_node_or_null("ChassisVisual/HeadLightBeam") as SpotLight3D

@onready var door_left: Interactable = $DoorInteractable_Left
@onready var door_right: Interactable = $DoorInteractable_Right
@onready var cam_pivot: Node3D = $VehicleCameraPivot
@onready var cam_spring: SpringArm3D = $VehicleCameraPivot/SpringArm3D
@onready var cam: Camera3D = $VehicleCameraPivot/SpringArm3D/Camera3D

@onready var drive_hud: CanvasLayer = get_node_or_null("DrivingHUD") as CanvasLayer
@onready var speed_label: Label = get_node_or_null("DrivingHUD/Panel/HBox/SpeedLabel") as Label
@onready var hint_label: Label = get_node_or_null("DrivingHUD/Panel/HBox/HintLabel") as Label

var is_occupied: bool = false
var _driver: CharacterBody3D = null
var _forward_speed: float = 0.0
var _steer_angle: float = 0.0
var _wheel_spin: float = 0.0
var _orbit_yaw_offset: float = 0.0
var _orbit_pitch: float = -0.18
var _mouse_look_idle_time: float = 99.0
var _last_toggle_time: float = -10.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _tail_mat: StandardMaterial3D = null


func _ready() -> void:
	_setup_inputs()
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(30.0)

	if cam_spring:
		cam_spring.add_excluded_object(get_rid())
	if cam:
		cam.current = false

	for door in [door_left, door_right]:
		if door:
			door.prompt_text = "Enter Vehicle"
			door.show_narrative_feedback = false
			if not door.interacted.is_connected(_on_door_interacted):
				door.interacted.connect(_on_door_interacted)

	if tail_light_mesh:
		var mat := tail_light_mesh.get_active_material(0)
		if mat:
			_tail_mat = mat.duplicate()
			tail_light_mesh.material_override = _tail_mat

	_update_driving_hud()
	_update_lights(false)


func _setup_inputs() -> void:
	var fallback := {
		"move_forward": KEY_W,
		"move_back": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"interact": KEY_E,
		"handbrake": KEY_SPACE,
	}
	for action in fallback:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var ev := InputEventKey.new()
			ev.physical_keycode = fallback[action]
			InputMap.action_add_event(action, ev)


func _on_door_interacted(by: Node) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_toggle_time < INTERACT_COOLDOWN:
		return
	if is_occupied or not (by is CharacterBody3D):
		return
	enter_vehicle(by as CharacterBody3D)


func _unhandled_input(event: InputEvent) -> void:
	if not is_occupied or not is_inside_tree():
		return
	if get_tree().paused:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_orbit_yaw_offset = wrapf(_orbit_yaw_offset - event.relative.x * camera_mouse_sens, -PI, PI)
		_orbit_pitch = clampf(_orbit_pitch - event.relative.y * camera_mouse_sens, deg_to_rad(-38.0), deg_to_rad(14.0))
		_mouse_look_idle_time = 0.0

	if event.is_action_pressed("interact"):
		var now := Time.get_ticks_msec() / 1000.0
		if now - _last_toggle_time >= INTERACT_COOLDOWN:
			attempt_exit()
			get_viewport().set_input_as_handled()

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func enter_vehicle(player: CharacterBody3D) -> void:
	if is_occupied or not player:
		return
	var now := Time.get_ticks_msec() / 1000.0
	_last_toggle_time = now
	_driver = player
	is_occupied = true
	_orbit_yaw_offset = 0.0
	_orbit_pitch = -0.18
	_mouse_look_idle_time = 99.0

	if cam_spring and _driver:
		cam_spring.add_excluded_object(_driver.get_rid())

	if _driver.has_method("set_vehicle_mode"):
		_driver.set_vehicle_mode(true)
	else:
		_driver.set_player_control_enabled(false)
		_driver.visible = false

	for door in [door_left, door_right]:
		if door:
			door.prompt_text = ""

	if cam_pivot:
		cam_pivot.rotation = Vector3(_orbit_pitch, 0.0, 0.0)
	if cam:
		cam.make_current()

	_update_driving_hud()
	_update_lights(false)
	driver_entered.emit(_driver)


func attempt_exit() -> bool:
	if not is_occupied or not _driver:
		return false

	if absf(_forward_speed) > max_exit_speed:
		_show_transient_notice("Slow down before exiting the vehicle.")
		return false

	var exit_xform := _find_safe_exit_transform()
	if exit_xform == Transform3D.IDENTITY:
		_show_transient_notice("Exit blocked — move to clearer space.")
		return false

	_exit_vehicle_at(exit_xform)
	return true


func _exit_vehicle_at(exit_xform: Transform3D) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_last_toggle_time = now
	is_occupied = false
	_steer_angle = 0.0
	_forward_speed = 0.0
	velocity = Vector3.ZERO

	var driver := _driver
	_driver = null

	if driver:
		add_collision_exception_with(driver)
		driver.global_position = exit_xform.origin
		driver.velocity = Vector3.ZERO
		if "_last_interact_time" in driver:
			driver._last_interact_time = now
		if driver.has_method("set_vehicle_mode"):
			driver.set_vehicle_mode(false)
		else:
			driver.visible = true
			driver.set_player_control_enabled(true)

		if is_inside_tree():
			var d_ref := driver
			get_tree().create_timer(0.25).timeout.connect(func():
				if is_instance_valid(self) and is_instance_valid(d_ref):
					remove_collision_exception_with(d_ref)
			)

		var p_model := driver.get_node_or_null("Model") as Node3D
		if p_model:
			p_model.rotation.y = rotation.y
		var p_pivot := driver.get_node_or_null("CameraPivot") as Node3D
		if p_pivot:
			p_pivot.rotation = Vector3(-0.08, rotation.y + _orbit_yaw_offset, 0.0)
		var p_cam := driver.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
		if p_cam:
			p_cam.make_current()

	for door in [door_left, door_right]:
		if door:
			door.prompt_text = "Enter Vehicle"

	_update_driving_hud()
	_update_lights(false)
	driver_exited.emit(driver)


func _find_safe_exit_transform() -> Transform3D:
	if not is_inside_tree() or not get_world_3d():
		return Transform3D(Basis.IDENTITY, global_position + Vector3(-1.55, 0.9, 0.0))

	var space := get_world_3d().direct_space_state
	var candidates := [
		Vector3(-1.65, 0.2, 0.0),   # Driver left side
		Vector3(1.65, 0.2, 0.0),    # Passenger right side
		Vector3(-1.65, 0.2, 1.3),   # Driver rear quarter
		Vector3(1.65, 0.2, 1.3),    # Passenger rear quarter
		Vector3(0.0, 0.2, 3.1),     # Directly behind trunk
		Vector3(0.0, 0.2, -3.1),    # Directly ahead of hood
	]

	var cap := CapsuleShape3D.new()
	cap.radius = 0.40
	cap.height = 1.62
	var excl: Array[RID] = [get_rid()]
	if _driver:
		excl.append(_driver.get_rid())

	for local_off: Vector3 in candidates:
		var world_xy := to_global(local_off)
		var q_floor := PhysicsRayQueryParameters3D.create(
			Vector3(world_xy.x, global_position.y + 1.6, world_xy.z),
			Vector3(world_xy.x, global_position.y - 2.0, world_xy.z)
		)
		q_floor.collision_mask = 1
		q_floor.exclude = excl
		var floor_hit := space.intersect_ray(q_floor)
		if floor_hit.is_empty():
			continue

		var feet_y: float = floor_hit.position.y
		if absf(feet_y - global_position.y) > 0.65:
			continue

		# Check capsule clearance 0.95m above landed floor
		var capsule_pos := Vector3(world_xy.x, feet_y + 0.95, world_xy.z)
		var shape_q := PhysicsShapeQueryParameters3D.new()
		shape_q.shape = cap
		shape_q.transform = Transform3D(Basis.IDENTITY, capsule_pos)
		shape_q.collision_mask = 1
		shape_q.exclude = excl
		if space.intersect_shape(shape_q, 1).is_empty():
			return Transform3D(Basis.IDENTITY, capsule_pos)

	return Transform3D.IDENTITY


func _physics_process(delta: float) -> void:
	_apply_grounding_gravity(delta)

	var paused := is_inside_tree() and get_tree().paused
	var braking_visual := false

	if is_occupied and not paused:
		var throttle := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
		var steer_in := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
		var handbrake := Input.is_action_pressed("handbrake")

		_steer_angle = lerpf(_steer_angle, steer_in * max_steer_rad, steer_speed * delta)

		if handbrake:
			_forward_speed = move_toward(_forward_speed, 0.0, handbrake_rate * delta)
			braking_visual = true
		elif throttle > 0.05:
			if _forward_speed < -0.5:
				_forward_speed = move_toward(_forward_speed, 0.0, brake_rate * delta)
				braking_visual = true
			else:
				_forward_speed = move_toward(_forward_speed, throttle * max_forward_speed, accel_rate * delta)
		elif throttle < -0.05:
			if _forward_speed > 0.5:
				_forward_speed = move_toward(_forward_speed, 0.0, brake_rate * delta)
				braking_visual = true
			else:
				_forward_speed = move_toward(_forward_speed, throttle * max_reverse_speed, accel_rate * 0.85 * delta)
				braking_visual = true
		else:
			_forward_speed = move_toward(_forward_speed, 0.0, coast_drag * delta)

		# Natural speed-gated Ackermann-style turning
		if absf(_forward_speed) > 0.25:
			var speed_factor := clampf(absf(_forward_speed) / 4.5, 0.0, 1.0)
			var high_speed_damp := lerpf(1.0, 0.72, clampf(absf(_forward_speed) / max_forward_speed, 0.0, 1.0))
			var reverse_sign := 1.0 if _forward_speed >= 0.0 else -1.0
			rotation.y += (_steer_angle / maxf(max_steer_rad, 0.01)) * turn_response * speed_factor * high_speed_damp * reverse_sign * delta
	else:
		_steer_angle = lerpf(_steer_angle, 0.0, 6.0 * delta)
		_forward_speed = move_toward(_forward_speed, 0.0, handbrake_rate * 0.6 * delta)

	var forward_dir := -transform.basis.z
	var target_vel := forward_dir * _forward_speed
	velocity.x = target_vel.x
	velocity.z = target_vel.z

	_try_curb_step_up(delta)
	move_and_slide()

	# Reflect collisions accurately so pushing against a solid wall zeros blocked forward speed
	if get_slide_collision_count() > 0:
		var post_fwd := Vector2(velocity.x, velocity.z).dot(Vector2(forward_dir.x, forward_dir.z))
		if absf(post_fwd) < absf(_forward_speed) * 0.85:
			_forward_speed = post_fwd

	# Keep hidden driver synced to vehicle world transform for chunk streaming, HUD, and waypoints
	if is_occupied and _driver and is_instance_valid(_driver):
		_driver.global_position = global_position + Vector3(0.0, 0.75, 0.0)

	_update_visual_rig(delta, braking_visual)
	_update_camera(delta)
	_update_driving_hud()


func _apply_grounding_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
		return

	# Guard against chunk seam micro-gaps & thin road-slab pass-throughs
	if is_inside_tree() and get_world_3d():
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(
			global_position + Vector3(0.0, 0.8, 0.0),
			global_position + Vector3(0.0, -3.0, 0.0)
		)
		q.collision_mask = 1
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			velocity.y = 0.0
			return
		var surface_y: float = hit.position.y
		if global_position.y < surface_y - 0.08:
			global_position.y = surface_y + 0.01
			velocity.y = 0.0
			return

	velocity.y -= _gravity * delta


func _try_curb_step_up(delta: float) -> void:
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if not is_on_floor() or horiz.length_squared() < 0.02:
		return
	var step_dist := horiz * delta
	var col := KinematicCollision3D.new()
	if test_move(global_transform, step_dist, col):
		var up_xf := global_transform.translated(Vector3(0.0, CURB_STEP_HEIGHT, 0.0))
		if not test_move(up_xf, step_dist):
			var down_col := KinematicCollision3D.new()
			if test_move(up_xf.translated(step_dist), Vector3(0.0, -CURB_STEP_HEIGHT, 0.0), down_col):
				var new_y := up_xf.origin.y + down_col.get_travel().y
				if new_y > global_position.y:
					global_position.y = new_y


func _update_visual_rig(delta: float, braking: bool) -> void:
	if wheel_fl_pivot:
		wheel_fl_pivot.rotation.y = _steer_angle
	if wheel_fr_pivot:
		wheel_fr_pivot.rotation.y = _steer_angle

	_wheel_spin = wrapf(_wheel_spin - (_forward_speed / WHEEL_RADIUS) * delta, -TAU, TAU)
	for w in [wheel_fl, wheel_fr, wheel_rl, wheel_rr]:
		if w:
			w.rotation.x = _wheel_spin

	if chassis_visual:
		var accel_pitch := clampf((_forward_speed / max_forward_speed) * 0.015, -0.02, 0.02)
		if braking and absf(_forward_speed) > 1.0:
			accel_pitch = -0.025 * signf(_forward_speed)
		var turn_roll := (_steer_angle / maxf(max_steer_rad, 0.01)) * clampf(_forward_speed / 12.0, -1.0, 1.0) * 0.032
		chassis_visual.rotation.x = lerpf(chassis_visual.rotation.x, accel_pitch, 8.0 * delta)
		chassis_visual.rotation.z = lerpf(chassis_visual.rotation.z, turn_roll, 8.0 * delta)

	_update_lights(braking)


func _update_lights(braking: bool) -> void:
	if _tail_mat:
		_tail_mat.emission_energy_multiplier = 2.8 if (braking and is_occupied) else (1.1 if is_occupied else 0.3)
	if head_light_spot:
		head_light_spot.visible = is_occupied


func _update_camera(delta: float) -> void:
	if not is_occupied or not cam_pivot:
		return

	_mouse_look_idle_time += delta
	if _mouse_look_idle_time > 1.35 and absf(_forward_speed) > 1.5:
		_orbit_yaw_offset = lerp_angle(_orbit_yaw_offset, 0.0, 2.2 * delta)
		_orbit_pitch = lerpf(_orbit_pitch, -0.16, 2.2 * delta)

	cam_pivot.rotation.x = lerpf(cam_pivot.rotation.x, _orbit_pitch, camera_follow_lerp * delta)
	cam_pivot.rotation.y = lerp_angle(cam_pivot.rotation.y, _orbit_yaw_offset, camera_follow_lerp * delta)

	if cam:
		var target_fov := lerpf(64.0, 72.0, clampf(absf(_forward_speed) / max_forward_speed, 0.0, 1.0))
		cam.fov = lerpf(cam.fov, target_fov, 4.5 * delta)


func _update_driving_hud() -> void:
	if drive_hud:
		drive_hud.visible = is_occupied
	if not is_occupied:
		return
	var kmh := int(roundf(absf(_forward_speed) * 3.6))
	if speed_label:
		speed_label.text = "%d km/h" % kmh
	if hint_label:
		if absf(_forward_speed) <= max_exit_speed:
			hint_label.text = "[WASD] Drive  [SPACE] Brake\n[E] Exit Vehicle"
		else:
			hint_label.text = "[WASD] Drive  [SPACE] Brake\nSlow down to Exit"


func _show_transient_notice(msg: String) -> void:
	if not is_inside_tree():
		return
	var dbox := get_tree().root.find_child("DialogueBox", true, false)
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line("VEHICLE", msg, Color(0.95, 0.78, 0.35), 2.4)


func get_forward_speed() -> float:
	return _forward_speed
