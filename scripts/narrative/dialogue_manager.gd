extends Node

signal dialogue_started(dialogue_id: String)
signal line_changed(speaker: String, text: String, color: Color)
signal advance_available(is_available: bool)
signal dialogue_finished(dialogue_id: String)

static var instance: Node = null

var is_active: bool = false
var current_dialogue_id: String = ""
var current_lines: Array = []
var current_line_index: int = -1
var can_advance: bool = false
var input_guard_active: bool = false
var advance_tween: Tween = null
var current_completion_callback: Callable = Callable()

var voice_player: AudioStreamPlayer = null


func _init() -> void:
	instance = self


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	voice_player = AudioStreamPlayer.new()
	voice_player.name = "DialogueVoicePlayer"
	voice_player.bus = "Master"
	add_child(voice_player)


func play_dialogue_sequence(dialogue_id: String, lines: Array, on_complete: Callable = Callable()) -> void:
	if is_active:
		_end_dialogue()

	is_active = true
	can_advance = false
	input_guard_active = true
	current_dialogue_id = dialogue_id
	current_lines = lines
	current_line_index = -1
	current_completion_callback = on_complete

	dialogue_started.emit(current_dialogue_id)
	_advance_line()


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return

	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)):
		if can_advance and not input_guard_active:
			can_advance = false
			input_guard_active = true
			advance_available.emit(false)
			get_viewport().set_input_as_handled()
			_advance_line()


func _advance_line() -> void:
	current_line_index += 1
	if current_line_index >= current_lines.size():
		_end_dialogue()
		return

	can_advance = false
	input_guard_active = true
	advance_available.emit(false)

	var line_data: Dictionary = current_lines[current_line_index]
	var speaker: String = line_data.get("speaker", "")
	var text: String = line_data.get("text", "")
	var color: Color = line_data.get("color", _get_default_color_for_speaker(speaker))
	var voice_stream: AudioStream = line_data.get("voice_stream", null)

	line_changed.emit(speaker, text, color)

	var guard_time: float = 0.45 # minimum readability guard
	if voice_stream and voice_player:
		voice_player.stop()
		voice_player.stream = voice_stream
		voice_player.play()
		var stream_len: float = voice_stream.get_length()
		if stream_len > 0:
			guard_time = max(stream_len + 0.2, 0.45)

	if advance_tween and advance_tween.is_valid():
		advance_tween.kill()

	advance_tween = create_tween()
	advance_tween.tween_interval(guard_time)
	advance_tween.tween_callback(self._on_guard_time_expired)


func _on_guard_time_expired() -> void:
	if not is_active:
		return
	can_advance = true
	input_guard_active = false
	advance_available.emit(true)


func _end_dialogue() -> void:
	if advance_tween and advance_tween.is_valid():
		advance_tween.kill()
		advance_tween = null

	if voice_player and voice_player.playing:
		voice_player.stop()

	var finished_id := current_dialogue_id
	is_active = false
	can_advance = false
	input_guard_active = false
	current_dialogue_id = ""
	current_lines.clear()
	current_line_index = -1

	advance_available.emit(false)
	dialogue_finished.emit(finished_id)

	if current_completion_callback.is_valid():
		var cb := current_completion_callback
		current_completion_callback = Callable()
		cb.call()


func stop_dialogue() -> void:
	_end_dialogue()


func is_dialogue_active() -> bool:
	return is_active


func _get_default_color_for_speaker(speaker: String) -> Color:
	match speaker.to_upper():
		"AARAV":
			return Color(0.35, 0.75, 0.95, 1.0) # Neo-noir cool cyan
		"ZERO":
			return Color(0.30, 0.95, 0.50, 1.0) # Phosphor terminal green
		"SYSTEM", "TERMINAL", "RESERVE":
			return Color(0.95, 0.68, 0.22, 1.0) # Amber warning
		_:
			return Color(0.85, 0.88, 0.92, 1.0)
