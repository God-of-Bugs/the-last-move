extends CanvasLayer

@onready var container: PanelContainer = $Container
@onready var speaker_label: Label = $Container/MarginContainer/VBoxContainer/SpeakerLabel
@onready var line_label: Label = $Container/MarginContainer/VBoxContainer/LineLabel
@onready var continue_prompt: Label = $Container/MarginContainer/VBoxContainer/ContinuePrompt

var fade_tween: Tween = null
var prompt_tween: Tween = null


func _ready() -> void:
	add_to_group("dialogue_box")
	container.visible = false
	container.modulate.a = 0.0
	if continue_prompt:
		continue_prompt.visible = false
		continue_prompt.modulate.a = 0.0

	var dm = preload("res://scripts/narrative/dialogue_manager.gd").instance
	if dm:
		dm.line_changed.connect(_on_line_changed)
		dm.advance_available.connect(_on_advance_available)
		dm.dialogue_finished.connect(_on_dialogue_finished)


## Displays a non-modal dialogue line that automatically fades out after duration.
## Does not freeze player controls or require interact keypress.
func show_transient_line(speaker: String, text: String, color: Color = Color(0.35, 0.75, 0.95, 1.0), duration: float = 3.5) -> void:
	if speaker_label:
		speaker_label.text = speaker
		speaker_label.modulate = color
	if line_label:
		line_label.text = text

	if continue_prompt:
		continue_prompt.visible = false
		continue_prompt.modulate.a = 0.0

	container.visible = true

	if fade_tween and fade_tween.is_valid():
		fade_tween.kill()

	fade_tween = create_tween()
	fade_tween.tween_property(container, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fade_tween.tween_interval(duration)
	fade_tween.tween_property(container, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade_tween.tween_callback(func():
		container.visible = false
		if continue_prompt:
			continue_prompt.visible = false
	)


func _on_line_changed(speaker: String, text: String, color: Color) -> void:
	speaker_label.text = speaker
	speaker_label.modulate = color
	line_label.text = text

	if continue_prompt:
		continue_prompt.visible = false
		continue_prompt.modulate.a = 0.0

	container.visible = true

	if fade_tween and fade_tween.is_valid():
		fade_tween.kill()

	fade_tween = create_tween()
	fade_tween.tween_property(container, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_advance_available(is_available: bool) -> void:
	if not continue_prompt:
		return

	if prompt_tween and prompt_tween.is_valid():
		prompt_tween.kill()

	if is_available:
		continue_prompt.visible = true
		prompt_tween = create_tween()
		prompt_tween.tween_property(continue_prompt, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		continue_prompt.visible = false
		continue_prompt.modulate.a = 0.0


func _on_dialogue_finished(_dialogue_id: String) -> void:
	if fade_tween and fade_tween.is_valid():
		fade_tween.kill()

	if prompt_tween and prompt_tween.is_valid():
		prompt_tween.kill()

	fade_tween = create_tween()
	fade_tween.tween_property(container, "modulate:a", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fade_tween.tween_callback(func():
		container.visible = false
		if continue_prompt:
			continue_prompt.visible = false
	)
