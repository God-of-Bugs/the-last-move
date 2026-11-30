## StealthHUD — Phase 8 Stealth Foundation
## Minimalist detection indicator:
##   UNSEEN (no bar) / SUSPICIOUS (partial amber) / DETECTED (red flash)
## Shows guard state label in dev/debug mode.
extends CanvasLayer

# ─── Node References ─────────────────────────────────────────────────────────
@onready var _detection_bar: ProgressBar = $DetectionPanel/DetectionBar
@onready var _status_label: Label = $DetectionPanel/StatusLabel
@onready var _detected_overlay: Panel = $DetectedOverlay
@onready var _guard_state_label: Label = $GuardStateLabel
@onready var _success_panel: Panel = $SuccessPanel
@onready var _success_label: Label = $SuccessPanel/SuccessLabel

# ─── Constants ───────────────────────────────────────────────────────────────
const COLOR_UNSEEN := Color(0.25, 0.9, 0.45, 1.0)    # dim green
const COLOR_SUSPICIOUS := Color(0.95, 0.7, 0.1, 1.0) # amber
const COLOR_ALERT := Color(0.95, 0.15, 0.1, 1.0)     # red

# ─── State ───────────────────────────────────────────────────────────────────
var _detected_visible: bool = false

# ─── Ready ───────────────────────────────────────────────────────────────────
func _ready() -> void:
	visible = false  # Hidden until service access is triggered
	if _detected_overlay:
		_detected_overlay.visible = false
		_detected_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _success_panel:
		_success_panel.visible = false
		_success_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _status_label:
		_status_label.text = "UNSEEN"
	if _guard_state_label:
		_guard_state_label.text = "CTRL/C: CROUCH IN COVER"


# ─── Public API ──────────────────────────────────────────────────────────────

func set_detection_value(value: float) -> void:
	if _detection_bar:
		_detection_bar.value = value * 100.0
		if value <= 0.0:
			_detection_bar.modulate = COLOR_UNSEEN
			if _status_label:
				_status_label.text = "UNSEEN"
				_status_label.modulate = COLOR_UNSEEN
		elif value < 0.68:
			_detection_bar.modulate = COLOR_SUSPICIOUS
			if _status_label:
				_status_label.text = "SUSPICIOUS"
				_status_label.modulate = COLOR_SUSPICIOUS
		elif value < 1.0:
			_detection_bar.modulate = Color(1.0, 0.45, 0.12, 1.0)
			if _status_label:
				_status_label.text = "WARNING — SEEK COVER"
				_status_label.modulate = Color(1.0, 0.45, 0.12, 1.0)
		else:
			_detection_bar.modulate = COLOR_ALERT
			if _status_label:
				_status_label.text = "DETECTED"
				_status_label.modulate = COLOR_ALERT


func set_guard_state_label(state_name: String) -> void:
	if not _guard_state_label:
		return
	match state_name:
		"PATROL":
			_guard_state_label.text = "GUARD: PATROLLING  |  CTRL/C: CROUCH"
		"SUSPICIOUS":
			_guard_state_label.text = "GUARD: INVESTIGATING"
		"WARN":
			_guard_state_label.text = "GUARD: WARNING — BREAK LINE OF SIGHT"
		"ALERT":
			_guard_state_label.text = "GUARD: PURSUIT ACTIVE"
		"SEARCH":
			_guard_state_label.text = "GUARD: SEARCHING AREA"
		"RETURN":
			_guard_state_label.text = "GUARD: RETURNING TO ROUTE"
		_:
			_guard_state_label.text = state_name


func show_detected() -> void:
	if _detected_visible:
		return
	_detected_visible = true
	if _detected_overlay:
		_detected_overlay.visible = true
		_detected_overlay.modulate = Color(0.9, 0.1, 0.1, 0.6)
		# Fade in/out
		var tw := create_tween()
		tw.tween_property(_detected_overlay, "modulate:a", 0.65, 0.15)
		tw.tween_interval(1.2)
		tw.tween_property(_detected_overlay, "modulate:a", 0.0, 0.3)


func hide_detected() -> void:
	_detected_visible = false
	if _detected_overlay:
		var tw := create_tween()
		tw.tween_property(_detected_overlay, "modulate:a", 0.0, 0.3)
		tw.tween_callback(func(): _detected_overlay.visible = false)


func show_stealth_success() -> void:
	if _success_panel:
		_success_panel.visible = true
		_success_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_success_panel, "modulate:a", 1.0, 0.4)
		tw.tween_interval(2.5)
		tw.tween_property(_success_panel, "modulate:a", 0.0, 0.8)
		tw.tween_callback(func(): _success_panel.visible = false)
