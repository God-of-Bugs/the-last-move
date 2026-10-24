class_name Interactable
extends Area3D

signal interacted(by: Node)

@export var prompt_text := "Inspect"
@export_multiline var inspect_text := "Kuch khaas nahi mila."


func _ready() -> void:
	collision_layer = 2   # interactables layer 2 pe
	collision_mask = 0


func interact(by: Node) -> void:
	print(inspect_text)
	interacted.emit(by)
