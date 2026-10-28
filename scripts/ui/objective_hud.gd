extends CanvasLayer

const ObjectiveManagerScript = preload("res://scripts/narrative/objective_manager.gd")

@onready var container: PanelContainer = $Container
@onready var tag_label: Label = $Container/MarginContainer/VBoxContainer/TagLabel
@onready var objective_label: Label = $Container/MarginContainer/VBoxContainer/ObjectiveLabel

var current_tween: Tween = null


func _ready() -> void:
	container.visible = false
	var om = ObjectiveManagerScript.instance
	if om:
		om.objective_updated.connect(_on_objective_updated)
		if not om.get_current_objective().is_empty():
			_on_objective_updated(om.get_current_objective())


func _on_objective_updated(new_obj: String) -> void:
	if new_obj.is_empty():
		container.visible = false
		return

	objective_label.text = new_obj
	container.visible = true
	container.modulate.a = 0.0

	if current_tween and current_tween.is_valid():
		current_tween.kill()

	current_tween = create_tween()
	current_tween.tween_property(container, "modulate:a", 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
