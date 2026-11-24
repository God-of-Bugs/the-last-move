@tool
extends EditorPlugin

func _enter_tree() -> void:
	print("[NexusCity] Plugin initialized successfully.")

func _exit_tree() -> void:
	print("[NexusCity] Plugin disabled.")
