extends Node3D

signal sequence_started()
signal blackout_triggered()
signal emergency_lighting_activated()
signal zero_message_displayed()
signal sequence_completed()
signal control_room_reached()

enum SequenceState {
	IDLE,
	ARMED_WAITING_FOR_CLOSE,
	PRE_EVENT_DELAY,
	DISTURBANCE,
	BLACKOUT,
	EMERGENCY,
	MESSAGE,
	COMPLETE
}

const AUDIO_FACILITY_PROTOCOL := "res://assets/audio/prototype_voice/facility_emergency_protocol_TEMP.wav"
const AUDIO_FACILITY_OFFLINE := "res://assets/audio/prototype_voice/facility_primary_systems_offline_TEMP.wav"

var current_state: SequenceState = SequenceState.IDLE
var has_triggered: bool = false
var control_room_logged: bool = false
var tension_beat1_logged: bool = false
var tension_beat2_logged: bool = false

var original_directional_energy: float = 1.0
var original_ambient_energy: float = 1.0

var dir_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var player: CharacterBody3D = null
var narrative_ui: CanvasLayer = null
var emergency_lights: Node3D = null
var monitor_label: Label3D = null
var control_trigger: Area3D = null
var tension_trigger1: Area3D = null
var tension_trigger2: Area3D = null
var corridor_light: OmniLight3D = null
var monitor_glow: OmniLight3D = null
var facility_voice_player: AudioStreamPlayer = null

var sequence_tween: Tween = null
var _interior_lights: Array[Dictionary] = []


func resolve_scene_references() -> void:
	_resolve_scene_nodes()
	_connect_signals()


func _ready() -> void:
	_resolve_scene_nodes()
	_connect_signals()


func _exit_tree() -> void:
	var dm = preload("res://scripts/investigation/deduction_manager.gd").instance
	if dm:
		if dm.master_deduction_completed.is_connected(_on_master_deduction_completed):
			dm.master_deduction_completed.disconnect(_on_master_deduction_completed)
		if dm.board_toggled.is_connected(_on_board_toggled):
			dm.board_toggled.disconnect(_on_board_toggled)


func _resolve_scene_nodes() -> void:
	var root_playable := get_parent()
	if not root_playable:
		return

	player = root_playable.get_node_or_null("Player") as CharacterBody3D
	if not player and is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as CharacterBody3D

	narrative_ui = root_playable.get_node_or_null("UI/NarrativeMessage") as CanvasLayer
	if not narrative_ui and is_inside_tree() and get_tree().current_scene:
		narrative_ui = get_tree().current_scene.get_node_or_null("UI/NarrativeMessage") as CanvasLayer

	emergency_lights = root_playable.get_node_or_null("EmergencyLights") as Node3D
	control_trigger = root_playable.get_node_or_null("ControlRoomTrigger") as Area3D
	monitor_label = root_playable.get_node_or_null("ZeroMonitor/Label3D") as Label3D
	facility_voice_player = root_playable.get_node_or_null("Audio/FacilityVoicePlayer") as AudioStreamPlayer
	tension_trigger1 = root_playable.get_node_or_null("TensionBeat1Trigger") as Area3D
	tension_trigger2 = root_playable.get_node_or_null("TensionBeat2Trigger") as Area3D
	if emergency_lights:
		corridor_light = emergency_lights.get_node_or_null("OmniLight_CorridorB") as OmniLight3D
	var zero_mon = root_playable.get_node_or_null("ZeroMonitor")
	if zero_mon:
		monitor_glow = zero_mon.get_node_or_null("OmniLight3D") as OmniLight3D

	var env_node := root_playable.get_node_or_null("Environment")
	if env_node:
		dir_light = env_node.get_node_or_null("Lighting/DirectionalLight3D") as DirectionalLight3D
		world_env = env_node.get_node_or_null("Environment/WorldEnvironment") as WorldEnvironment
	if not dir_light and is_inside_tree() and get_tree().current_scene:
		dir_light = get_tree().current_scene.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if not world_env and is_inside_tree() and get_tree().current_scene:
		world_env = get_tree().current_scene.get_node_or_null("WorldEnvironment") as WorldEnvironment

	if current_state == SequenceState.IDLE:
		if dir_light:
			original_directional_energy = dir_light.light_energy
		if world_env and world_env.environment:
			original_ambient_energy = world_env.environment.ambient_light_energy
	if _interior_lights.is_empty():
		_collect_interior_lights(root_playable)


func _collect_interior_lights(root_playable: Node) -> void:
	_interior_lights.clear()
	var arch := root_playable.get_node_or_null("Environment/Architecture")
	if not arch:
		return
	var queue: Array[Node] = [arch]
	while not queue.is_empty():
		var cur := queue.pop_back() as Node
		# Preserve exterior entrance & facade lighting outside the building
		if cur.name == "Portal_SouthEntrance":
			continue
		if cur is Light3D and not (cur is DirectionalLight3D):
			var l := cur as Light3D
			_interior_lights.append({
				"light": l,
				"energy": l.light_energy,
				"visible": l.visible
			})
		for child in cur.get_children():
			queue.append(child)


func _set_interior_lights_scale(scale_val: float) -> void:
	for entry in _interior_lights:
		var l: Light3D = entry.get("light", null)
		if l and is_instance_valid(l):
			var base_e: float = float(entry.get("energy", 0.7))
			l.light_energy = base_e * scale_val
			l.visible = bool(entry.get("visible", true)) if scale_val > 0.005 else false


func _connect_signals() -> void:
	var dm = preload("res://scripts/investigation/deduction_manager.gd").instance
	if dm:
		if not dm.master_deduction_completed.is_connected(_on_master_deduction_completed):
			dm.master_deduction_completed.connect(_on_master_deduction_completed)
		if not dm.board_toggled.is_connected(_on_board_toggled):
			dm.board_toggled.connect(_on_board_toggled)

	if control_trigger and not control_trigger.body_entered.is_connected(_on_control_room_entered):
		control_trigger.body_entered.connect(_on_control_room_entered)

	if tension_trigger1 and not tension_trigger1.body_entered.is_connected(_on_tension_beat1_entered):
		tension_trigger1.body_entered.connect(_on_tension_beat1_entered)

	if tension_trigger2 and not tension_trigger2.body_entered.is_connected(_on_tension_beat2_entered):
		tension_trigger2.body_entered.connect(_on_tension_beat2_entered)


func _on_master_deduction_completed() -> void:
	if has_triggered:
		return

	# Check if EvidenceBoard is open
	var root_playable := get_parent()
	var eboard = root_playable.get_node_or_null("UI/EvidenceBoard") if root_playable else null
	if not eboard and is_inside_tree() and get_tree().current_scene:
		eboard = get_tree().current_scene.get_node_or_null("UI/EvidenceBoard")
	if eboard and eboard.is_open:
		current_state = SequenceState.ARMED_WAITING_FOR_CLOSE
	else:
		_start_pre_event_delay()


func _on_board_toggled(is_open: bool) -> void:
	if current_state == SequenceState.ARMED_WAITING_FOR_CLOSE and not is_open:
		_start_pre_event_delay()


func _start_pre_event_delay() -> void:
	if has_triggered:
		return
	has_triggered = true
	current_state = SequenceState.PRE_EVENT_DELAY

	if sequence_tween and sequence_tween.is_valid():
		sequence_tween.kill()

	sequence_tween = create_tween()
	# Natural pause (1.5s) after returning to gameplay
	sequence_tween.tween_interval(1.5)
	sequence_tween.tween_callback(_execute_lighting_disturbance)


func _execute_lighting_disturbance() -> void:
	current_state = SequenceState.DISTURBANCE
	sequence_started.emit()

	if dir_light:
		original_directional_energy = dir_light.light_energy
	if world_env and world_env.environment:
		original_ambient_energy = world_env.environment.ambient_light_energy
	if _interior_lights.is_empty() and get_parent():
		_collect_interior_lights(get_parent())

	# Clear any pending evidence notifications so they never collide with ZERO
	var root_playable := get_parent()
	var notif = root_playable.get_node_or_null("UI/EvidenceNotification") if root_playable else null
	if not notif and is_inside_tree() and get_tree().current_scene:
		notif = get_tree().current_scene.get_node_or_null("UI/EvidenceNotification")
	if notif and notif.has_method("clear_queue"):
		notif.clear_queue()

	# Temporarily lock player control for clarity (target 3-5 seconds total)
	if facility_voice_player and facility_voice_player.playing:
		facility_voice_player.stop()
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(false)

	if sequence_tween and sequence_tween.is_valid():
		sequence_tween.kill()

	sequence_tween = create_tween()

	if dir_light:
		# Dip 1 (0.15s)
		sequence_tween.tween_property(dir_light, "light_energy", original_directional_energy * 0.25, 0.15).set_trans(Tween.TRANS_QUAD)
		sequence_tween.parallel().tween_method(_set_interior_lights_scale, 1.0, 0.22, 0.15)
		# Restore (0.15s)
		sequence_tween.tween_property(dir_light, "light_energy", original_directional_energy, 0.15).set_trans(Tween.TRANS_QUAD)
		sequence_tween.parallel().tween_method(_set_interior_lights_scale, 0.22, 0.92, 0.15)
		# Brief hold (0.35s)
		sequence_tween.tween_interval(0.35)
		# Dip 2 (0.2s)
		sequence_tween.tween_property(dir_light, "light_energy", original_directional_energy * 0.10, 0.2).set_trans(Tween.TRANS_QUAD)
		sequence_tween.parallel().tween_method(_set_interior_lights_scale, 0.92, 0.10, 0.2)
		# Sputter restore (0.1s)
		sequence_tween.tween_property(dir_light, "light_energy", original_directional_energy * 0.40, 0.1).set_trans(Tween.TRANS_QUAD)
		sequence_tween.parallel().tween_method(_set_interior_lights_scale, 0.10, 0.35, 0.1)
		# Final cutoff (0.1s)
		sequence_tween.tween_property(dir_light, "light_energy", 0.0, 0.1).set_trans(Tween.TRANS_QUAD)
		sequence_tween.parallel().tween_method(_set_interior_lights_scale, 0.35, 0.0, 0.1)
	else:
		sequence_tween.tween_method(_set_interior_lights_scale, 1.0, 0.22, 0.15)
		sequence_tween.tween_method(_set_interior_lights_scale, 0.22, 0.92, 0.15)
		sequence_tween.tween_interval(0.35)
		sequence_tween.tween_method(_set_interior_lights_scale, 0.92, 0.0, 0.4)

	sequence_tween.tween_callback(_execute_blackout)


func _execute_blackout() -> void:
	current_state = SequenceState.BLACKOUT
	blackout_triggered.emit()

	_set_interior_lights_scale(0.0)
	if dir_light:
		dir_light.light_energy = 0.0

	if world_env and world_env.environment:
		world_env.environment.ambient_light_energy = 0.16

	if sequence_tween and sequence_tween.is_valid():
		sequence_tween.kill()

	sequence_tween = create_tween()
	# Brief silence in pitch darkness (0.6s)
	sequence_tween.tween_interval(0.6)
	# Play facility voice: "Emergency power protocol active."
	sequence_tween.tween_callback(func():
		_play_facility_voice(AUDIO_FACILITY_PROTOCOL)
	)
	# Hold for announcement duration (~3.2s)
	sequence_tween.tween_interval(3.2)
	sequence_tween.tween_callback(_activate_emergency_lighting)


func _activate_emergency_lighting() -> void:
	current_state = SequenceState.EMERGENCY
	emergency_lighting_activated.emit()

	if emergency_lights:
		emergency_lights.visible = true
	_set_interior_lights_scale(0.24)
	if world_env and world_env.environment:
		world_env.environment.ambient_light_energy = maxf(original_ambient_energy * 0.65, 0.45)

	# Activate in-world Control Room monitor
	if monitor_label:
		monitor_label.visible = true
		var mon_parent = monitor_label.get_parent()
		if mon_parent:
			var monitor_light = mon_parent.get_node_or_null("OmniLight3D") as OmniLight3D
			if monitor_light:
				monitor_light.visible = true

	var root_playable := get_parent()
	# Activate in-world Corridor Monitor right at the checkpoint
	var cm = root_playable.get_node_or_null("CorridorMonitor") if root_playable else null
	if cm:
		var cml = cm.get_node_or_null("Label3D") as Label3D
		if cml:
			cml.visible = true
		var cmo = cm.get_node_or_null("OmniLight3D") as OmniLight3D
		if cmo:
			cmo.visible = true

	# Unlock the Restricted Security Checkpoint physically via ZERO compromise
	var checkpoint = root_playable.get_node_or_null("RestrictedCheckpoint") if root_playable else null
	if checkpoint and checkpoint.has_method("unlock_checkpoint"):
		checkpoint.unlock_checkpoint()

	if sequence_tween and sequence_tween.is_valid():
		sequence_tween.kill()

	sequence_tween = create_tween()
	# Facility voice line 2: "Primary systems offline."
	sequence_tween.tween_callback(func():
		_play_facility_voice(AUDIO_FACILITY_OFFLINE)
	)
	# Wait for line (~2.8s) + short tension beat (0.8s)
	sequence_tween.tween_interval(3.6)
	sequence_tween.tween_callback(_show_narrative_message)


func _play_facility_voice(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	if not facility_voice_player:
		facility_voice_player = AudioStreamPlayer.new()
		facility_voice_player.name = "FacilityVoicePlayer"
		facility_voice_player.bus = "Master"
		add_child(facility_voice_player)
	facility_voice_player.stream = load(path)
	facility_voice_player.play()


func _show_narrative_message() -> void:
	current_state = SequenceState.MESSAGE
	zero_message_displayed.emit()

	if narrative_ui and narrative_ui.has_method("display_zero_sequence"):
		narrative_ui.display_zero_sequence(_on_narrative_sequence_complete)
	else:
		_on_narrative_sequence_complete()


func _on_narrative_sequence_complete() -> void:
	current_state = SequenceState.COMPLETE

	# Transition corridor monitor from WELCOME AARAV to functional override status
	var root_playable := get_parent()
	var cm = root_playable.get_node_or_null("CorridorMonitor") if root_playable else null
	if cm:
		var cml = cm.get_node_or_null("Label3D") as Label3D
		if cml:
			cml.text = "[ SYSTEM OVERRIDE ]\n\nACCESS GRANTED\nPROCEED TO OPERATIONS"
			cml.modulate = Color(0.2, 0.95, 0.5, 1.0)

	# 1. Restore player locomotion and camera
	if facility_voice_player and facility_voice_player.playing:
		facility_voice_player.stop()
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Restore city exterior lighting & bring interior Reserve operational backup lighting back to readable strength
	if dir_light:
		dir_light.light_energy = original_directional_energy
	if world_env and world_env.environment:
		world_env.environment.ambient_light_energy = original_ambient_energy
	_set_interior_lights_scale(0.82)

	# 2. Update objective
	var om = preload("res://scripts/narrative/objective_manager.gd").instance
	if om:
		om.set_objective("CHECKPOINT OVERRIDDEN // ENTER RESTRICTED OPERATIONS")

	sequence_completed.emit()


func _on_control_room_entered(body: Node3D) -> void:
	if body != player:
		return

	if current_state == SequenceState.COMPLETE and not control_room_logged:
		control_room_logged = true
		control_room_reached.emit()
		var om = preload("res://scripts/narrative/objective_manager.gd").instance
		if om:
			om.set_objective("CONTROL ROOM REACHED // ACCESS SECURITY ARCHIVE")


func _on_tension_beat1_entered(body: Node3D) -> void:
	if body != player or tension_beat1_logged:
		return
	if current_state == SequenceState.COMPLETE:
		tension_beat1_logged = true
		if corridor_light:
			var tw = create_tween()
			tw.tween_property(corridor_light, "light_energy", 0.3, 0.1)
			tw.tween_property(corridor_light, "light_energy", 0.9, 0.1)
			tw.tween_property(corridor_light, "light_energy", 0.4, 0.1)
			tw.tween_property(corridor_light, "light_energy", 1.1, 0.15)


func _on_tension_beat2_entered(body: Node3D) -> void:
	if body != player or tension_beat2_logged:
		return
	if current_state == SequenceState.COMPLETE:
		tension_beat2_logged = true
		if monitor_glow:
			var tw = create_tween()
			tw.tween_property(monitor_glow, "omni_range", 7.0, 0.4).set_trans(Tween.TRANS_QUAD)
			tw.parallel().tween_property(monitor_glow, "light_energy", 1.5, 0.4).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(monitor_glow, "omni_range", 4.5, 0.5).set_trans(Tween.TRANS_QUAD)
			tw.parallel().tween_property(monitor_glow, "light_energy", 0.9, 0.5).set_trans(Tween.TRANS_QUAD)


func reset_state() -> void:
	current_state = SequenceState.IDLE
	has_triggered = false
	control_room_logged = false
	tension_beat1_logged = false
	tension_beat2_logged = false
	if dir_light:
		dir_light.light_energy = original_directional_energy
	if world_env and world_env.environment:
		world_env.environment.ambient_light_energy = original_ambient_energy
	_set_interior_lights_scale(1.0)
	if emergency_lights:
		emergency_lights.visible = false
	if monitor_label:
		monitor_label.visible = false
		var mon_parent = monitor_label.get_parent()
		if mon_parent:
			var monitor_light = mon_parent.get_node_or_null("OmniLight3D") as OmniLight3D
			if monitor_light:
				monitor_light.visible = false
	if facility_voice_player and facility_voice_player.playing:
		facility_voice_player.stop()
	var root_playable := get_parent()
	var cm = root_playable.get_node_or_null("CorridorMonitor") if root_playable else null
	if cm:
		var cml = cm.get_node_or_null("Label3D") as Label3D
		if cml:
			cml.visible = false
		var cmo = cm.get_node_or_null("OmniLight3D") as OmniLight3D
		if cmo:
			cmo.visible = false
	var checkpoint = root_playable.get_node_or_null("RestrictedCheckpoint") if root_playable else null
	if checkpoint and "is_locked" in checkpoint:
		checkpoint.is_locked = true
		if checkpoint.has_method("_update_visual_state"):
			checkpoint._update_visual_state(false)
	if player and player.has_method("set_player_control_enabled"):
		player.set_player_control_enabled(true)
