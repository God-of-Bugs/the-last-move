## BiometricSecurityDoor — High-Security Sliding Door at Biometric Portal
## Controls the heavy bi-parting sliding security door at the screenshot location (Vestibule North wall).
## Interfaces with BiometricReader, synchronizes collision with animation, and prevents unverified bypass.
class_name BiometricSecurityDoor
extends Node3D

signal door_opened()
signal door_closed()
signal door_state_changed(is_open: bool)

@export var open_duration: float = 1.8
@export var close_duration: float = 1.8
@export var slide_distance: float = 0.95  # Retraction distance for each leaf along X
@export var is_locked: bool = true

@onready var leaf_west: AnimatableBody3D = get_node_or_null("DoorLeaf_West") as AnimatableBody3D
@onready var leaf_east: AnimatableBody3D = get_node_or_null("DoorLeaf_East") as AnimatableBody3D
@onready var doorway_sensor: Area3D = get_node_or_null("DoorwaySensor") as Area3D
@onready var interactable: Interactable = get_node_or_null("Interactable") as Interactable

var is_open: bool = false
var is_animating: bool = false

var _west_closed_x: float = -0.45
var _east_closed_x: float = 0.45
var _tween: Tween = null


func _ready() -> void:
	if leaf_west:
		leaf_west.sync_to_physics = false
		_west_closed_x = leaf_west.position.x
	if leaf_east:
		leaf_east.sync_to_physics = false
		_east_closed_x = leaf_east.position.x

	if interactable:
		_update_interactable_prompt()
		if not interactable.interacted.is_connected(_on_interacted):
			interactable.interacted.connect(_on_interacted)

	_update_collision(true)


func _update_interactable_prompt() -> void:
	if interactable == null:
		return
	if is_open:
		interactable.prompt_text = "Close Security Door"
	elif is_locked:
		interactable.prompt_text = "Door Locked — Biometric Scan Required"
	else:
		interactable.prompt_text = "Open Security Door"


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
	if leaf_west:
		var col_w := leaf_west.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col_w:
			col_w.disabled = not solid
	if leaf_east:
		var col_e := leaf_east.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col_e:
			col_e.disabled = not solid


func _is_player_in_doorway() -> bool:
	if doorway_sensor == null:
		return false
	var bodies := doorway_sensor.get_overlapping_bodies()
	for b in bodies:
		if b is CharacterBody3D and (b.is_in_group("player") or b.name == "Player"):
			return true
	for child in doorway_sensor.get_children():
		if child is CharacterBody3D and (child.is_in_group("player") or child.name == "Player"):
			return true
	return false


func _show_blocked_feedback() -> void:
	if interactable:
		var prev := interactable.prompt_text
		interactable.prompt_text = "Doorway Blocked — Clear Passage"
		if is_inside_tree():
			var t := get_tree().create_timer(1.6)
			t.timeout.connect(func():
				if interactable and not is_animating:
					interactable.prompt_text = prev
			)
	if is_inside_tree() and get_tree().root:
		var dbox = get_tree().root.find_child("DialogueBox", true, false)
		if dbox and dbox.has_method("show_transient_line"):
			dbox.show_transient_line("SAFETY SENSOR", "Doorway blocked. Clear threshold to close.", Color(0.95, 0.4, 0.2), 2.5)


func _show_locked_feedback() -> void:
	if interactable:
		interactable.prompt_text = "Access Restricted — Biometric Terminal Required"
		if is_inside_tree():
			var t := get_tree().create_timer(2.0)
			t.timeout.connect(func():
				if interactable and not is_open and is_locked:
					_update_interactable_prompt()
			)
	if is_inside_tree() and get_tree().root:
		var dbox = get_tree().root.find_child("DialogueBox", true, false)
		if dbox and dbox.has_method("show_transient_line"):
			dbox.show_transient_line("SECURITY INTERLOCK", "High Security door is locked. Scan biometric clearance at the wall reader.", Color(0.95, 0.4, 0.2), 3.0)
