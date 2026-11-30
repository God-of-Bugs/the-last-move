## EntranceGuardTrigger — One-time authorization dialogue when Detective Aarav enters National Reserve Main Hall
extends Area3D

signal entrance_dialogue_started()
signal entrance_dialogue_completed()

const DialogueManagerScript := preload("res://scripts/narrative/dialogue_manager.gd")

var has_triggered: bool = false
var _in_progress: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if has_triggered or _in_progress or not body:
		return
	if not (body.is_in_group("player") or body.name == "Player"):
		return
	if "control_enabled" in body and not body.control_enabled:
		return
	if "visible" in body and not body.visible:
		return

	var reserve_root := get_parent()
	var south_door := reserve_root.find_child("SouthEntranceSecurityDoor", true, false) if reserve_root else null
	if south_door and ("is_locked" in south_door) and south_door.is_locked and not south_door.is_open:
		return

	trigger_entrance_dialogue(body)


func trigger_entrance_dialogue(player_node: Node) -> void:
	if has_triggered or _in_progress:
		return
	has_triggered = true
	_in_progress = true
	entrance_dialogue_started.emit()

	var reserve_root := get_parent()
	var ext_guard := reserve_root.get_node_or_null("ExteriorGuard") as Node3D if reserve_root else null
	if ext_guard and player_node is Node3D:
		var look_pt: Vector3 = (player_node as Node3D).global_position
		look_pt.y = ext_guard.global_position.y
		if ext_guard.global_position.distance_to(look_pt) > 0.2:
			ext_guard.look_at(look_pt, Vector3.UP)
		if "has_greeted" in ext_guard:
			ext_guard.has_greeted = true
		if ext_guard.has_signal("player_greeted"):
			ext_guard.player_greeted.emit("Who's there?")

	if player_node and player_node.has_method("set_player_control_enabled"):
		player_node.set_player_control_enabled(false)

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
		dm.play_dialogue_sequence("reserve_entrance_guard", lines, func(): _finish_dialogue(player_node, ext_guard))
	else:
		_finish_dialogue(player_node, ext_guard)


func _finish_dialogue(player_node: Node, ext_guard: Node) -> void:
	_in_progress = false
	if ext_guard and is_instance_valid(ext_guard):
		if "has_greeted" in ext_guard:
			ext_guard.has_greeted = true
		if ext_guard.has_signal("player_greeted"):
			ext_guard.player_greeted.emit("Who's there?")
		if "custom_greeting" in ext_guard:
			ext_guard.custom_greeting = "Welcome, Detective. Please, go ahead — the main hall is clear for your investigation."

	if player_node and is_instance_valid(player_node):
		if player_node.has_method("set_player_control_enabled"):
			player_node.set_player_control_enabled(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	entrance_dialogue_completed.emit()
