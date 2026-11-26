## VaultDoor — Interactive Heavy Sliding Security Door
## Controls the high-security bi-parting sliding blast door at the Vault threshold (X = -19.2).
## Reuses the existing Interactable framework and synchronizes collision with animation.
class_name VaultDoor
extends Node3D

signal door_opened()
signal door_closed()
signal door_state_changed(is_open: bool)

@export var open_duration: float = 1.8
@export var close_duration: float = 1.8
@export var slide_distance: float = 2.125  # Distance each leaf travels along Z
@export var is_locked: bool = true
@export var required_evidence_id: String = "dead_identity"

@onready var leaf_north: AnimatableBody3D = get_node_or_null("DoorLeaf_North") as AnimatableBody3D
@onready var leaf_south: AnimatableBody3D = get_node_or_null("DoorLeaf_South") as AnimatableBody3D
@onready var doorway_sensor: Area3D = get_node_or_null("DoorwaySensor") as Area3D
@onready var interactable: Interactable = get_node_or_null("Interactable") as Interactable

var is_open: bool = false
var is_animating: bool = false

var _north_closed_z: float = -1.025
var _south_closed_z: float = 1.025
var _tween: Tween = null


func _ready() -> void:
	if leaf_north:
		_north_closed_z = leaf_north.position.z
	if leaf_south:
		_south_closed_z = leaf_south.position.z

	if interactable:
		interactable.prompt_text = "Open Vault Door"
		interactable.interacted.connect(_on_interacted)

	_update_collision(true)


func _on_interacted(_by: Node) -> void:
	if is_animating:
		return

	if is_open:
		if _is_player_in_doorway():
			_show_blocked_feedback()
			return
		close_door()
	else:
		if not _has_vault_clearance():
			_show_locked_feedback()
			return
		is_locked = false
		open_door()


func _has_vault_clearance() -> bool:
	if not is_locked or required_evidence_id.is_empty():
		return true

	if is_inside_tree() and get_tree() and get_tree().root:
		var im = get_tree().root.get_node_or_null("InvestigationManager")
		if im and im.has_method("is_discovered") and im.is_discovered(required_evidence_id):
			return true

	var im_script := preload("res://scripts/investigation/investigation_manager.gd")
	if im_script and im_script.instance and im_script.instance.has_method("is_discovered"):
		if im_script.instance.is_discovered(required_evidence_id):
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
		dbox.show_transient_line(
			"VAULT SECURITY",
			"Inner Vault blast door locked. Level 4 Vault Wing credentials required.",
			Color(0.95, 0.45, 0.2),
			3.0
		)


func open_door() -> void:
	if is_open or is_animating:
		return

	is_animating = true
	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween().set_parallel(true)
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	var target_north_z := _north_closed_z - slide_distance
	var target_south_z := _south_closed_z + slide_distance

	if leaf_north:
		_tween.tween_property(leaf_north, "position:z", target_north_z, open_duration)
	if leaf_south:
		_tween.tween_property(leaf_south, "position:z", target_south_z, open_duration)

	_tween.chain().tween_callback(_on_open_finished)


func _on_open_finished() -> void:
	is_open = true
	is_animating = false
	_update_collision(false)
	if interactable:
		interactable.prompt_text = "Close Vault Door"
	door_opened.emit()
	door_state_changed.emit(true)


func close_door() -> void:
	if not is_open or is_animating:
		return

	if _is_player_in_doorway():
		_show_blocked_feedback()
		return

	is_animating = true
	_update_collision(true)  # Re-enable collision during closing

	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween().set_parallel(true)
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

	if leaf_north:
		_tween.tween_property(leaf_north, "position:z", _north_closed_z, close_duration)
	if leaf_south:
		_tween.tween_property(leaf_south, "position:z", _south_closed_z, close_duration)

	_tween.chain().tween_callback(_on_close_finished)


func _on_close_finished() -> void:
	is_open = false
	is_animating = false
	if interactable:
		interactable.prompt_text = "Open Vault Door"
	door_closed.emit()
	door_state_changed.emit(false)


func _update_collision(solid: bool) -> void:
	# Keep colliders solid when closed; when fully open, disable to ensure zero snagging
	if leaf_north:
		var col_n := leaf_north.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col_n:
			col_n.disabled = not solid
	if leaf_south:
		var col_s := leaf_south.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col_s:
			col_s.disabled = not solid


func _is_player_in_doorway() -> bool:
	if doorway_sensor == null:
		return false
	var bodies := doorway_sensor.get_overlapping_bodies()
	for b in bodies:
		if b is CharacterBody3D and (b.is_in_group("player") or b.name == "Player"):
			return true
	return false


func _show_blocked_feedback() -> void:
	if interactable:
		var prev := interactable.prompt_text
		interactable.prompt_text = "Doorway Blocked — Clear Passage"
		var t := get_tree().create_timer(1.6)
		t.timeout.connect(func():
			if interactable and not is_animating:
				interactable.prompt_text = prev
		)
