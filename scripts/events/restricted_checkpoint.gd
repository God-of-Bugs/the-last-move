## RestrictedCheckpoint — National Reserve V2
## Architectural threshold between Corridor B and Operations Passage / Control Room.
## Initially LOCKED with a physical collision barrier.
## Once ZERO compromises the facility, the access panel sputters, turns green
## (OVERRIDE // ACCESS GRANTED), and the barrier opens / lowers collision.
extends Node3D

signal checkpoint_unlocked()

@export var is_locked: bool = true

@onready var barrier_collider: CollisionShape3D = $Barrier/CollisionShape3D
@onready var barrier_mesh: MeshInstance3D = $Barrier/MeshInstance3D
@onready var status_label: Label3D = $Console/StatusLabel
@onready var status_light: OmniLight3D = $Console/StatusLight
@onready var console_interactable: Area3D = get_node_or_null("ConsoleInteractable") as Area3D

const COLOR_LOCKED := Color(0.9, 0.15, 0.1, 1.0)
const COLOR_UNLOCKED := Color(0.2, 0.95, 0.45, 1.0)

var _tween: Tween = null


func _ready() -> void:
	_update_visual_state(false)
	if console_interactable and console_interactable.has_signal("interacted"):
		console_interactable.interacted.connect(_on_console_interacted)


func _update_visual_state(animate: bool) -> void:
	if is_locked:
		if barrier_collider:
			barrier_collider.set_deferred("disabled", false)
		if barrier_mesh:
			barrier_mesh.visible = true
		if status_label:
			status_label.text = "RESTRICTED OPERATIONS\n\n[ LEVEL 3 CLEARANCE REQUIRED ]\n[ SYSTEM LOCKED ]"
			status_label.modulate = COLOR_LOCKED
		if status_light:
			status_light.light_color = COLOR_LOCKED
			status_light.light_energy = 0.8
	else:
		if barrier_collider:
			barrier_collider.set_deferred("disabled", true)
		if status_label:
			status_label.text = "RESTRICTED OPERATIONS\n\n[ OVERRIDE DETECTED ]\n[ ACCESS GRANTED ]"
			status_label.modulate = COLOR_UNLOCKED
		if status_light:
			status_light.light_color = COLOR_UNLOCKED
			status_light.light_energy = 1.2

		if animate and barrier_mesh:
			if _tween and _tween.is_valid():
				_tween.kill()
			_tween = create_tween()
			# Barrier slides up or fades out
			_tween.tween_property(barrier_mesh, "position:y", 4.5, 0.8).set_trans(Tween.TRANS_QUAD)


func unlock_checkpoint() -> void:
	if not is_locked:
		return
	is_locked = false

	# Spark / glitch transition
	if _tween and _tween.is_valid():
		_tween.kill()

	_tween = create_tween()
	# Status flicker
	if status_light:
		_tween.tween_property(status_light, "light_energy", 0.1, 0.1)
		_tween.tween_property(status_light, "light_energy", 1.8, 0.15)
		_tween.tween_property(status_light, "light_energy", 0.3, 0.1)
		_tween.tween_property(status_light, "light_energy", 1.4, 0.15)
	_tween.tween_callback(func():
		_update_visual_state(true)
		checkpoint_unlocked.emit()
	)


func _on_console_interacted(_by: Node) -> void:
	# If player interacts while locked, shows notification via inspect text
	pass
