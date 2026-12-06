## InspectionModal — Phase 7/V2 Investigation Presentation
## Displays raw source data first, short detective interpretation second,
## then awards the evidence item. Completely avoids giveaway prompts.
extends CanvasLayer

signal inspection_closed(evidence_id: String)

@onready var panel: Panel = $Panel
@onready var source_title_label: Label = $Panel/VBox/SourceTitleLabel
@onready var raw_data_label: Label = $Panel/VBox/RawDataContainer/RawDataLabel
@onready var interpretation_label: Label = $Panel/VBox/InterpretationLabel
@onready var acquired_banner: Panel = $Panel/VBox/AcquiredBanner
@onready var acquired_label: Label = $Panel/VBox/AcquiredBanner/AcquiredLabel
@onready var continue_prompt: Label = $Panel/ContinuePrompt

var is_open: bool = false
var current_evidence_id: String = ""
var can_close: bool = false
var close_tween: Tween = null
var player_ref: CharacterBody3D = null
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func open_inspection(
	source_title: String,
	raw_lines: Array[String],
	interpretation: String,
	evidence_id: String,
	display_name: String,
	player: CharacterBody3D = null
) -> void:
	is_open = true
	can_close = false
	current_evidence_id = evidence_id
	player_ref = player
	_prev_mouse_mode = Input.mouse_mode

	if player_ref and player_ref.has_method("set_player_control_enabled"):
		player_ref.set_player_control_enabled(false)

	visible = true
	panel.modulate.a = 0.0

	source_title_label.text = source_title.to_upper()
	raw_data_label.text = "\n".join(raw_lines)
	interpretation_label.text = "\"" + interpretation + "\""
	acquired_label.text = "EVIDENCE RECORDED // " + display_name.to_upper()

	# Start transition
	if close_tween and close_tween.is_valid():
		close_tween.kill()

	close_tween = create_tween()
	close_tween.tween_property(panel, "modulate:a", 1.0, 0.15).set_trans(Tween.TRANS_QUAD)
	# Brief debounce (0.15s) so the opening keypress doesn't accidentally dismiss immediately
	close_tween.tween_interval(0.15)
	close_tween.tween_callback(func():
		can_close = true
		continue_prompt.visible = true
	)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or not can_close:
		return

	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and (event.keycode == KEY_E or event.keycode == KEY_ESCAPE or event.keycode == KEY_SPACE)):
		get_viewport().set_input_as_handled()
		close_inspection()


func close_inspection() -> void:
	if not is_open:
		return
	is_open = false
	can_close = false

	# Register evidence with InvestigationManager
	var im = preload("res://scripts/investigation/investigation_manager.gd").instance
	if im and not current_evidence_id.is_empty():
		im.discover_evidence(current_evidence_id)

	# Restore player control safely after input event processing
	if player_ref:
		if "_last_interact_time" in player_ref:
			player_ref._last_interact_time = Time.get_ticks_msec() / 1000.0
		if player_ref.has_method("set_player_control_enabled"):
			player_ref.call_deferred("set_player_control_enabled", true)
	Input.mouse_mode = _prev_mouse_mode

	visible = false
	continue_prompt.visible = false
	inspection_closed.emit(current_evidence_id)
