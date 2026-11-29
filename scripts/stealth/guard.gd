## Guard AI — Phase 8 Stealth Foundation
## Single security guard with state machine, FOV line-of-sight detection,
## gradual detection meter, and non-combat failure (checkpoint reset).
## Patch 6 (2026-11-29): warn-first guard (shouts a warning and holds
## before chasing), grace + far-waypoint reset (no catch loop), and a
## real E-to-talk conversation for the friendly ExteriorGuard.
extends CharacterBody3D

const DialogueManagerScript := preload("res://scripts/narrative/dialogue_manager.gd")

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
	ALERT,
	SEARCH,
	RETURN
}

# ─── Exports ─────────────────────────────────────────────────────────────────

@export var walk_speed: float = 2.5
@export var alert_speed: float = 4.0
@export var patrol_waypoints: PackedVector3Array = []

## Field-of-view angle in degrees (half-angle; total cone = 2× this).
@export var fov_half_angle_deg: float = 50.0
## Detection range when player is inside FOV.
@export var vision_range: float = 12.0
## Peripheral (outside FOV) hearing/peripheral range — much shorter.
@export var peripheral_range: float = 3.5

## Detection fills at this rate per second when player is inside FOV + range.
## Patch 6: 0.55 -> 0.35 (0.175 crouched) — the old rate + instant
## re-detection after a checkpoint reset is what built the catch loop.
@export var detection_rate: float = 0.35
## Detection drains at this rate per second when player is out of sight.
@export var drain_rate: float = 0.30
## Suspicious state activates above this threshold.
@export var suspicious_threshold: float = 0.25
## Alert triggers at 1.0.

## How long (seconds) the guard searches after losing detection.
@export var search_duration: float = 6.0
## Rotation speed toward waypoint / target (rad/s).
@export var rotation_speed: float = 3.0

## Waypoint arrival tolerance.
@export var waypoint_tolerance: float = 1.2
## Distance within which the guard can physically catch the player (hostile mode only).
@export var catch_distance: float = 1.8

## Patch 6 warn-first tuning. When the meter hits the suspicious
## threshold the guard STOPS, faces the player, shouts a warning and
## HOLDS for warn_duration seconds instead of charging. Back off past
## warn_backoff_distance, break line of sight, or crouch and the meter
## drains and he goes back to patrol. Stay visible in the open, or
## close within warn_close_distance, and he goes ALERT.
@export var warn_duration: float = 4.0
@export var warn_backoff_distance: float = 8.0
@export var warn_close_distance: float = 4.0

## Investigation friendly guard mode: greets the player upon sighting without hostile chase or teleport.
@export var is_investigation_friendly: bool = true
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

# Patch 6 warn / grace / alertness state.
var _warn_active: bool = false
var _warn_timer: float = 0.0
var _grace_timer: float = 0.0
var _alertness_boost: bool = false
var _talking: bool = false
var _last_dialogue_end_msec: int = -10000

# Internal
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _raycast: RayCast3D = null
var _vision_origin: Node3D = null
var _speech_label: Label3D = null

# ─── Ready ───────────────────────────────────────────────────────────────────

func _ready() -> void:
	_setup_vision_raycast()
	_setup_speech_label()
	_setup_interaction()
	_resolve_player()
	_connect_dialogue()
	_set_state(GuardState.PATROL)


func _connect_dialogue() -> void:
	var dm = DialogueManagerScript.instance
	if dm and dm.has_signal("dialogue_finished"):
		if not dm.dialogue_finished.is_connected(_on_dialogue_finished):
			dm.dialogue_finished.connect(_on_dialogue_finished)


func _on_dialogue_finished(_dialogue_id: String) -> void:
	_talking = false
	_last_dialogue_end_msec = Time.get_ticks_msec()


func _setup_interaction() -> void:
	var interactable := get_node_or_null("InteractionArea") as Interactable
	if interactable:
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

	# Lazy player resolution
	if player_ref == null:
		player_ref = _find_player()

	match current_state:
		GuardState.PATROL:
			_process_patrol(delta)
		GuardState.SUSPICIOUS:
			_process_suspicious(delta)
		GuardState.ALERT:
			_process_alert(delta)
		GuardState.SEARCH:
			_process_search(delta)
		GuardState.RETURN:
			_process_return(delta)

	# Patch 6: if the player walks away mid-conversation, end the
	# talk instead of leaving the dialogue box up across the level.
	# The guard waits — he never follows or teleports the player.
	if _talking and is_investigation_friendly and player_ref:
		if global_position.distance_to(player_ref.global_position) > 5.0:
			var dm = DialogueManagerScript.instance
			if dm and dm.has_method("stop_dialogue"):
				dm.stop_dialogue()

	_update_detection(delta)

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
	_move_toward(world_target, _effective_walk_speed(), delta)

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

	# Patch 6 warn hold: the guard already shouted his warning when
	# this state was entered (see _enter_warn). He gives the player
	# warn_duration seconds to back off before he charges.
	if not _warn_active:
		return
	_warn_timer -= delta
	if player_ref:
		var dist := global_position.distance_to(player_ref.global_position)
		# Walking right up to a guard who just warned you is a
		# provocation — he charges at once, even before the hold ends.
		if dist <= warn_close_distance and _can_see_player():
			_warn_active = false
			_trigger_alert()
			return
	if _warn_timer <= 0.0:
		_warn_active = false
		var can_see := _can_see_player()
		var dist2 := global_position.distance_to(player_ref.global_position) if player_ref else 999.0
		var crouched := bool(player_ref.get("is_crouching")) if player_ref else false
		if can_see and dist2 <= warn_backoff_distance and not crouched:
			# Still standing in the open in front of him: he charges.
			_trigger_alert()
		else:
			# Backed off, crouched, or broke line of sight: he
			# stands down and goes back to patrol.
			detection_meter = 0.0
			detection_meter_changed.emit(0.0)
			_set_state(GuardState.PATROL)


func _process_alert(delta: float) -> void:
	if _is_caught:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	# Catch condition: guard is within catch_distance and has direct line-of-sight to player
	if player_ref:
		var dist := global_position.distance_to(player_ref.global_position)
		if dist <= catch_distance and _can_see_player():
			_is_caught = true
			velocity.x = 0.0
			velocity.z = 0.0
			player_caught.emit()
			return

	# Guard charges toward last known player position.
	if last_known_player_pos != Vector3.ZERO:
		_move_toward(last_known_player_pos, _effective_alert_speed(), delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0


func _process_search(delta: float) -> void:
	# Guard moves toward last known position and waits.
	search_timer -= delta
	if last_known_player_pos != Vector3.ZERO:
		_move_toward(last_known_player_pos, _effective_walk_speed(), delta)

	if search_timer <= 0.0:
		_set_state(GuardState.RETURN)


func _process_return(delta: float) -> void:
	if patrol_waypoints.is_empty():
		_set_state(GuardState.PATROL)
		return

	var target := patrol_waypoints[current_waypoint_index]
	var world_target := (get_parent() as Node3D).to_global(target) if get_parent() is Node3D else target
	_move_toward(world_target, _effective_walk_speed(), delta)

	var flat_dist := Vector2(global_position.x - world_target.x, global_position.z - world_target.z).length()
	if flat_dist <= waypoint_tolerance:
		_set_state(GuardState.PATROL)

# ─── Detection Logic ─────────────────────────────────────────────────────────

func _update_detection(delta: float) -> void:
	if player_ref == null:
		return

	# Patch 6 grace: for _grace_timer seconds after a caught reset
	# the guard cannot detect anyone. This is what breaks the old
	# catch -> hall reset -> instant re-detect loop.
	if _grace_timer > 0.0:
		_grace_timer = maxf(_grace_timer - delta, 0.0)
		if detection_meter != 0.0:
			detection_meter = 0.0
			detection_meter_changed.emit(0.0)
		return

	var can_see := _can_see_player()

	if is_investigation_friendly:
		# Patch 6: no more sight-triggered greeting. The friendly
		# guard only talks when the player presses E (see interact).
		# The old 4s transient line was easy to miss entirely.
		detection_meter = 0.0
		detection_meter_changed.emit(0.0)
		return

	# Patch 6 warn hold: while the guard is shouting his warning the
	# meter is FROZEN. Back off, break line of sight, or crouch and
	# it drains fast; stand in the open and it simply waits.
	if current_state == GuardState.SUSPICIOUS and _warn_active:
		var dist := global_position.distance_to(player_ref.global_position)
		if not can_see or dist > warn_backoff_distance or bool(player_ref.get("is_crouching")):
			detection_meter = maxf(detection_meter - drain_rate * 2.0 * delta, 0.0)
		detection_meter_changed.emit(detection_meter)
		_evaluate_detection_state(can_see)
		return

	if can_see:
		last_known_player_pos = player_ref.global_position
		# Crouch (Patch 5): a crouched player fills the meter half as
		# fast — crouch helps, but it is not invisibility: standing
		# in open ground in front of the guard still gets you caught.
		var crouched := bool(player_ref.get("is_crouching"))
		var rate := _effective_detection_rate() * (0.5 if crouched else 1.0)
		detection_meter = minf(detection_meter + rate * delta, 1.0)
	else:
		detection_meter = maxf(detection_meter - drain_rate * delta, 0.0)

	detection_meter_changed.emit(detection_meter)
	_evaluate_detection_state(can_see)


## Patch 6: effective rates. During the ledger decryption escape the
## guard patrols faster and detects slightly faster — pressure, not
## an instant catch.
func _effective_detection_rate() -> float:
	return detection_rate * (1.3 if _alertness_boost else 1.0)


func _effective_walk_speed() -> float:
	return walk_speed * (1.3 if _alertness_boost else 1.0)


func _effective_alert_speed() -> float:
	return alert_speed * (1.15 if _alertness_boost else 1.0)


## Patch 6: called by GuardManager / the ledger terminal during the
## decryption escape. Boosts patrol speed and detection slightly.
func set_alertness_boost(active: bool) -> void:
	_alertness_boost = active


## Patch 6: called by GuardManager after a caught reset. The guard
## cannot detect anyone until the timer runs out.
func set_detection_grace(seconds: float) -> void:
	_grace_timer = maxf(seconds, 0.0)
	detection_meter = 0.0
	detection_meter_changed.emit(0.0)


func _can_see_player() -> bool:
	if not is_visible_in_tree() or player_ref == null:
		return false

	# ── Distance check ──
	var dist := global_position.distance_to(player_ref.global_position)
	if dist > vision_range:
		return false

	# ── FOV angle check (unless within immediate close peripheral range) ──
	var in_fov := true
	if dist > peripheral_range:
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

	# Crouch (Patch 5): the head target drops from +1.2 m to +0.7 m
	# when the player is crouched, so the vision ray can be blocked
	# by low cover that would not hide a standing detective.
	var head_height := 0.7 if bool(player_ref.get("is_crouching")) else 1.2
	var target_head := player_ref.global_position + Vector3(0.0, head_height, 0.0)
	var local_target := _vision_origin.to_local(target_head)
	_raycast.target_position = local_target

	_raycast.force_raycast_update()
	if _raycast.is_colliding():
		var collider := _raycast.get_collider()
		# If the raycast hits the player (or player's child) — clear LOS
		if collider == player_ref or (collider and collider.get_parent() == player_ref):
			return true
		# Otherwise an obstacle (opaque wall/geometry) is blocking LOS
		return false

	# No collision = direct line-of-sight clear
	return true


func _evaluate_detection_state(can_see: bool) -> void:
	match current_state:
		GuardState.PATROL:
			if detection_meter >= 1.0:
				_trigger_alert()
			elif detection_meter >= suspicious_threshold:
				# Patch 6: warn first — do not go straight to a
				# silent suspicious stand that turns into a chase.
				_enter_warn()
		GuardState.SUSPICIOUS:
			if detection_meter >= 1.0:
				_trigger_alert()
			elif detection_meter <= 0.0 and not can_see:
				# Lost interest → resume patrol
				_set_state(GuardState.PATROL)
		GuardState.ALERT:
			if detection_meter <= 0.0 and not can_see:
				search_timer = search_duration
				_set_state(GuardState.SEARCH)
		GuardState.SEARCH:
			if detection_meter >= suspicious_threshold:
				_trigger_alert()
		GuardState.RETURN:
			if detection_meter >= suspicious_threshold:
				_set_state(GuardState.SUSPICIOUS)

# ─── State Transitions ───────────────────────────────────────────────────────

func _set_state(new_state: GuardState) -> void:
	# Leaving SUSPICIOUS always ends the warn hold (the hold is
	# re-entered only through _enter_warn, never implicitly).
	if new_state != GuardState.SUSPICIOUS:
		_warn_active = false
	current_state = new_state
	var state_name: String = GuardState.keys()[new_state] as String
	guard_state_changed.emit(state_name)


## Patch 6: the warn-first entry. The guard stops, faces the player
## and shouts his warning; _process_suspicious owns the hold timer.
func _enter_warn() -> void:
	_set_state(GuardState.SUSPICIOUS)
	_warn_active = true
	_warn_timer = warn_duration
	_show_warning()


func _show_warning() -> void:
	var warning := "Ruko. Detective, peeche hato — ye area band hai."
	_show_speech_text(warning, 4.0)
	var dbox := _find_dialogue_box()
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line("SECURITY", "\"" + warning + "\"", Color(0.95, 0.45, 0.2, 1.0), 4.0)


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
	global_transform.basis = global_transform.basis.slerp(target_basis, rotation_speed * delta)

# ─── External API ────────────────────────────────────────────────────────────

## Called by GuardManager when the player reaches the stealth checkpoint reset trigger.
func reset_to_patrol() -> void:
	current_state = GuardState.PATROL
	detection_meter = 0.0
	search_timer = 0.0
	last_known_player_pos = Vector3.ZERO
	current_waypoint_index = 0
	_is_caught = false
	_warn_active = false
	_warn_timer = 0.0
	_grace_timer = 0.0
	detection_meter_changed.emit(0.0)
	guard_state_changed.emit("PATROL")
	player_lost.emit()


## Patch 6: called by GuardManager after a caught reset. The guard
## goes back to the FAR end of his patrol (waypoint 0) instead of
## resuming the chase from where he caught the player — combined
## with the 6s detection grace, the catch loop cannot restart.
func return_to_far_waypoint() -> void:
	reset_to_patrol()
	if patrol_waypoints.is_empty():
		return
	var target: Vector3 = patrol_waypoints[0]
	if get_parent() is Node3D:
		target = (get_parent() as Node3D).to_global(target)
	global_position = Vector3(target.x, global_position.y, target.z)
	velocity = Vector3.ZERO
	current_waypoint_index = 0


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


## Patch 6: the friendly ExteriorGuard now has a real conversation
## instead of a one-shot sight greeting. The player presses E
## (the prompt already reads "[E] Speak with Security Officer"),
## the guard talks through DialogueManager, and E advances the
## lines. He stays where he stands and waits until the player
## walks away — he never follows or teleports anyone.
func _talk_lines_first() -> Array:
	var opener := custom_greeting if not custom_greeting.is_empty() else get_time_based_greeting()
	return [
		{"speaker": "SECURITY OFFICER", "text": opener, "color": Color(0.95, 0.85, 0.4)},
		{"speaker": "AARAV", "text": "Eleven seconds of dark, and nothing was stolen. Who was on duty in the service wing?", "color": Color(0.35, 0.75, 0.95)},
		{"speaker": "SECURITY OFFICER", "text": "Service wing's locked after 2 AM. Patrol doesn't know you're cleared — keep your head down in there.", "color": Color(0.95, 0.85, 0.4)},
	]


func _talk_lines_repeat() -> Array:
	return [
		{"speaker": "SECURITY OFFICER", "text": "Service wing, Detective. Patrol doesn't know you're cleared — keep low.", "color": Color(0.95, 0.85, 0.4)},
	]


## Public interaction method called by Interactable area
func interact(_by: Node = null) -> void:
	if not is_investigation_friendly:
		return
	# The E press that just ended a conversation must not instantly
	# restart it: DialogueManager and the player both see the same
	# key event, and either one may run first.
	if Time.get_ticks_msec() - _last_dialogue_end_msec < 500:
		return
	var dm = DialogueManagerScript.instance
	# While a conversation is open, E belongs to DialogueManager
	# (it advances the lines) — not to a fresh interact.
	if dm and dm.is_dialogue_active():
		return
	if dm == null:
		_show_transient_greeting()
		return
	_talking = true
	if has_greeted:
		dm.play_dialogue_sequence("exterior_guard_reminder", _talk_lines_repeat())
	else:
		has_greeted = true
		player_greeted.emit(custom_greeting if not custom_greeting.is_empty() else get_time_based_greeting())
		dm.play_dialogue_sequence("exterior_guard_intro", _talk_lines_first())


func _show_transient_greeting() -> void:
	var greeting := custom_greeting if not custom_greeting.is_empty() else get_time_based_greeting()
	_show_speech_text(greeting, 3.5)
	var dbox := _find_dialogue_box()
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line("SECURITY OFFICER", "\"" + greeting + "\"", Color(0.95, 0.85, 0.4, 1.0), 4.0)


func _show_speech_text(speech_text: String, duration: float = 3.5) -> void:
	if _speech_label:
		_speech_label.text = "[ SECURITY ]\n\"" + speech_text + "\""
		_speech_label.visible = true
		_speech_label.modulate.a = 1.0
		var t := create_tween()
		t.tween_interval(duration)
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
