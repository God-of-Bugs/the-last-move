extends CanvasLayer

signal message_sequence_finished()

@onready var backdrop: ColorRect = $Backdrop
@onready var zero_glyph: Label = $Backdrop/CenterContainer/VBoxContainer/ZeroGlyph
@onready var message_label: Label = $Backdrop/CenterContainer/VBoxContainer/MessageLabel

var current_tween: Tween = null


func _ready() -> void:
	visible = false
	backdrop.modulate.a = 0.0
	zero_glyph.modulate.a = 0.0
	message_label.modulate.a = 0.0


func display_zero_sequence(completion_callback: Callable = Callable()) -> void:
	visible = true
	backdrop.modulate.a = 0.0
	zero_glyph.modulate.a = 0.0
	message_label.modulate.a = 0.0
	zero_glyph.text = "0"
	message_label.text = "WELCOME, AARAV."

	if current_tween and current_tween.is_valid():
		current_tween.kill()

	current_tween = create_tween()
	
	# 1. Fade in backdrop & large '0' (0.6s)
	current_tween.parallel().tween_property(backdrop, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	current_tween.parallel().tween_property(zero_glyph, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 2. Tension hold on '0' (1.4s)
	current_tween.tween_interval(1.4)

	# 3. Fade in "WELCOME, AARAV." (0.5s)
	current_tween.tween_property(message_label, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# 4. Silence hold on complete message (2.0s)
	current_tween.tween_interval(2.0)

	# 5. Fade out entire overlay (0.7s)
	current_tween.tween_property(backdrop, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# 6. Complete
	current_tween.tween_callback(func():
		visible = false
		message_sequence_finished.emit()
		if completion_callback.is_valid():
			completion_callback.call()
	)
