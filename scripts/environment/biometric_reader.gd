## BiometricReader — High-Security Biometric Verification Terminal
## Controls authorization and access to the Main Vault high-security sliding door.
## Features a dedicated in-game biometric scanning sequence:
##   - Optical scanner plate with animated scanning beam sweep
##   - Multi-stage real-time progress display [ ■■■□□ ]
##   - Dynamic status LED transitions (Standby Cyan -> Scanning Pulse -> Emerald Verified / Red Denied)
##   - Clearance evaluation connected to InvestigationManager and Level 4 credentials.
class_name BiometricReader
extends Node3D

signal verification_attempted(success: bool)
signal access_granted()
signal access_denied(reason: String)
signal scanning_started()

enum State {
	STANDBY,
	SCANNING,
	GRANTED,
	DENIED
}

@export var target_door_path: NodePath = NodePath("../BiometricSecurityDoor")
@export var is_authorized: bool = false
@export var override_clearance: bool = false
@export var required_evidence_id: String = "dead_identity"
@export var clearance_level: int = 4
@export var scan_duration: float = 1.4

@export var prompt_message: String = "Scan Biometric Clearance"
@export var granted_message: String = "BIOMETRIC VERIFIED\n[ CLEARANCE LEVEL 4 ]\n[ ACCESS GRANTED ]"
@export var denied_message: String = "ACCESS DENIED\n[ LEVEL 4 REQUIRED ]\n[ NO MATCH FOUND ]"
@export var default_display_text: String = "NATIONAL RESERVE\n[ LEVEL 4 PORTAL ]\n[ PLACE HAND ON SCANNER ]"
@export var hud_granted_message: String = ""
@export var hud_denied_message: String = ""

const COLOR_DENIED := Color(0.95, 0.15, 0.1, 1.0)
const COLOR_AUTHORIZED := Color(0.2, 0.95, 0.45, 1.0)
const COLOR_STANDBY := Color(0.15, 0.7, 0.95, 1.0)
const COLOR_SCANNING := Color(0.95, 0.75, 0.2, 1.0)

var current_state: State = State.STANDBY
var target_door: Node3D = null

@onready var status_light: OmniLight3D = get_node_or_null("StatusLED") as OmniLight3D
@onready var status_display: Label3D = get_node_or_null("StatusDisplay") as Label3D
@onready var scanner_prism: MeshInstance3D = get_node_or_null("ScannerPrism") as MeshInstance3D
@onready var scanner_beam: MeshInstance3D = get_node_or_null("ScannerBeam") as MeshInstance3D
@onready var interaction_area: Interactable = get_node_or_null("InteractionArea") as Interactable

var _scan_tween: Tween = null
var _reset_timer: SceneTreeTimer = null


func _ready() -> void:
	_resolve_target_door()
	call_deferred("_resolve_target_door")
	_setup_materials()
	_setup_interaction()
	_set_state(State.STANDBY)


func _setup_materials() -> void:
	if scanner_prism:
		if scanner_prism.material_override == null:
			var active_mat = scanner_prism.get_active_material(0)
			if active_mat:
				scanner_prism.material_override = active_mat.duplicate()
			else:
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.12, 0.24, 0.28, 1)
				mat.roughness = 0.2
				mat.metallic = 0.8
				mat.emission_enabled = true
				mat.emission = Color(0.1, 0.5, 0.7, 1)
				scanner_prism.material_override = mat


func get_target_door() -> Node3D:
	if target_door == null:
		_resolve_target_door()
	return target_door


func _resolve_target_door() -> void:
	if target_door == null and not target_door_path.is_empty():
		target_door = get_node_or_null(target_door_path) as Node3D
		if target_door:
			if target_door.has_signal("door_closed") and not target_door.door_closed.is_connected(_on_target_door_closed):
				target_door.door_closed.connect(_on_target_door_closed)
			if target_door.has_signal("door_opened") and not target_door.door_opened.is_connected(_on_target_door_opened):
				target_door.door_opened.connect(_on_target_door_opened)


func _setup_interaction() -> void:
	if interaction_area == null:
		interaction_area = get_node_or_null("InteractionArea") as Interactable

	if interaction_area:
		interaction_area.prompt_text = prompt_message
		if not interaction_area.interacted.is_connected(_on_interacted):
			interaction_area.interacted.connect(_on_interacted)


func _on_target_door_closed() -> void:
	if current_state != State.SCANNING:
		_set_state(State.STANDBY)
		if interaction_area:
			interaction_area.prompt_text = prompt_message


func _on_target_door_opened() -> void:
	if interaction_area:
		interaction_area.prompt_text = "Close Security Door" if target_door else prompt_message


func _on_interacted(_by: Node = null) -> void:
	interact(_by)


## Evaluates whether the player satisfies Level 4 biometric clearance
func evaluate_authorization() -> bool:
	if is_authorized or override_clearance:
		return true

	# Check InvestigationManager for credential / identity clue
	if not required_evidence_id.is_empty():
		if is_inside_tree() and get_tree() and get_tree().root:
			var im = get_tree().root.get_node_or_null("InvestigationManager")
			if im and im.has_method("is_discovered") and im.is_discovered(required_evidence_id):
				return true

		var im_script = preload("res://scripts/investigation/investigation_manager.gd")
		if im_script and im_script.instance and im_script.instance.has_method("is_discovered"):
			if im_script.instance.is_discovered(required_evidence_id):
				return true

	return false


## Public interaction method
func interact(_by: Node = null) -> void:
	if current_state == State.SCANNING:
		return

	_resolve_target_door()

	# If the target door is animating, ignore
	if target_door and target_door.is_animating:
		return

	# If already open, allow closing through the terminal
	if target_door and target_door.is_open:
		if target_door._is_player_in_doorway():
			_show_blocked_feedback()
			return
		target_door.close_door()
		if interaction_area:
			interaction_area.prompt_text = prompt_message
		return

	# Start dedicated scanning sequence
	if _by and _by.has_method("play_interaction_anim"):
		_by.play_interaction_anim("biometric")
	start_scanning_sequence()


func start_scanning_sequence() -> void:
	_set_state(State.SCANNING)
	scanning_started.emit()

	if interaction_area:
		interaction_area.prompt_text = "Authenticating Biometrics..."

	if _scan_tween and _scan_tween.is_valid():
		_scan_tween.kill()

	if is_inside_tree():
		_scan_tween = create_tween()

		# Stage 1: Optical dermal acquisition (0.0s - 0.35s)
		_scan_tween.tween_callback(func():
			_update_scanner_visuals(0.2, "ACQUIRING DERMAL PRINT...\n[ \u25a0\u25a1\u25a1\u25a1\u25a1 ] 20%")
		)
		_scan_tween.tween_interval(scan_duration * 0.25)

		# Stage 2: Feature vector extraction (0.35s - 0.7s)
		_scan_tween.tween_callback(func():
			_update_scanner_visuals(0.55, "SCANNING VASCULAR RIDGES...\n[ \u25a0\u25a1\u25a1\u25a1 ] 55%")
		)
		_scan_tween.tween_interval(scan_duration * 0.25)

		# Stage 3: Reserve security database lookup (0.7s - 1.05s)
		_scan_tween.tween_callback(func():
			_update_scanner_visuals(0.85, "MATCHING RESERVE CREDENTIALS...\n[ \u25a0\u25a0\u25a0\u25a1 ] 85%")
		)
		_scan_tween.tween_interval(scan_duration * 0.25)

		# Stage 4: Clearance level verification (1.05s - 1.4s)
		_scan_tween.tween_callback(func():
			_update_scanner_visuals(1.0, "EVALUATING LEVEL 4 CLEARANCE...\n[ \u25a0\u25a0\u25a0\u25a0\u25a0 ] 100%")
		)
		_scan_tween.tween_interval(scan_duration * 0.25)

		# Stage 5: Final evaluation
		_scan_tween.tween_callback(_on_scan_completed)
	else:
		_on_scan_completed()


func _update_scanner_visuals(_progress: float, text: String) -> void:
	if status_display:
		status_display.text = text
		status_display.modulate = COLOR_SCANNING

	if status_light:
		status_light.light_color = COLOR_SCANNING
		status_light.light_energy = 1.4

	if scanner_prism and scanner_prism.material_override:
		var mat = scanner_prism.material_override as StandardMaterial3D
		if mat:
			mat.emission = Color(0.95, 0.7, 0.2)
			mat.emission_energy_multiplier = 1.5

	if scanner_beam:
		scanner_beam.visible = true
		var base_y := scanner_prism.position.y if scanner_prism else 0.06
		scanner_beam.position.y = base_y + lerpf(-0.035, 0.035, _progress)


func _on_scan_completed() -> void:
	var authorized := evaluate_authorization()
	verification_attempted.emit(authorized)

	if authorized:
		_handle_access_granted()
	else:
		_handle_access_denied()


func _handle_access_granted() -> void:
	_set_state(State.GRANTED)
	access_granted.emit()

	if status_display:
		status_display.text = granted_message
		status_display.modulate = COLOR_AUTHORIZED

	if status_light:
		status_light.light_color = COLOR_AUTHORIZED
		status_light.light_energy = 2.0

	if scanner_prism and scanner_prism.material_override:
		var mat = scanner_prism.material_override as StandardMaterial3D
		if mat:
			mat.emission = Color(0.2, 0.95, 0.45)
			mat.emission_energy_multiplier = 2.2

	if scanner_beam:
		scanner_beam.visible = false

	var granted_hud := hud_granted_message if not hud_granted_message.is_empty() else "Biometric Signature Verified. Level 4 Clearance Granted."
	_show_transient_hud("SECURITY TERMINAL", granted_hud, COLOR_AUTHORIZED)

	# Unlock and open target door
	if target_door:
		target_door.open_door()

	if interaction_area:
		interaction_area.prompt_text = "Close Security Door" if target_door else prompt_message


func _handle_access_denied() -> void:
	_set_state(State.DENIED)
	access_denied.emit("CLEARANCE_LEVEL_4_REQUIRED")

	if interaction_area:
		interaction_area.prompt_text = "Retry Biometric Scan"

	if status_display:
		status_display.text = denied_message
		status_display.modulate = COLOR_DENIED

	if status_light:
		status_light.light_color = COLOR_DENIED
		status_light.light_energy = 2.2

	if scanner_prism and scanner_prism.material_override:
		var mat = scanner_prism.material_override as StandardMaterial3D
		if mat:
			mat.emission = Color(0.95, 0.15, 0.1)
			mat.emission_energy_multiplier = 2.0

	if scanner_beam:
		scanner_beam.visible = false

	# Strobe alarm pulse
	if is_inside_tree():
		var pulse := create_tween()
		if status_light and pulse:
			pulse.tween_property(status_light, "light_energy", 0.2, 0.1)
			pulse.tween_property(status_light, "light_energy", 2.2, 0.15)
			pulse.tween_property(status_light, "light_energy", 0.4, 0.1)
			pulse.tween_property(status_light, "light_energy", 1.8, 0.15)

	var denied_hud := hud_denied_message if not hud_denied_message.is_empty() else "Access Denied. Level 4 Biometric Clearance Required."
	_show_transient_hud("SECURITY INTERLOCK", denied_hud, COLOR_DENIED)

	# Auto-reset to standby after delay
	if is_inside_tree():
		_reset_timer = get_tree().create_timer(2.6)
		_reset_timer.timeout.connect(func():
			if current_state == State.DENIED:
				_set_state(State.STANDBY)
		)


func _set_state(new_state: State) -> void:
	current_state = new_state

	match current_state:
		State.STANDBY:
			if status_display:
				status_display.text = default_display_text
				status_display.modulate = COLOR_STANDBY
			if status_light:
				status_light.light_color = COLOR_STANDBY
				status_light.light_energy = 0.8
				status_light.omni_range = 1.2
			if scanner_prism and scanner_prism.material_override:
				var mat = scanner_prism.material_override as StandardMaterial3D
				if mat:
					mat.emission = Color(0.1, 0.5, 0.7)
					mat.emission_energy_multiplier = 0.9
			if scanner_beam:
				scanner_beam.visible = false
			if interaction_area:
				interaction_area.prompt_text = prompt_message


func _show_blocked_feedback() -> void:
	if status_display:
		status_display.text = "THRESHOLD BLOCKED\n[ CLEAR DOORWAY TO CLOSE ]"
		status_display.modulate = COLOR_DENIED
	_show_transient_hud("SAFETY SENSOR", "Doorway blocked. Clear threshold to close.", COLOR_DENIED)


func _show_transient_hud(speaker: String, message: String, color: Color) -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	if not root:
		return
	var dbox = root.find_child("DialogueBox", true, false)
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(speaker, message, color, 3.0)
