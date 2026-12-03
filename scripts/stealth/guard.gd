## Guard AI — Phase 8 Stealth Foundation
## Single security guard with state machine, FOV line-of-sight detection,
## gradual detection meter, and non-combat failure (checkpoint reset).
extends CharacterBody3D

signal detection_meter_changed(value: float)
signal player_detected()
signal player_caught()
signal player_lost()
signal guard_state_changed(new_state: String)
signal patrol_reached_waypoint(index: int)
signal player_greeted(greeting_text: String)

# ─── Enums ───────────────────────────────────────────────────────────────────

enum GuardState {
	PATROL,
	SUSPICIOUS,
	WARN,
	ALERT,
	SEARCH,
	RETURN
}

# ─── Exports ─────────────────────────────────────────────────────────────────

@export var walk_speed: float = 2.5
@export var alert_speed: float = 4.8
@export var patrol_waypoints: PackedVector3Array = []

## Field-of-view angle in degrees (half-angle; total cone = 2× this).
@export var fov_half_angle_deg: float = 50.0
## Detection range when player is inside FOV.
@export var vision_range: float = 12.0
## Peripheral (outside FOV) hearing/peripheral range — much shorter.
@export var peripheral_range: float = 3.5

## Detection fills at this rate per second when player is inside FOV + range.
@export var detection_rate: float = 0.55
## Detection drains at this rate per second when player is out of sight.
@export var drain_rate: float = 0.30
## Suspicious state activates above this threshold.
@export var suspicious_threshold: float = 0.25
## Warning state activates before full Alert chase.
@export var warn_threshold: float = 0.68
## Brief warning hold time giving player fair chance to break sight before pursuit.
@export var warn_hold_duration: float = 1.1
## Detection range & rate multipliers when player is crouched in cover.
@export var crouch_vision_factor: float = 0.68
@export var crouch_rate_factor: float = 0.52
## Immunity grace period (seconds) right after a checkpoint reset.
@export var reset_grace_duration: float = 2.5
## Alert triggers at 1.0.
## If false, hostile patrol & detection wait in standby until GuardManager enables Service Wing stealth.
@export var stealth_active: bool = true

## How long (seconds) the guard searches after losing detection.
@export var search_duration: float = 6.0
## Rotation speed toward waypoint / target (rad/s).
@export var rotation_speed: float = 3.0

## Waypoint arrival tolerance.
@export var waypoint_tolerance: float = 1.2
## Distance within which the guard can physically catch the player (hostile mode only).
@export var catch_distance: float = 1.8

## Investigation friendly guard mode: greets the player upon sighting without hostile chase or teleport.
@export var is_investigation_friendly: bool = true
## Whether friendly guards automatically trigger a greeting line upon spotting the player.
@export var auto_greet_on_sight: bool = false
## Optional custom security line for stationary checkpoints. If empty, uses get_time_based_greeting().
@export var custom_greeting: String = ""
## In-game time string (e.g. "02:17", "14:30") or hour value. Defaults to "02:17" (canonical blackout lore).
@export var in_game_time_str: String = "02:17"
## In-game time hour (0-23). The canon narrative takes place during the night (~02:17 AM).
@export var in_game_hour: int = 2
## In-game time minute (0-59).
@export var in_game_minute: int = 17

# ─── State ───────────────────────────────────────────────────────────────────

var current_state: GuardState = GuardState.PATROL
var detection_meter: float = 0.0
var current_waypoint_index: int = 0
var search_timer: float = 0.0
var last_known_player_pos: Vector3 = Vector3.ZERO
var player_ref: CharacterBody3D = null
var _is_caught: bool = false
var has_greeted: bool = false

# Internal
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _raycast: RayCast3D = null
var _vision_origin: Node3D = null
var _speech_label: Label3D = null
var _warn_timer: float = 0.0
var _grace_timer: float = 0.0
var _spawn_local_pos: Vector3 = Vector3.ZERO
var _spawn_local_rot: Vector3 = Vector3.ZERO
var _anim_phase: float = 0.0
var _scripted_move_active: bool = false
var _scripted_target_world: Vector3 = Vector3.ZERO
var _scripted_speed: float = 2.2
var _scripted_arrival_dist: float = 0.25
var _scripted_has_face_target: bool = false
var _scripted_face_world: Vector3 = Vector3.ZERO
var _scripted_on_arrived: Callable = Callable()
@onready var _left_leg: Node3D = get_node_or_null("Model/LeftLeg") as Node3D
@onready var _right_leg: Node3D = get_node_or_null("Model/RightLeg") as Node3D
@onready var _left_arm: Node3D = get_node_or_null("Model/LeftArm") as Node3D
@onready var _right_arm: Node3D = get_node_or_null("Model/RightArm") as Node3D
@onready var _flashlight: SpotLight3D = get_node_or_null("Model/RightArm/FlashlightCasing/Flashlight") as SpotLight3D

# ─── Ready ───────────────────────────────────────────────────────────────────

func _ready() -> void:
	_spawn_local_pos = position
	_spawn_local_rot = rotation
	_setup_vision_raycast()
	_setup_speech_label()
	_setup_interaction()
	if is_investigation_friendly and _flashlight:
		_flashlight.shadow_enabled = false
	_resolve_player()
	_set_state(GuardState.PATROL)


func _setup_interaction() -> void:
	var interactable := get_node_or_null("InteractionArea") as Interactable
	if interactable:
		if not is_investigation_friendly:
			interactable.prompt_text = ""
			interactable.monitoring = false
			interactable.monitorable = false
			return
		if not interactable.interacted.is_connected(_on_interacted):
			interactable.interacted.connect(_on_interacted)


func _on_interacted(_by: Node = null) -> void:
	interact(_by)


func _setup_vision_raycast() -> void:
	# If VisionOrigin already exists in the scene hierarchy (e.g. from guard.tscn), reuse it
	_vision_origin = get_node_or_null("VisionOrigin") as Node3D
	if _vision_origin == null:
		_vision_origin = Node3D.new()
		_vision_origin.name = "VisionOrigin"
		_vision_origin.position = Vector3(0.0, 1.65, 0.0)
		add_child(_vision_origin)

	_raycast = _vision_origin.get_node_or_null("VisionRayCast") as RayCast3D
	if _raycast == null:
		_raycast = RayCast3D.new()
		_raycast.name = "VisionRayCast"
		_raycast.enabled = true
		_raycast.collision_mask = 1  # Default world geometry only (layer 1)
		_raycast.exclude_parent = true
		_vision_origin.add_child(_raycast)
	else:
		_raycast.enabled = true
		_raycast.collision_mask = 1
		_raycast.exclude_parent = true


func _setup_speech_label() -> void:
	_speech_label = get_node_or_null("SpeechLabel") as Label3D
	if _speech_label == null:
		_speech_label = Label3D.new()
		_speech_label.name = "SpeechLabel"
		_speech_label.position = Vector3(0.0, 2.1, 0.0)
		_speech_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_speech_label.font_size = 22
		_speech_label.outline_size = 4
		_speech_label.modulate = Color(0.95, 0.9, 0.7, 1.0)
		_speech_label.outline_modulate = Color(0.05, 0.05, 0.05, 1.0)
		_speech_label.visible = false
		add_child(_speech_label)


func _resolve_player() -> void:
	if player_ref == null:
		player_ref = _find_player()

# ─── Physics Process ─────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	_apply_gravity(delta)

	if _scripted_move_active:
		_process_scripted_movement(delta)
		_update_patrol_animation(delta)
		_update_flashlight_feedback()
		move_and_slide()
		return

	if _scripted_has_face_target and is_investigation_friendly:
		var face_dir := (_scripted_face_world - global_position)
		face_dir.y = 0.0
		if face_dir.length_squared() > 0.001:
			_rotate_toward_dir(face_dir.normalized(), delta * 2.8)
			var cur_fwd := -global_transform.basis.z
			cur_fwd.y = 0.0
			if cur_fwd.length_squared() > 0.001 and cur_fwd.normalized().angle_to(face_dir.normalized()) < 0.04:
				_scripted_has_face_target = false

	if not stealth_active and not is_investigation_friendly:
		velocity.x = 0.0
		velocity.z = 0.0
		detection_meter = 0.0
		move_and_slide()
		return

	if _grace_timer > 0.0:
		_grace_timer = maxf(0.0, _grace_timer - delta)

	# Lazy player resolution
	if player_ref == null:
		player_ref = _find_player()

	match current_state:
		GuardState.PATROL:
			_process_patrol(delta)
		GuardState.SUSPICIOUS:
			_process_suspicious(delta)
		GuardState.WARN:
			_process_warn(delta)
		GuardState.ALERT:
			_process_alert(delta)
		GuardState.SEARCH:
			_process_search(delta)
		GuardState.RETURN:
			_process_return(delta)

	_update_detection(delta)
	_update_patrol_animation(delta)
	_update_flashlight_feedback()

	move_and_slide()


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		# Do not fall into void while surrounding city chunks are still unstreamed
		if is_inside_tree() and get_world_3d():
			var space := get_world_3d().direct_space_state
			var q := PhysicsRayQueryParameters3D.create(
				global_position + Vector3(0.0, 0.5, 0.0),
				global_position + Vector3(0.0, -4.5, 0.0)
			)
			q.exclude = [get_rid()]
			if space.intersect_ray(q).is_empty():
				velocity.y = 0.0
				return
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

# ─── State Processors ────────────────────────────────────────────────────────

func _process_patrol(delta: float) -> void:
	if patrol_waypoints.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var target := patrol_waypoints[current_waypoint_index]
	var world_target := (get_parent() as Node3D).to_global(target) if get_parent() is Node3D else target
	_move_toward(world_target, walk_speed, delta)

	var flat_dist := Vector2(global_position.x - world_target.x, global_position.z - world_target.z).length()
	if flat_dist <= waypoint_tolerance:
		current_waypoint_index = (current_waypoint_index + 1) % patrol_waypoints.size()
		patrol_reached_waypoint.emit(current_waypoint_index)


func _process_suspicious(delta: float) -> void:
	# Guard slows and faces toward last known direction.
	if player_ref:
		var dir_to_player := (player_ref.global_position - global_position).normalized()
		_rotate_toward_dir(dir_to_player, delta)
	# Locomotion paused during suspicious — guard stays in place.
	velocity.x = 0.0
	velocity.z = 0.0


func _process_warn(delta: float) -> void:
	if player_ref:
		var dir_to_player := (player_ref.global_position - global_position).normalized()
		_rotate_toward_dir(dir_to_player, delta * 1.4)
	velocity.x = 0.0
	velocity.z = 0.0
	_warn_timer = maxf(0.0, _warn_timer - delta)


func _process_alert(delta: float) -> void:
	if _is_caught:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	# Catch condition: guard is within catch_distance and has direct line-of-sight to player
	if player_ref and _grace_timer <= 0.0:
		var dist := global_position.distance_to(player_ref.global_position)
		if dist <= catch_distance and _can_see_player():
			_is_caught = true
			velocity.x = 0.0
			velocity.z = 0.0
			player_caught.emit()
			return

	# Guard charges toward last known player position.
	if last_known_player_pos != Vector3.ZERO:
		_move_toward(last_known_player_pos, alert_speed, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0


func _process_search(delta: float) -> void:
	# Guard moves toward last known position and waits.
	search_timer -= delta
	if last_known_player_pos != Vector3.ZERO:
		_move_toward(last_known_player_pos, walk_speed, delta)

	if search_timer <= 0.0:
		_set_state(GuardState.RETURN)


func _process_return(delta: float) -> void:
	if patrol_waypoints.is_empty():
		_set_state(GuardState.PATROL)
		return

	var target := patrol_waypoints[current_waypoint_index]
	var world_target := (get_parent() as Node3D).to_global(target) if get_parent() is Node3D else target
	_move_toward(world_target, walk_speed, delta)

	var flat_dist := Vector2(global_position.x - world_target.x, global_position.z - world_target.z).length()
	if flat_dist <= waypoint_tolerance:
		_set_state(GuardState.PATROL)

# ─── Detection Logic ─────────────────────────────────────────────────────────

func _update_detection(delta: float) -> void:
	if player_ref == null:
		return

	var can_see := _can_see_player()

	if is_investigation_friendly:
		if auto_greet_on_sight and can_see and not has_greeted:
			has_greeted = true
			_trigger_greeting()
		detection_meter = 0.0
		detection_meter_changed.emit(0.0)
		return

	if _grace_timer > 0.0 or (not stealth_active and not is_investigation_friendly):
		detection_meter = 0.0
		detection_meter_changed.emit(0.0)
		return

	var player_crouched: bool = bool(player_ref.get("is_crouching")) if player_ref else false
	var eff_rate: float = detection_rate * (crouch_rate_factor if player_crouched else 1.0)

	if can_see:
		last_known_player_pos = player_ref.global_position
		if current_state == GuardState.WARN and _warn_timer > 0.0:
			# Hold near 0.85 during brief WARN grace before locking ALERT pursuit
			detection_meter = min(detection_meter + eff_rate * 0.35 * delta, 0.96)
		else:
			detection_meter = min(detection_meter + eff_rate * delta, 1.0)
	else:
		detection_meter = max(detection_meter - drain_rate * delta, 0.0)

	detection_meter_changed.emit(detection_meter)
	_evaluate_detection_state(can_see)


func _can_see_player() -> bool:
	if not is_visible_in_tree() or player_ref == null:
		return false

	var player_crouched: bool = bool(player_ref.get("is_crouching"))
	var eff_vision_range: float = vision_range * (crouch_vision_factor if player_crouched else 1.0)
	var eff_peripheral_range: float = peripheral_range * (0.65 if player_crouched else 1.0)

	# ── Distance check ──
	var dist := global_position.distance_to(player_ref.global_position)
	if dist > eff_vision_range:
		return false

	# ── FOV angle check (unless within immediate close peripheral range) ──
	var in_fov := true
	if dist > eff_peripheral_range:
		var dir_to_player := (player_ref.global_position - global_position).normalized()
		var guard_forward := -global_transform.basis.z  # Godot: forward = -Z
		var angle_deg := rad_to_deg(guard_forward.angle_to(dir_to_player))
		if angle_deg > fov_half_angle_deg:
			in_fov = false

	if not in_fov:
		return false

	# ── Line-of-sight raycast (MUST be checked: never see through opaque walls) ──
	if _raycast == null:
		return false

	var target_height := -0.15 if player_crouched else 0.45
	var target_head := player_ref.global_position + Vector3(0.0, target_height, 0.0)
	var local_target := _vision_origin.to_local(target_head)
	_raycast.target_position = local_target

	_raycast.force_raycast_update()
	if _raycast.is_colliding():
		var collider := _raycast.get_collider()
		# If the raycast hits the player (or player's child) — clear LOS
		if collider == player_ref or (collider and collider.get_parent() == player_ref):
			return true
		# Otherwise an obstacle (opaque wall/cover geometry) is blocking LOS
		return false

	# No collision = direct line-of-sight clear
	return true


func _evaluate_detection_state(can_see: bool) -> void:
	match current_state:
		GuardState.PATROL:
			if detection_meter >= 1.0:
				_trigger_alert()
			elif detection_meter >= warn_threshold:
				_enter_warn()
			elif detection_meter >= suspicious_threshold:
				_set_state(GuardState.SUSPICIOUS)
		GuardState.SUSPICIOUS:
			if detection_meter >= 1.0:
				_trigger_alert()
			elif detection_meter >= warn_threshold:
				_enter_warn()
			elif detection_meter <= 0.0 and not can_see:
				# Lost interest → resume patrol
				_set_state(GuardState.PATROL)
		GuardState.WARN:
			if not can_see and detection_meter < suspicious_threshold:
				_set_state(GuardState.SUSPICIOUS if detection_meter > 0.0 else GuardState.PATROL)
			elif can_see and _warn_timer <= 0.0 and detection_meter >= 0.92:
				detection_meter = 1.0
				_trigger_alert()
		GuardState.ALERT:
			if detection_meter <= 0.0 and not can_see:
				search_timer = search_duration
				_set_state(GuardState.SEARCH)
		GuardState.SEARCH:
			if detection_meter >= warn_threshold:
				_trigger_alert()
		GuardState.RETURN:
			if detection_meter >= suspicious_threshold:
				_set_state(GuardState.SUSPICIOUS)


func _enter_warn() -> void:
	if current_state == GuardState.WARN:
		return
	_warn_timer = warn_hold_duration
	_set_state(GuardState.WARN)
	if _speech_label:
		_speech_label.text = "[ ! ] WHO'S THERE?!"
		_speech_label.modulate = Color(1.0, 0.72, 0.2, 1.0)
		_speech_label.visible = true
		var tw := create_tween()
		tw.tween_interval(1.3)
		tw.tween_callback(func():
			if _speech_label and current_state != GuardState.ALERT:
				_speech_label.visible = false
		)

# ─── State Transitions ───────────────────────────────────────────────────────

func _set_state(new_state: GuardState) -> void:
	current_state = new_state
	var state_name: String = GuardState.keys()[new_state] as String
	guard_state_changed.emit(state_name)


func _trigger_alert() -> void:
	if current_state == GuardState.ALERT:
		return
	_set_state(GuardState.ALERT)
	player_detected.emit()

# ─── Movement Helpers ────────────────────────────────────────────────────────

func _move_toward(target: Vector3, speed: float, delta: float) -> void:
	var flat_target := Vector3(target.x, global_position.y, target.z)
	var dir := (flat_target - global_position).normalized()
	_rotate_toward_dir(dir, delta)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed


func _rotate_toward_dir(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.001:
		return
	var flat_dir := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat_dir.length_squared() < 0.001:
		return
	var target_basis := Basis.looking_at(flat_dir, Vector3.UP)
	var cur_scale := global_transform.basis.get_scale()
	var ortho_cur := global_transform.basis.orthonormalized()
	global_transform.basis = ortho_cur.slerp(target_basis, clampf(rotation_speed * delta, 0.0, 1.0)).scaled(cur_scale)

func _process_scripted_movement(delta: float) -> void:
	var flat_delta := Vector3(_scripted_target_world.x - global_position.x, 0.0, _scripted_target_world.z - global_position.z)
	var dist := flat_delta.length()
	if dist <= _scripted_arrival_dist:
		velocity.x = 0.0
		velocity.z = 0.0
		_scripted_move_active = false
		var cb := _scripted_on_arrived
		_scripted_on_arrived = Callable()
		if cb.is_valid():
			cb.call()
		return

	var dir := flat_delta / dist
	_rotate_toward_dir(dir, delta * 1.6)
	var eff_speed := _scripted_speed
	if dist < 0.45:
		eff_speed = lerpf(0.85, _scripted_speed, clampf(dist / 0.45, 0.0, 1.0))
	velocity.x = dir.x * eff_speed
	velocity.z = dir.z * eff_speed


## Moves a friendly/cinematic guard smoothly along the floor to a world target.
func move_to_world_position(
	target_world: Vector3,
	speed: float = 2.2,
	arrival_dist: float = 0.25,
	face_after_world: Vector3 = Vector3.INF,
	on_arrived: Callable = Callable()
) -> void:
	_scripted_target_world = target_world
	_scripted_speed = maxf(speed, 0.5)
	_scripted_arrival_dist = maxf(arrival_dist, 0.08)
	_scripted_has_face_target = face_after_world.is_finite()
	_scripted_face_world = face_after_world if _scripted_has_face_target else Vector3.ZERO
	_scripted_on_arrived = on_arrived
	_scripted_move_active = true


## Smoothly rotates the guard toward a world position while stationary.
func set_face_world_target(target_world: Vector3) -> void:
	_scripted_has_face_target = true
	_scripted_face_world = target_world


## Stops any active scripted walk without affecting normal patrol state.
func cancel_scripted_movement() -> void:
	_scripted_move_active = false
	_scripted_has_face_target = false
	_scripted_on_arrived = Callable()
	velocity.x = 0.0
	velocity.z = 0.0


## Enables or disables the guard's Interactable prompt area cleanly.
func set_interaction_enabled(enabled: bool) -> void:
	var interactable := get_node_or_null("InteractionArea") as Interactable
	if interactable:
		interactable.set_deferred("monitoring", enabled)
		interactable.set_deferred("monitorable", enabled)
		interactable.prompt_text = "Speak with Security Officer" if enabled else ""


# ─── External API ────────────────────────────────────────────────────────────

func set_stealth_active(active: bool) -> void:
	stealth_active = active
	if not active:
		detection_meter = 0.0
		_is_caught = false
		velocity.x = 0.0
		velocity.z = 0.0
		if _speech_label:
			_speech_label.visible = false
		detection_meter_changed.emit(0.0)


## Called by GuardManager when the player reaches the stealth checkpoint reset trigger.
func reset_to_patrol() -> void:
	current_state = GuardState.PATROL
	detection_meter = 0.0
	search_timer = 0.0
	_warn_timer = 0.0
	_grace_timer = reset_grace_duration
	last_known_player_pos = Vector3.ZERO
	current_waypoint_index = 0
	_is_caught = false
	velocity = Vector3.ZERO
	if not patrol_waypoints.is_empty():
		position = patrol_waypoints[0]
	elif _spawn_local_pos != Vector3.ZERO:
		position = _spawn_local_pos
	rotation = _spawn_local_rot
	if _speech_label:
		_speech_label.visible = false
	detection_meter_changed.emit(0.0)
	guard_state_changed.emit("PATROL")
	player_lost.emit()


func _update_patrol_animation(delta: float) -> void:
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if horiz_speed > 0.15:
		_anim_phase = wrapf(_anim_phase + horiz_speed * 2.4 * delta, 0.0, TAU)
		var sw := sin(_anim_phase) * 0.34
		if _left_leg:
			_left_leg.rotation.x = sw
		if _right_leg:
			_right_leg.rotation.x = -sw
		if _left_arm:
			_left_arm.rotation.x = -sw * 0.7
		if _right_arm:
			_right_arm.rotation.x = sw * 0.25
	else:
		for limb in [_left_leg, _right_leg, _left_arm, _right_arm]:
			if limb:
				limb.rotation.x = lerpf(limb.rotation.x, 0.0, 8.0 * delta)


func _update_flashlight_feedback() -> void:
	if not _flashlight:
		return
	match current_state:
		GuardState.PATROL, GuardState.RETURN:
			_flashlight.light_color = Color(1.0, 0.96, 0.85, 1.0)
			_flashlight.light_energy = 2.5
		GuardState.SUSPICIOUS, GuardState.SEARCH:
			_flashlight.light_color = Color(1.0, 0.76, 0.28, 1.0)
			_flashlight.light_energy = 3.0
		GuardState.WARN:
			_flashlight.light_color = Color(1.0, 0.52, 0.16, 1.0)
			_flashlight.light_energy = 3.4
		GuardState.ALERT:
			_flashlight.light_color = Color(1.0, 0.25, 0.18, 1.0)
			_flashlight.light_energy = 3.8


func _find_player() -> CharacterBody3D:
	if get_parent() != null:
		var p := get_parent().get_node_or_null("Player") as CharacterBody3D
		if p != null:
			return p
	var tree := get_tree()
	if tree != null:
		if tree.current_scene != null:
			var p := tree.current_scene.get_node_or_null("Player") as CharacterBody3D
			if p != null:
				return p
		var players := tree.get_nodes_in_group("player")
		if not players.is_empty() and players[0] is CharacterBody3D:
			return players[0] as CharacterBody3D
	return null


# ─── Investigation Greeting System ──────────────────────────────────────────

func get_current_in_game_time() -> Dictionary:
	var h := in_game_hour
	var m := in_game_minute
	if not in_game_time_str.is_empty() and ":" in in_game_time_str:
		var parts := in_game_time_str.split(":")
		if parts.size() >= 2:
			h = parts[0].to_int()
			m = parts[1].to_int()
	return {"hour": h, "minute": m}


func get_time_based_greeting(hour: int = -1, minute: int = -1) -> String:
	if hour < 0:
		var t := get_current_in_game_time()
		hour = t["hour"]
		minute = t["minute"]

	if hour >= 5 and hour < 12:
		return "Good morning."
	elif hour >= 12 and hour < 17:
		return "Good afternoon."
	elif hour >= 17 and hour < 21:
		return "Good evening."
	else: # 21:00 to 04:59
		return "Good evening."


func _trigger_greeting() -> void:
	var greeting := custom_greeting if not custom_greeting.is_empty() else get_time_based_greeting()
	player_greeted.emit(greeting)
	_show_greeting_speech(greeting)
	var dbox := _find_dialogue_box()
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line("SECURITY OFFICER", "\"" + greeting + "\"", Color(0.95, 0.85, 0.4, 1.0), 4.0)


## Public interaction method called by Interactable area
func interact(_by: Node = null) -> void:
	if not is_investigation_friendly:
		return
	_trigger_greeting()


func _show_greeting_speech(greeting_text: String) -> void:
	if _speech_label:
		_speech_label.text = "[ SECURITY ]\n\"" + greeting_text + "\""
		_speech_label.visible = true
		_speech_label.modulate.a = 1.0
		var t := create_tween()
		t.tween_interval(3.5)
		t.tween_property(_speech_label, "modulate:a", 0.0, 0.5)
		t.tween_callback(func():
			if _speech_label:
				_speech_label.visible = false
		)


func _find_dialogue_box() -> Node:
	if get_parent():
		var ui = get_parent().get_node_or_null("UI")
		if ui:
			var dbox = ui.get_node_or_null("DialogueBox")
			if dbox:
				return dbox
	var tree := get_tree()
	if tree:
		if tree.current_scene:
			var dbox = tree.current_scene.get_node_or_null("UI/DialogueBox")
			if dbox:
				return dbox
		var boxes = tree.get_nodes_in_group("dialogue_box")
		if not boxes.is_empty():
			return boxes[0]
	return null


func reset_greeting() -> void:
	has_greeted = false
	if _speech_label:
		_speech_label.visible = false
