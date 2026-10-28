extends Node

signal objective_updated(new_objective: String)

static var instance = null

var current_objective: String = ""


func _init() -> void:
	instance = self


func _ready() -> void:
	instance = self


func set_objective(new_obj: String) -> void:
	current_objective = new_obj
	objective_updated.emit(current_objective)


func get_current_objective() -> String:
	return current_objective


func reset_state() -> void:
	current_objective = ""
