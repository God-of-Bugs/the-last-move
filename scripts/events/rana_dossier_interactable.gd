extends Interactable

const MissionFlowScript := preload("res://scripts/narrative/mission_flow.gd")
const DialogueManagerScript := preload("res://scripts/narrative/dialogue_manager.gd")

var is_collected: bool = false


func _ready() -> void:
	super._ready()
	prompt_text = "Inspect Sealed Archive [#0714-R]"


func interact(by: Node) -> void:
	if is_collected:
		_show_brief_note()
		return
	if by is Node3D and (by as Node3D).global_position.distance_to(global_position) > 3.2:
		return

	is_collected = true
	prompt_text = "Sealed Archive [#0714-R] (Logged)"
	interacted.emit(by)

	var mf = MissionFlowScript.instance
	if mf:
		mf.rana_dossier_discovered = true

	var mesh := get_parent().get_node_or_null("GlowLight") as Light3D if get_parent() else null
	if mesh:
		mesh.light_energy = 0.2

	var dm = DialogueManagerScript.instance
	if dm and dm.has_method("play_dialogue_sequence"):
		var lines := [
			{
				"speaker": "SEALED ARCHIVE #0714-R",
				"text": "Internal Affairs suppression order dated 15 years ago: 'Reserve Ledger corruption inquiry suspended by order of Commissioner Rana.' Investigating Officer: Aarav's father.",
				"color": Color(0.95, 0.72, 0.25),
				"voice_stream": null
			},
			{
				"speaker": "AARAV",
				"text": "My father didn't walk away fifteen years ago... Rana buried his file. And one sealed juvenile alias links straight to Rana's own son.",
				"color": Color(0.35, 0.78, 0.95),
				"voice_stream": null
			}
		]
		var player_node := by
		if player_node and player_node.has_method("set_player_control_enabled"):
			player_node.set_player_control_enabled(false)
		dm.play_dialogue_sequence("rana_buried_dossier", lines, func():
			if player_node and is_instance_valid(player_node) and player_node.has_method("set_player_control_enabled"):
				player_node.set_player_control_enabled(true)
			if DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			_show_brief_note()
		)
	else:
		_show_brief_note()


func _show_brief_note() -> void:
	var dbox = get_tree().root.find_child("DialogueBox", true, false) if is_inside_tree() and get_tree().root else null
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(
			"ARCHIVE LOGGED",
			"Rana's 15-year-old suppression order recorded. This changes the endgame around Black Ledger.",
			Color(0.95, 0.75, 0.28),
			4.5
		)
