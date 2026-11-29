extends CanvasLayer

signal message_sequence_finished()

const AUDIO_ZERO_WELCOME := "res://assets/audio/prototype_voice/zero_welcome_aarav_TEMP.wav"

@onready var backdrop: ColorRect = $Backdrop
@onready var header_label: Label = $Backdrop/HeaderLabel
@onready var zero_glyph: Label = $Backdrop/CenterContainer/VBoxContainer/ZeroGlyph
@onready var message_label: Label = $Backdrop/CenterContainer/VBoxContainer/MessageLabel
@onready var scanline_bar: ColorRect = $Backdrop/ScanlineBar

var current_tween: Tween = null
var voice_player: AudioStreamPlayer = null
var _end_options_visible: bool = false


func _ready() -> void:
	visible = false
	backdrop.modulate.a = 0.0
	header_label.modulate.a = 0.0
	zero_glyph.modulate.a = 0.0
	message_label.modulate.a = 0.0
	scanline_bar.modulate.a = 0.0

	voice_player = AudioStreamPlayer.new()
	voice_player.name = "ZeroWelcomeVoicePlayer"
	voice_player.bus = "Master"
	add_child(voice_player)


func display_zero_sequence(completion_callback: Callable = Callable()) -> void:
	visible = true
	backdrop.modulate.a = 0.0
	header_label.modulate.a = 0.0
	zero_glyph.modulate.a = 0.0
	message_label.modulate.a = 0.0
	scanline_bar.modulate.a = 0.0
	scanline_bar.position.y = -10.0

	zero_glyph.text = "0"
	message_label.text = "WELCOME, AARAV."

	if current_tween and current_tween.is_valid():
		current_tween.kill()

	current_tween = create_tween()

	# 1. Subtle signal acquisition: backdrop fades in dimly (0.5s)
	current_tween.parallel().tween_property(backdrop, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	current_tween.parallel().tween_property(header_label, "modulate:a", 0.7, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 2. First scanline interference pass across screen (0.4s)
	current_tween.parallel().tween_property(scanline_bar, "modulate:a", 0.6, 0.1)
	current_tween.parallel().tween_property(scanline_bar, "position:y", 650.0, 0.4).set_trans(Tween.TRANS_LINEAR)

	# 3. Isolated '0' emerges with subtle signal jitter (0.3s)
	current_tween.tween_property(scanline_bar, "modulate:a", 0.0, 0.1)
	current_tween.parallel().tween_property(zero_glyph, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 4. Tension hold on '0' (1.4s)
	current_tween.tween_interval(1.4)

	# 5. Second subtle scanline pass as "WELCOME, AARAV." locks on (0.35s)
	current_tween.tween_callback(func():
		scanline_bar.position.y = 0.0
	)
	current_tween.parallel().tween_property(scanline_bar, "modulate:a", 0.4, 0.1)
	current_tween.parallel().tween_property(scanline_bar, "position:y", 650.0, 0.35).set_trans(Tween.TRANS_LINEAR)
	current_tween.parallel().tween_property(message_label, "modulate:a", 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 6. Trigger ZERO voice precisely as text settles
	current_tween.tween_callback(func():
		scanline_bar.modulate.a = 0.0
		if voice_player and ResourceLoader.exists(AUDIO_ZERO_WELCOME):
			voice_player.stream = load(AUDIO_ZERO_WELCOME)
			voice_player.play()
	)

	# 7. Post-voice tension hold in silence (2.8s voice + 0.8s silence = 3.6s)
	current_tween.tween_interval(3.6)

	# 8. Controlled fade out as signal clears (0.6s)
	current_tween.parallel().tween_property(backdrop, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	current_tween.parallel().tween_property(header_label, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# 9. Complete
	current_tween.tween_callback(func():
		visible = false
		message_sequence_finished.emit()
		if completion_callback.is_valid():
			completion_callback.call()
	)


func display_prototype_complete(completion_callback: Callable = Callable()) -> void:
	# END OF PROTOTYPE title card (audit §8.5). Fires once, from
	# BlackLedgerTerminal after the Black Ledger anchor is inspected.
	# Same '0' staging as display_zero_cliffhanger — no new scene, no
	# new nodes, no voice file — so the MVP finally ends instead of
	# stopping on the "PHASE 2" transient line. The second line names
	# the chapter that just ended; if it clips in Godot, trim the
	# message to the first line only and keep everything else as-is.
	visible = true
	backdrop.modulate.a = 0.0
	header_label.modulate.a = 0.0
	zero_glyph.modulate.a = 0.0
	message_label.modulate.a = 0.0
	scanline_bar.modulate.a = 0.0
	scanline_bar.position.y = -10.0

	zero_glyph.text = "0"
	message_label.text = "END OF PROTOTYPE\nTHE BLACKOUT — CHAPTER 1 COMPLETE"

	if current_tween and current_tween.is_valid():
		current_tween.kill()

	current_tween = create_tween()

	# Signal acquisition + scanline pass (mirrors display_zero_sequence).
	current_tween.parallel().tween_property(backdrop, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	current_tween.parallel().tween_property(header_label, "modulate:a", 0.7, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	current_tween.parallel().tween_property(scanline_bar, "modulate:a", 0.6, 0.1)
	current_tween.parallel().tween_property(scanline_bar, "position:y", 650.0, 0.4).set_trans(Tween.TRANS_LINEAR)
	current_tween.tween_property(scanline_bar, "modulate:a", 0.0, 0.1)
	current_tween.parallel().tween_property(zero_glyph, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	current_tween.tween_interval(1.4)
	current_tween.tween_callback(func():
		scanline_bar.position.y = 0.0
	)
	current_tween.parallel().tween_property(scanline_bar, "modulate:a", 0.4, 0.1)
	current_tween.parallel().tween_property(scanline_bar, "position:y", 650.0, 0.35).set_trans(Tween.TRANS_LINEAR)
	current_tween.parallel().tween_property(message_label, "modulate:a", 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Hold both lines on screen long enough to read (no voice to time against).
	current_tween.tween_interval(4.0)
	current_tween.parallel().tween_property(backdrop, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	current_tween.parallel().tween_property(header_label, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	current_tween.tween_callback(func():
		visible = false
		message_sequence_finished.emit()
		if completion_callback.is_valid():
			completion_callback.call()
	)


func display_zero_cliffhanger(completion_callback: Callable = Callable()) -> void:
	# Control-room finale (GDD v0.2 §6, LOCKED line). Same '0' staging as
	# display_zero_sequence, but a different message and no voice yet:
	# no TEMP voice file exists for this line. When one is recorded as
	# res://assets/audio/prototype_voice/zero_good_detective_TEMP.wav,
	# play it here the same way display_zero_sequence plays its voice.
	visible = true
	backdrop.modulate.a = 0.0
	header_label.modulate.a = 0.0
	zero_glyph.modulate.a = 0.0
	message_label.modulate.a = 0.0
	scanline_bar.modulate.a = 0.0
	scanline_bar.position.y = -10.0

	zero_glyph.text = "0"
	message_label.text = "Good detective. Now find out why nothing was stolen."

	if current_tween and current_tween.is_valid():
		current_tween.kill()

	current_tween = create_tween()

	# Signal acquisition + scanline pass (mirrors display_zero_sequence).
	current_tween.parallel().tween_property(backdrop, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	current_tween.parallel().tween_property(header_label, "modulate:a", 0.7, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	current_tween.parallel().tween_property(scanline_bar, "modulate:a", 0.6, 0.1)
	current_tween.parallel().tween_property(scanline_bar, "position:y", 650.0, 0.4).set_trans(Tween.TRANS_LINEAR)
	current_tween.tween_property(scanline_bar, "modulate:a", 0.0, 0.1)
	current_tween.parallel().tween_property(zero_glyph, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	current_tween.tween_interval(1.4)
	current_tween.tween_callback(func():
		scanline_bar.position.y = 0.0
	)
	current_tween.parallel().tween_property(scanline_bar, "modulate:a", 0.4, 0.1)
	current_tween.parallel().tween_property(scanline_bar, "position:y", 650.0, 0.35).set_trans(Tween.TRANS_LINEAR)
	current_tween.parallel().tween_property(message_label, "modulate:a", 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Hold the line on screen long enough to read (no voice to time against).
	current_tween.tween_interval(3.2)
	current_tween.parallel().tween_property(backdrop, "modulate:a", 0.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	current_tween.parallel().tween_property(header_label, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	current_tween.tween_callback(func():
		visible = false
		message_sequence_finished.emit()
		if completion_callback.is_valid():
			completion_callback.call()
	)


## END OF PROTOTYPE — end screen (Patch 5). Called by
## BlackLedgerTerminal after display_prototype_complete fades.
## Same nodes, no new scene, no buttons: the player answers with keys.
##   [R] Restart Chapter 1 — reloads the current scene.
##   [Q] Quit to Menu — returns to the project's main scene
##       (nexus_city.tscn, the hub). No real main-menu scene exists
##       in the repo yet; when one is built, swap QUIT_TO_MENU_SCENE
##       for its path and keep everything else.
## Player control stays frozen and the mouse stays visible while this
## screen is up; the choice itself unfreezes nothing — the scene
## change does that.
const QUIT_TO_MENU_SCENE := "res://scene/levels/nexus_city.tscn"


func display_prototype_end_options() -> void:
	if current_tween and current_tween.is_valid():
		current_tween.kill()

	visible = true
	backdrop.modulate.a = 1.0
	header_label.modulate.a = 0.7
	zero_glyph.modulate.a = 1.0
	message_label.modulate.a = 1.0
	scanline_bar.modulate.a = 0.0

	zero_glyph.text = "0"
	message_label.text = "END OF PROTOTYPE\nTHE BLACKOUT — CHAPTER 1 COMPLETE\n\n[R]  RESTART CHAPTER 1\n[Q]  QUIT TO MENU"
	_end_options_visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not _end_options_visible:
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	match key_event.keycode:
		KEY_R:
			_end_options_visible = false
			visible = false
			get_tree().reload_current_scene()
		KEY_Q:
			_end_options_visible = false
			visible = false
			if ResourceLoader.exists(QUIT_TO_MENU_SCENE):
				get_tree().change_scene_to_file(QUIT_TO_MENU_SCENE)
			else:
				# No hub scene to return to: quit the game instead of
				# leaving the player stuck on a dead end screen.
				get_tree().quit()
