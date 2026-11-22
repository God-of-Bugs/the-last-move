## BiometricSecurityDoor — High-Security Sliding Door at Biometric Portal
## Controls the heavy bi-parting sliding security door at the Main Vault Entrance.
## Interfaces with BiometricReader, synchronizes collision with animation, and prevents unverified bypass.
class_name BiometricSecurityDoor
extends Node3D

signal door_opened()
signal door_closed()
signal door_state_changed(is_open: bool)

@export var open_duration: float = 1.8
@export var close_duration: float = 1.8
@export var slide_distance: float = 2.35  # Retraction distance for each leaf
@export var is_locked: bool = true
@export var locked_message: String = ""
@export var locked_speaker: String = "SECURITY INTERLOCK"

@onready var leaf_north: AnimatableBody3D = get_node_or_null("DoorLeaf_North") as AnimatableBody3D
@onready var leaf_south: AnimatableBody3D = get_node_or_null("DoorLeaf_South") as AnimatableBody3D
@onready var leaf_west: AnimatableBody3D = get_node_or_null("DoorLeaf_West") as AnimatableBody3D
@onready var leaf_east: AnimatableBody3D = get_node_or_null("DoorLeaf_East") as AnimatableBody3D
@onready var doorway_sensor: Area3D = get_node_or_null("DoorwaySensor") as Area3D
@onready var interactable: Interactable = get_node_or_null("Interactable") as Interactable

var is_open: bool = false
var is_animating: bool = false

var _north_closed_z: float = -1.175
var _south_closed_z: float = 1.175
var _west_closed_x: float = -0.45
var _east_closed_x: float = 0.45
var _is_z_axis: bool = true
var _tween: Tween = null


func _ready() -> void:
	if leaf_north and leaf_south:
		_is_z_axis = true
		leaf_north.sync_to_physics = false
		leaf_south.sync_to_physics = false
		_north_closed_z = leaf_north.position.z
		_south_closed_z = leaf_south.position.z
	elif leaf_west and leaf_east:
		_is_z_axis = false
		leaf_west.sync_to_physics = false
		leaf_east.sync_to_physics = false
		_west_closed_x = leaf_west.position.x
		_east_closed_x = leaf_east.position.x

	if interactable:
		_update_interactable_prompt()
		if not interactable.interacted.is_connected(_on_interacted):
			interactable.interacted.connect(_on_interacted)

	if doorway_sensor:
		if not doorway_sensor.body_entered.is_connected(_on_doorway_sensor_body_entered):
			doorway_sensor.body_entered.connect(_on_doorway_sensor_body_entered)

	_update_collision(true)


func _update_interactable_prompt() -> void:
	if interactable == null:
		return
	if is_open:
		interactable.prompt_text = "Close Security Gate"
	elif is_locked:
		interactable.prompt_text = "Gate Locked — Scan Biometrics at Terminal"
	else:
		interactable.prompt_text = "Open Security Gate"


func _on_interacted(_by: Node = null) -> void:
	if is_animating:
		return

	if is_open:
		if _is_player_in_doorway():
			_show_blocked_feedback()
			return
		close_door()
	else:
		if is_locked:
			_show_locked_feedback()
			return
		open_door()


func open_door() -> void:
	if is_open or is_animating:
		return

	is_locked = false
	is_animating = true
	if _tween and _tween.is_valid():
		_tween.kill()

	if is_inside_tree():
		_tween = create_tween().set_parallel(true)
		_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

		if _is_z_axis:
			var target_north_z := _north_closed_z - slide_distance
			var target_south_z := _south_closed_z + slide_distance
			if leaf_north:
				_tween.tween_property(leaf_north, "position:z", target_north_z, open_duration)
			if leaf_south:
				_tween.tween_property(leaf_south, "position:z", target_south_z, open_duration)
		else:
			var target_west_x := _west_closed_x - slide_distance
			var target_east_x := _east_closed_x + slide_distance
			if leaf_west:
				_tween.tween_property(leaf_west, "position:x", target_west_x, open_duration)
			if leaf_east:
				_tween.tween_property(leaf_east, "position:x", target_east_x, open_duration)

		_tween.chain().tween_callback(_on_open_finished)
	else:
		_on_open_finished()


func _on_open_finished() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if _is_z_axis:
		if leaf_north:
			leaf_north.position.z = _north_closed_z - slide_distance
		if leaf_south:
			leaf_south.position.z = _south_closed_z + slide_distance
	else:
		if leaf_west:
			leaf_west.position.x = _west_closed_x - slide_distance
		if leaf_east:
			leaf_east.position.x = _east_closed_x + slide_distance

	is_open = true
	is_animating = false
	_update_collision(false)
	_update_interactable_prompt()
	door_opened.emit()
	door_state_changed.emit(true)


func close_door() -> void:
	if not is_open or is_animating:
		return

	if _is_player_in_doorway():
		_show_blocked_feedback()
		return

	is_animating = true
	_update_collision(true)

	if _tween and _tween.is_valid():
		_tween.kill()

	if is_inside_tree():
		_tween = create_tween().set_parallel(true)
		_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

		if _is_z_axis:
			if leaf_north:
				_tween.tween_property(leaf_north, "position:z", _north_closed_z, close_duration)
			if leaf_south:
				_tween.tween_property(leaf_south, "position:z", _south_closed_z, close_duration)
		else:
			if leaf_west:
				_tween.tween_property(leaf_west, "position:x", _west_closed_x, close_duration)
			if leaf_east:
				_tween.tween_property(leaf_east, "position:x", _east_closed_x, close_duration)

		_tween.chain().tween_callback(_on_close_finished)
	else:
		_on_close_finished()


func _on_close_finished() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if _is_z_axis:
		if leaf_north:
			leaf_north.position.z = _north_closed_z
		if leaf_south:
			leaf_south.position.z = _south_closed_z
	else:
		if leaf_west:
			leaf_west.position.x = _west_closed_x
		if leaf_east:
			leaf_east.position.x = _east_closed_x

	is_open = false
	is_animating = false
	is_locked = true
	_update_collision(true)
	_update_interactable_prompt()
	door_closed.emit()
	door_state_changed.emit(false)


func unlock() -> void:
	is_locked = false
	_update_interactable_prompt()


func lock() -> void:
	is_locked = true
	_update_interactable_prompt()


func _update_collision(solid: bool) -> void:
	var leaves: Array[AnimatableBody3D] = [leaf_north, leaf_south, leaf_west, leaf_east]
	for leaf in leaves:
		if leaf:
			var col := leaf.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if col:
				col.set_deferred("disabled", not solid)
			leaf.collision_layer = 1 if solid else 0
			leaf.collision_mask = 1 if solid else 0


func reverse_to_open() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	is_animating = false
	is_open = false
	open_door()


func _on_doorway_sensor_body_entered(body: Node3D) -> void:
	if not is_open and is_animating:
		var is_p := false
		if body is CharacterBody3D and (body.is_in_group("player") or body.name == "Player"):
			is_p = true
		else:
			for child in body.get_children():
				if child is CharacterBody3D and (child.is_in_group("player") or child.name == "Player"):
					is_p = true
					break
		if is_p:
			reverse_to_open()
			_show_blocked_feedback()


func _is_player_in_doorway() -> bool:
	if doorway_sensor == null:
		return false
	for b in doorway_sensor.get_overlapping_bodies():
		if b is CharacterBody3D and (b.is_in_group("player") or b.name == "Player"):
			return true
		for child in b.get_children():
			if child is CharacterBody3D and (child.is_in_group("player") or child.name == "Player"):
				return true
	return false


func _show_locked_feedback() -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	if not root:
		return
	var dbox = root.find_child("DialogueBox", true, false)
	if dbox and dbox.has_method("show_transient_line"):
		var msg := locked_message if not locked_message.is_empty() else "Outer Main Gate locked. Please scan Level 4 biometric clearance at the terminal beside the gate."
		dbox.show_transient_line(locked_speaker, msg, Color(0.95, 0.45, 0.2), 3.0)


func _show_blocked_feedback() -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	if not root:
		return
	var dbox = root.find_child("DialogueBox", true, false)
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line("SAFETY SENSOR", "Doorway blocked. Clear threshold to close.", Color(0.95, 0.2, 0.1), 2.5)
