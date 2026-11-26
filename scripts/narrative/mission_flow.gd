## MissionFlow — Seamless world-to-mission transition and session continuity
## Connects Nexus City free exploration to the National Reserve investigation mission
## without duplicating players or bypassing existing mission setup.
extends Node

const SCENE_NEXUS_CITY := "res://scene/levels/nexus_city.tscn"
const SCENE_NATIONAL_RESERVE := "res://scene/levels/blackout_playable.tscn"

static var instance = null

var entered_from_city: bool = false
var city_onboarding_shown: bool = false
var _is_transitioning: bool = false

var _overlay_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _title_box: CenterContainer = null
var _title_label: Label = null
var _subtitle_label: Label = null


func _init() -> void:
	instance = self


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_transition_overlay()


func _build_transition_overlay() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "MissionTransitionOverlay"
	_overlay_layer.layer = 100
	add_child(_overlay_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.02, 0.03, 0.05, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_fade_rect)

	_title_box = CenterContainer.new()
	_title_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_box.modulate.a = 0.0
	_overlay_layer.add_child(_title_box)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	_title_box.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "NATIONAL RESERVE"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 38)
	_title_label.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98, 1.0))
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.text = "SOUTH PERIMETER CHECKPOINT // 02:17 AM"
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 15)
	_subtitle_label.add_theme_color_override("font_color", Color(0.45, 0.82, 0.96, 0.92))
	vbox.add_child(_subtitle_label)

	_overlay_layer.visible = false


func is_transitioning() -> bool:
	return _is_transitioning


func enter_national_reserve(player: Node = null) -> void:
	if _is_transitioning or not is_inside_tree():
		return
	_is_transitioning = true
	entered_from_city = true

	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(false)

	var dm_script := preload("res://scripts/narrative/dialogue_manager.gd")
	if dm_script and dm_script.instance and dm_script.instance.has_method("stop_dialogue"):
		dm_script.instance.stop_dialogue()

	if _overlay_layer:
		_overlay_layer.visible = true
		_fade_rect.color.a = 0.0
		_title_box.modulate.a = 0.0
		_title_label.text = "NATIONAL RESERVE"
		_subtitle_label.text = "SOUTH PERIMETER CHECKPOINT // 02:17 AM"

		var tw_out := create_tween()
		tw_out.tween_property(_fade_rect, "color:a", 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		tw_out.parallel().tween_property(_title_box, "modulate:a", 1.0, 0.45).set_delay(0.15)
		await tw_out.finished

	_reset_mission_managers_for_reserve()

	var err := get_tree().change_scene_to_file(SCENE_NATIONAL_RESERVE)
	if err != OK:
		push_error("[MissionFlow] Failed to load National Reserve scene: %s (err=%d)" % [SCENE_NATIONAL_RESERVE, err])
		if _overlay_layer:
			_overlay_layer.visible = false
		if player and is_instance_valid(player) and player.has_method("set_player_control_enabled"):
			player.set_player_control_enabled(true)
		_is_transitioning = false
		return

	await get_tree().process_frame
	await get_tree().process_frame

	if _overlay_layer:
		var tw_in := create_tween()
		tw_in.tween_interval(0.55)
		tw_in.tween_property(_title_box, "modulate:a", 0.0, 0.35)
		tw_in.parallel().tween_property(_fade_rect, "color:a", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await tw_in.finished
		_overlay_layer.visible = false

	_is_transitioning = false


func _reset_mission_managers_for_reserve() -> void:
	var im_script := preload("res://scripts/investigation/investigation_manager.gd")
	if im_script and im_script.instance and im_script.instance.has_method("reset_state"):
		im_script.instance.reset_state()

	var dd_script := preload("res://scripts/investigation/deduction_manager.gd")
	if dd_script and dd_script.instance and dd_script.instance.has_method("reset_state"):
		dd_script.instance.reset_state()

	var om_script := preload("res://scripts/narrative/objective_manager.gd")
	if om_script and om_script.instance and om_script.instance.has_method("reset_state"):
		om_script.instance.reset_state()
