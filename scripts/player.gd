extends CharacterBody3D

@export var walk_speed := 4.0
@export var sprint_speed := 6.5
@export var accel := 12.0
@export var mouse_sens := 0.002

@onready var pivot: Node3D = $CameraPivot
@onready var spring: SpringArm3D = $CameraPivot/SpringArm3D
@onready var model: Node3D = $Model
@onready var interact_area: Area3D = $Model/InteractArea
@onready var prompt_label: Label = $CanvasLayer/PromptLabel

var current_interactable: Interactable = null
var control_enabled: bool = true

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group("player")
	_setup_inputs()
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


func _setup_inputs() -> void:
	var keys := {
		"move_forward": KEY_W,
		"move_back": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"sprint": KEY_SHIFT,
		"interact": KEY_E,
		"case_log": KEY_TAB,
		"evidence_board": KEY_B,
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
	
func _process(_delta: float) -> void:
	_update_interactable()


func _update_interactable() -> void:
	var closest: Interactable = null
	var best := INF
	for a in interact_area.get_overlapping_areas():
		if a is Interactable:
			var candidate := a as Interactable
			if not candidate.prompt_text.is_empty():
				var d := global_position.distance_to(a.global_position)
				if d < best:
					best = d
					closest = candidate
	current_interactable = closest
	prompt_label.text = ("[E] " + closest.prompt_text) if (closest and not closest.prompt_text.is_empty()) else ""
