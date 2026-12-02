## NationalReserveBuilding — Physical National Reserve Bank Landmark inside Nexus City
## Keeps lightweight exterior architecture visible down Hero Street while streaming/mounting
## the full interactive bank interior (blackout_playable.tscn) without duplicate Player/UI/Sky.
extends Node3D

const BANK_PLAYABLE_PATH := "res://scene/levels/blackout_playable.tscn"
const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")

@export var mount_distance_m: float = 82.0
@export var visibility_cull_distance_m: float = 165.0

@onready var interior_anchor: Node3D = $InteriorAnchor

var _bank_instance: Node3D = null
var _is_mounted: bool = false
var _approach_triggered: bool = false
var _player: CharacterBody3D = null


func _ready() -> void:
	_resolve_player()
	# Check immediately in case player spawns nearby in tests
	_evaluate_streaming()


func _process(_delta: float) -> void:
	if not _player or not is_instance_valid(_player):
		_resolve_player()
	_evaluate_streaming()


func _resolve_player() -> void:
	if is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D


func get_entrance_world_pos() -> Vector3:
	return to_global(Vector3(0.0, 2.2, 20.2))


func get_scanner_world_pos() -> Vector3:
	if _bank_instance:
		var scanner := _bank_instance.find_child("ExteriorBiometricReader", true, false) as Node3D
		if scanner:
			return scanner.global_position
	return to_global(Vector3(2.4, 1.4, 21.2))


func force_mount_interior() -> void:
	if not _is_mounted:
		_mount_reserve_interior()
	if interior_anchor:
		interior_anchor.visible = true


func is_interior_mounted() -> bool:
	return _is_mounted


func _evaluate_streaming() -> void:
	if not _player:
		return

	var entrance_pos := get_entrance_world_pos()
	var dist := _player.global_position.distance_to(entrance_pos)

	# Stream in interior once player enters Chunk (0, -1) / Financial Avenue so Chunk (0, -2) is already active
	if not _is_mounted and (_player.global_position.z <= -36.0 or dist <= mount_distance_m):
		_mount_reserve_interior()

	if _is_mounted and interior_anchor:
		var should_show := dist <= visibility_cull_distance_m or _player.global_position.z <= -32.0
		if interior_anchor.visible != should_show:
			interior_anchor.visible = should_show

	if not _approach_triggered and dist <= 16.0:
		_trigger_approach_feedback()


func _mount_reserve_interior() -> void:
	if _is_mounted:
		return
	var ps := load(BANK_PLAYABLE_PATH) as PackedScene
	if not ps:
		push_error("[NationalReserveBuilding] Failed to load: %s" % BANK_PLAYABLE_PATH)
		return

	var bank := ps.instantiate() as Node3D
	if not bank:
		return

	# Strip host-only & editor-camera nodes before entering SceneTree so Nexus City keeps single Player/UI/Sky/Ground/Camera
	for rel_path in [
		"Player",
		"PerimeterBoundaries",
		"UI",
		"Environment/Architecture/Ground",
		"Environment/Lighting/DirectionalLight3D",
		"Environment/Environment/WorldEnvironment",
		"Environment/Markers/InspectionCamera",
	]:
		var node := bank.get_node_or_null(rel_path)
		if node:
			if node.get_parent():
				node.get_parent().remove_child(node)
			node.free()

	_is_mounted = true
	_bank_instance = bank
	if interior_anchor:
		interior_anchor.add_child(bank)
	else:
		add_child(bank)

	# Keep CharacterBody3D guards at true 1:1 human scale & ensure South Gate / Inside guards stand cleanly on floor
	var inv_scale := 1.0 / maxf(scale.x, 0.01)
	for g_name in ["ExteriorGuard", "InsideGuard", "Guard"]:
		var g := bank.get_node_or_null(g_name) as CharacterBody3D
		if g:
			g.scale = Vector3.ONE * inv_scale
			g.velocity = Vector3.ZERO
			if g_name == "ExteriorGuard":
				g.position = Vector3(3.8, 0.05, 22.6)
			elif g_name == "InsideGuard":
				g.position = Vector3(-1.4, 0.05, 11.5)
				g.rotation = Vector3(0.0, PI, 0.0)

	# Only restore player camera if Aarav is actually active on foot (do not steal vehicle chase camera).
	if _player and is_instance_valid(_player) and _player.visible and _player.control_enabled:
		var player_cam := _player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
		if player_cam:
			player_cam.make_current()


func _trigger_approach_feedback() -> void:
	_approach_triggered = true

	var om = ObjectiveManagerScript.instance
	if om:
		var cur: String = om.get_current_objective()
		if cur.is_empty() or cur == "LOCATE THE NATIONAL RESERVE":
			om.set_objective("ENTER NATIONAL RESERVE // VERIFY BIOMETRICS AT SOUTH ENTRANCE")
			om.set_waypoint(get_scanner_world_pos() + Vector3(0.0, 0.7, 0.0), "SOUTH ENTRANCE")

	var root := get_tree().root if is_inside_tree() else null
	var dbox = root.find_child("DialogueBox", true, false) if root else null
	if dbox and dbox.has_method("show_transient_line"):
		dbox.show_transient_line(
			"AARAV",
			"National Reserve ahead. Lockdown is active — verify credentials at the entrance terminal.",
			Color(0.35, 0.75, 0.95),
			4.2
		)
