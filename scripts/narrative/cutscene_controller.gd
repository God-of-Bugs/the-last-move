extends CanvasLayer

signal cutscene_started(cutscene_id: String)
signal cutscene_finished(cutscene_id: String)

var is_active: bool = false
var current_id: String = ""
var allow_cutscenes_in_tests: bool = false

var _skippable: bool = true
var _restore_control_on_end: bool = true
var _is_dialogue_hold: bool = false
var _cam: Camera3D = null
var _prev_cam: Camera3D = null
var _prev_fov: float = 70.0
var _player_ref: Node = null
var _tween: Tween = null
var _on_complete: Callable = Callable()

var _top_bar: ColorRect = null
var _bot_bar: ColorRect = null
var _skip_btn: Button = null
var _caption_lbl: Label = null


func _ready() -> void:
	layer = 36
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if _skippable and (event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE)):
		skip_current_cutscene()
		get_viewport().set_input_as_handled()


func is_playing() -> bool:
	return is_active


func is_blocking_gameplay() -> bool:
	return is_active


func should_auto_bypass() -> bool:
	if allow_cutscenes_in_tests:
		return false
	if DisplayServer.get_name() == "headless":
		return true
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	return ("--smoke-test" in args) or ("--perf-check" in args) or ("--script" in args)


func play_shot(
	cutscene_id: String,
	start_transform: Transform3D,
	end_transform: Transform3D,
	duration: float,
	skippable: bool = true,
	on_complete: Callable = Callable(),
	caption_text: String = "",
	restore_control_on_end: bool = true
) -> void:
	if not is_inside_tree():
		if on_complete.is_valid():
			on_complete.call()
		return

	if should_auto_bypass():
		cutscene_started.emit(cutscene_id)
		cutscene_finished.emit(cutscene_id)
		if on_complete.is_valid():
			on_complete.call()
		return

	_cleanup_active_without_callback()

	is_active = true
	current_id = cutscene_id
	_skippable = skippable
	_restore_control_on_end = restore_control_on_end
	_on_complete = on_complete
	visible = true

	_player_ref = get_tree().get_first_node_in_group("player")
	if _player_ref and _player_ref.has_method("set_player_control_enabled"):
		_player_ref.set_player_control_enabled(false)

	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.name = "CutsceneCamera3D"
	_cam.fov = 56.0
	get_tree().current_scene.add_child(_cam)
	_cam.global_transform = start_transform
	_cam.current = true

	if _skip_btn:
		_skip_btn.visible = skippable
	if _caption_lbl:
		_caption_lbl.text = caption_text
		_caption_lbl.visible = not caption_text.is_empty()

	_top_bar.offset_bottom = 0.0
	_bot_bar.offset_top = 0.0

	cutscene_started.emit(cutscene_id)

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_top_bar, "offset_bottom", 46.0, 0.35)
	_tween.tween_property(_bot_bar, "offset_top", -46.0, 0.35)
	_tween.tween_property(_cam, "global_transform", end_transform, maxf(duration, 0.2)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.chain().tween_callback(_finish_cutscene)


func play_look_shot(
	cutscene_id: String,
	start_pos: Vector3,
	end_pos: Vector3,
	look_target: Vector3,
	duration: float,
	skippable: bool = true,
	on_complete: Callable = Callable(),
	caption_text: String = "",
	restore_control_on_end: bool = true
) -> void:
	var t_start := Transform3D(Basis.IDENTITY, start_pos).looking_at(look_target, Vector3.UP)
	var t_end := Transform3D(Basis.IDENTITY, end_pos).looking_at(look_target, Vector3.UP)
	play_shot(cutscene_id, t_start, t_end, duration, skippable, on_complete, caption_text, restore_control_on_end)


## Smoothly transitions from the live gameplay camera into a composed dialogue framing shot,
## holding cleanly during interactive dialogue until end_dialogue_framing() blends back.
func begin_dialogue_framing(
	cutscene_id: String,
	target_transform: Transform3D,
	blend_in_sec: float = 0.65,
	target_fov: float = 54.0,
	caption_text: String = ""
) -> void:
	if not is_inside_tree():
		return

	if should_auto_bypass():
		cutscene_started.emit(cutscene_id)
		return

	_cleanup_active_without_callback()

	is_active = true
	_is_dialogue_hold = true
	current_id = cutscene_id
	_skippable = false
	_restore_control_on_end = true
	visible = true

	_player_ref = get_tree().get_first_node_in_group("player")
	if _player_ref and _player_ref.has_method("set_player_control_enabled"):
		_player_ref.set_player_control_enabled(false)

	_prev_cam = get_viewport().get_camera_3d()
	_prev_fov = _prev_cam.fov if (_prev_cam and is_instance_valid(_prev_cam)) else 70.0
	var start_xform: Transform3D = _prev_cam.global_transform if (_prev_cam and is_instance_valid(_prev_cam)) else target_transform

	_cam = Camera3D.new()
	_cam.name = "CutsceneCamera3D"
	_cam.fov = _prev_fov
	get_tree().current_scene.add_child(_cam)
	_cam.global_transform = start_xform
	_cam.current = true

	if _skip_btn:
		_skip_btn.visible = false
	if _caption_lbl:
		_caption_lbl.text = caption_text
		_caption_lbl.visible = not caption_text.is_empty()

	_top_bar.offset_bottom = 0.0
	_bot_bar.offset_top = 0.0

	cutscene_started.emit(cutscene_id)

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_top_bar, "offset_bottom", 32.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_bot_bar, "offset_top", -32.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_cam, "global_transform", target_transform, maxf(blend_in_sec, 0.15)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_cam, "fov", target_fov, maxf(blend_in_sec, 0.15)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func end_dialogue_framing(blend_out_sec: float = 0.55, on_complete: Callable = Callable()) -> void:
	if not is_inside_tree():
		if on_complete.is_valid():
			on_complete.call()
		return

	if should_auto_bypass() or not is_active or not _is_dialogue_hold or not _cam or not is_instance_valid(_cam):
		var bypassed_id := current_id
		var had_active := is_active
		_is_dialogue_hold = false
		_cleanup_active_without_callback()
		if had_active:
			_restore_camera_and_player()
		cutscene_finished.emit(bypassed_id)
		if on_complete.is_valid():
			on_complete.call()
		return

	var finished_id := current_id
	_is_dialogue_hold = false
	_on_complete = on_complete

	if _tween and _tween.is_valid():
		_tween.kill()

	var return_cam: Camera3D = _prev_cam if (_prev_cam and is_instance_valid(_prev_cam)) else _find_player_camera()
	var end_xform: Transform3D = return_cam.global_transform if return_cam else _cam.global_transform

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_top_bar, "offset_bottom", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_bot_bar, "offset_top", 0.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_cam, "global_transform", end_xform, maxf(blend_out_sec, 0.15)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_cam, "fov", _prev_fov, maxf(blend_out_sec, 0.15)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.chain().tween_callback(func():
		current_id = finished_id
		_finish_cutscene()
	)


func skip_current_cutscene() -> void:
	if not is_active:
		return
	_finish_cutscene()


func _finish_cutscene() -> void:
	var finished_id := current_id
	var cb := _on_complete
	var restore_ctrl := _restore_control_on_end
	_cleanup_active_without_callback()

	if restore_ctrl:
		_restore_camera_and_player()

	cutscene_finished.emit(finished_id)
	if cb.is_valid():
		cb.call()


func restore_player_camera_and_control() -> void:
	_restore_camera_and_player()


func _cleanup_active_without_callback() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
	is_active = false
	_is_dialogue_hold = false
	current_id = ""
	visible = false
	_on_complete = Callable()


func _find_player_camera() -> Camera3D:
	var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if player:
		return player.find_child("Camera3D", true, false) as Camera3D
	return null


func _restore_camera_and_player() -> void:
	if _cam and is_instance_valid(_cam):
		_cam.current = false
		_cam.queue_free()
		_cam = null

	if _prev_cam and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	else:
		var player := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
		if player:
			var pcam := player.find_child("Camera3D", true, false) as Camera3D
			if pcam:
				pcam.current = true

	if _player_ref and is_instance_valid(_player_ref) and _player_ref.has_method("set_player_control_enabled"):
		_player_ref.set_player_control_enabled(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_top_bar = ColorRect.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 32.0
	_top_bar.color = Color(0.02, 0.02, 0.04, 0.96)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_top_bar)

	_bot_bar = ColorRect.new()
	_bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_bar.offset_top = -32.0
	_bot_bar.color = Color(0.02, 0.02, 0.04, 0.96)
	_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bot_bar)

	_caption_lbl = Label.new()
	_caption_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_caption_lbl.offset_left = 36
	_caption_lbl.offset_top = -27
	_caption_lbl.offset_right = 700
	_caption_lbl.offset_bottom = -5
	_caption_lbl.add_theme_font_size_override("font_size", 12)
	_caption_lbl.add_theme_color_override("font_color", Color(0.45, 0.85, 0.95, 0.92))
	root.add_child(_caption_lbl)

	_skip_btn = Button.new()
	_skip_btn.text = "SKIP [SPACE]"
	_skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_btn.offset_left = -168
	_skip_btn.offset_top = -29
	_skip_btn.offset_right = -24
	_skip_btn.offset_bottom = -3
	_skip_btn.pressed.connect(skip_current_cutscene)
	root.add_child(_skip_btn)
