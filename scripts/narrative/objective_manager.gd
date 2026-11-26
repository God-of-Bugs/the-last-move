extends Node

signal objective_updated(new_objective: String)
signal waypoint_updated(active: bool, world_pos: Vector3, label: String)

static var instance = null

var current_objective: String = ""
var active_waypoint_active: bool = false
var active_waypoint_pos: Vector3 = Vector3.ZERO
var active_waypoint_label: String = ""


func _init() -> void:
	instance = self


func _ready() -> void:
	instance = self


func set_objective(new_obj: String) -> void:
	current_objective = new_obj
	objective_updated.emit(current_objective)


func get_current_objective() -> String:
	return current_objective


func set_waypoint(world_pos: Vector3, label: String = "") -> void:
	active_waypoint_active = true
	active_waypoint_pos = world_pos
	active_waypoint_label = label
	waypoint_updated.emit(true, active_waypoint_pos, active_waypoint_label)


func clear_waypoint() -> void:
	active_waypoint_active = false
	active_waypoint_pos = Vector3.ZERO
	active_waypoint_label = ""
	waypoint_updated.emit(false, active_waypoint_pos, active_waypoint_label)


func get_waypoint() -> Dictionary:
	return {
		"active": active_waypoint_active,
		"world_pos": active_waypoint_pos,
		"label": active_waypoint_label,
	}


func reset_state() -> void:
	current_objective = ""
	objective_updated.emit("")
	clear_waypoint()
