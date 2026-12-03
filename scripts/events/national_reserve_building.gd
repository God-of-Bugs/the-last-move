## NationalReserveBuilding — Physical National Reserve Bank Landmark inside Nexus City
## Keeps lightweight exterior architecture visible down Hero Street while streaming/mounting
## the full interactive bank interior (blackout_playable.tscn) incrementally without duplicate Player/UI/Sky.
extends Node3D

const BANK_PLAYABLE_PATH := "res://scene/levels/blackout_playable.tscn"
const ObjectiveManagerScript := preload("res://scripts/narrative/objective_manager.gd")

@export var mount_distance_m: float = 82.0
@export var visibility_cull_distance_m: float = 165.0

@onready var interior_anchor: Node3D = $InteriorAnchor

var _bank_instance: Node3D = null
var _mount_started: bool = false
var _is_mounted: bool = false
var _staged_finalized: bool = false
var _approach_triggered: bool = false
var _player: CharacterBody3D = null

# Incremental staging & batch-mounting state
var _staged_raw: Node3D = null
var _staged_bank: Node3D = null
var _staged_env: Node3D = null
var _staged_arch: Node3D = null
var _pending_mount_batches: Array[Array] = []
var _occluded_wing_nodes: Array[Node3D] = []
var _occluded_wings_revealed: bool = false


func _ready() -> void:
	ResourceLoader.load_threaded_request(BANK_PLAYABLE_PATH, "PackedScene", true)
	_resolve_player()
	# Check immediately in case player spawns nearby in tests
	_evaluate_streaming()


func _exit_tree() -> void:
	if _staged_raw and is_instance_valid(_staged_raw) and not _staged_raw.is_inside_tree():
		_staged_raw.free()
	_staged_raw = null
	if _staged_bank and is_instance_valid(_staged_bank) and not _staged_bank.is_inside_tree():
		_staged_bank.free()
	_staged_bank = null
	for batch in _pending_mount_batches:
		for pair in batch:
			var child_node: Node = pair[1]
			if child_node and is_instance_valid(child_node) and not child_node.is_inside_tree():
				child_node.free()
	_pending_mount_batches.clear()
	_occluded_wing_nodes.clear()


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
	if not _mount_started:
		_mount_reserve_interior()
	while not _pending_mount_batches.is_empty():
		_attach_next_mount_batch()
	_finalize_staged_mount()
	_is_mounted = true
	_reveal_all_occluded_wings_now()
	if interior_anchor:
		interior_anchor.visible = true


func is_interior_mounted() -> bool:
	return _is_mounted and _pending_mount_batches.is_empty()


func _evaluate_streaming() -> void:
	if not _player:
		return

	var entrance_pos := get_entrance_world_pos()
	var dist := _player.global_position.distance_to(entrance_pos)

	# 2-frame off-tree staging: Frame A instantiates packed scene, Frame B strips & partitions batches
	if not _mount_started and _staged_bank == null:
		if _staged_raw != null:
			_partition_staged_bank()
		elif ResourceLoader.load_threaded_get_status(BANK_PLAYABLE_PATH) == ResourceLoader.THREAD_LOAD_LOADED:
			_instantiate_raw_bank()

	# Mount initial entrance shell + Batch 0 once entering Chunk (0, -1) approach (staggered before Z=-42 chunk swap)
	if not _mount_started and (_player.global_position.z <= -32.0 or dist <= mount_distance_m):
		_mount_reserve_interior()

	if _mount_started:
		if not _pending_mount_batches.is_empty():
			_attach_next_mount_batch()
		if interior_anchor:
			var should_show := dist <= visibility_cull_distance_m or _player.global_position.z <= -30.0
			if interior_anchor.visible != should_show:
				interior_anchor.visible = should_show
		_update_occluded_wing_visibility(dist)

	if not _approach_triggered and dist <= 16.0:
		_trigger_approach_feedback()


func _instantiate_raw_bank() -> bool:
	if _staged_raw != null or _staged_bank != null:
		return true

	var ps: PackedScene = null
	var load_status := ResourceLoader.load_threaded_get_status(BANK_PLAYABLE_PATH)
	if load_status == ResourceLoader.THREAD_LOAD_LOADED:
		ps = ResourceLoader.load_threaded_get(BANK_PLAYABLE_PATH) as PackedScene
	if not ps:
		ps = load(BANK_PLAYABLE_PATH) as PackedScene
	if not ps:
		push_error("[NationalReserveBuilding] Failed to load: %s" % BANK_PLAYABLE_PATH)
		return false

	var bank := ps.instantiate() as Node3D
	if not bank:
		return false
	_staged_raw = bank
	return true


func _partition_staged_bank() -> bool:
	if _staged_bank != null:
		return true
	if _staged_raw == null:
		return false
	var bank := _staged_raw
	_staged_raw = null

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

	_staged_bank = bank
	_staged_env = bank.get_node_or_null("Environment") as Node3D
	_staged_arch = bank.get_node_or_null("Environment/Architecture") as Node3D
	_pending_mount_batches.clear()
	_occluded_wing_nodes.clear()
	_occluded_wings_revealed = false

	# Split MainHall subtrees so no single visible batch adds excessive meshes/lights in one frame.
	var main_hall := _staged_arch.get_node_or_null("MainHall") as Node3D if _staged_arch else null
	var mh_vis := main_hall.get_node_or_null("VisualDressing") as Node3D if main_hall else null
	var mh_portals := mh_vis.get_node_or_null("Portals") as Node3D if mh_vis else null

	# 6 small incremental batches (finishes within 6 frames of Z <= -32.0, clear of Z=-42 chunk swap)
	var batches: Array[Array] = [[], [], [], [], [], []]

	if main_hall:
		for n_name in ["HallColumns"]:
			var n := main_hall.get_node_or_null(n_name)
			if n:
				_detach_for_batch(n, main_hall, batches[2])
	if mh_vis:
		for v_name in ["Columns", "Ceiling"]:
			var v := mh_vis.get_node_or_null(v_name)
			if v:
				_detach_for_batch(v, mh_vis, batches[2])
		for v_name in ["WallDressing", "Lighting"]:
			var v := mh_vis.get_node_or_null(v_name)
			if v:
				_detach_for_batch(v, mh_vis, batches[3])
	if mh_portals:
		for p_name in ["Portal_SouthEntrance"]:
			var p := mh_portals.get_node_or_null(p_name)
			if p:
				_detach_for_batch(p, mh_portals, batches[1])
		for p_name in ["Portal_VaultWing", "Portal_CorridorB"]:
			var p := mh_portals.get_node_or_null(p_name)
			if p:
				_detach_for_batch(p, mh_portals, batches[3])

	var occluded_names := {
		"CorridorB": true, "SecurityOffice": true, "RestrictedCheckpointFrame": true,
		"VaultWing": true, "OperationsPassage": true, "Evidence": true,
		"ControlRoom": true, "OperationsServiceTransition": true, "ServerWing": true,
		"ServiceWingCoverProps": true, "ServiceWing": true, "AlternateStealthRoute": true,
		"EmergencyLights": true, "BlackLedgerCore": true, "ZeroMonitor": true,
		"RanaDossierProp": true,
	}

	var arch_batch_map := {
		"MainHall": 0,
		"CorridorB": 3, "SecurityOffice": 3, "RestrictedCheckpointFrame": 3,
		"VaultWing": 4, "OperationsPassage": 4,
		"ControlRoom": 5, "OperationsServiceTransition": 5, "ServerWing": 5,
		"ServiceWingCoverProps": 5, "ServiceWing": 5, "AlternateStealthRoute": 5,
	}
	if _staged_arch:
		for c in _staged_arch.get_children():
			var idx: int = arch_batch_map.get(c.name, 5)
			_detach_for_batch(c, _staged_arch, batches[idx], occluded_names.has(c.name))

	var bank_batch_map := {
		"PlayerSpawn": 0, "ExteriorGuard": 0, "ExteriorCheckpointTrigger": 0, "EntranceGuardTrigger": 0,
		"InsideGuard": 2, "CorridorMonitor": 2, "RestrictedCheckpoint": 2, "TensionBeat1Trigger": 2, "TensionBeat2Trigger": 2,
		"Evidence": 4,
		"ControlRoomTrigger": 5, "ZeroMonitor": 5, "ZeroFirstContact": 5, "TerminalInteractable": 5, "RanaDossierProp": 5,
		"EmergencyLights": 5, "Audio": 5, "ServiceAccessTrigger": 5, "StealthCheckpointTrigger": 5,
		"StealthExitTrigger": 5, "BlackLedgerCore": 5, "Guard": 5, "GuardManager": 5, "MissionController": 5,
	}
	# Collect Batch 5 controllers separately so every trigger, audio, core, and guard sibling
	# attaches before any controller executes _ready() (topological dependency order).
	var deferred_batch5_nodes: Dictionary = {}
	var ordered_batch5_names: Array[String] = [
		"ZeroFirstContact",
		"TerminalInteractable",
		"GuardManager",
		"MissionController",
	]
	for c in bank.get_children():
		if c == _staged_env:
			continue
		var idx: int = bank_batch_map.get(c.name, 5)
		if idx == 5 and c.name in ordered_batch5_names:
			deferred_batch5_nodes[c.name] = c
			_clear_owner_recursive(c)
			bank.remove_child(c)
			continue
		_detach_for_batch(c, bank, batches[idx], occluded_names.has(c.name))

	for ctrl_name in ordered_batch5_names:
		if deferred_batch5_nodes.has(ctrl_name):
			var ctrl_node: Node = deferred_batch5_nodes[ctrl_name]
			batches[5].append([bank, ctrl_node])

	_pending_mount_batches = batches
	return true


func _prepare_staged_bank() -> bool:
	if _staged_bank != null:
		return true
	if not _instantiate_raw_bank():
		return false
	return _partition_staged_bank()


func _detach_for_batch(child: Node, target_parent: Node, batch: Array, mark_occluded: bool = false) -> void:
	_clear_owner_recursive(child)
	target_parent.remove_child(child)
	if mark_occluded and child is Node3D and (child as Node3D).visible:
		(child as Node3D).visible = false
		_occluded_wing_nodes.append(child as Node3D)
	batch.append([target_parent, child])


func _should_keep_wings_occluded(dist: float) -> bool:
	if not _player or not is_instance_valid(_player):
		return false
	# Only keep deep interior wings occluded while the player is driving along Hero Street outside.
	return not _player.visible and _player.global_position.z > -112.0 and absf(_player.global_position.x) < 12.0 and dist > 10.0


func _update_occluded_wing_visibility(dist: float) -> void:
	if _occluded_wings_revealed:
		return
	if _should_keep_wings_occluded(dist):
		return
	var revealed_this_frame := 0
	for n in _occluded_wing_nodes:
		if is_instance_valid(n) and n.is_inside_tree() and not n.visible:
			n.visible = true
			revealed_this_frame += 1
			if revealed_this_frame >= 2:
				return
	if _pending_mount_batches.is_empty():
		var any_hidden := false
		for n in _occluded_wing_nodes:
			if is_instance_valid(n) and not n.visible:
				any_hidden = true
				break
		if not any_hidden:
			_occluded_wings_revealed = true


func _reveal_all_occluded_wings_now() -> void:
	for n in _occluded_wing_nodes:
		if is_instance_valid(n):
			n.visible = true
	_occluded_wings_revealed = true


func _clear_owner_recursive(node: Node) -> void:
	node.owner = null
	for c in node.get_children():
		_clear_owner_recursive(c)


func _mount_reserve_interior() -> void:
	if _mount_started:
		return
	if not _prepare_staged_bank():
		return

	var bank := _staged_bank
	_staged_bank = null
	_mount_started = true
	_staged_finalized = false
	_bank_instance = bank

	if interior_anchor:
		interior_anchor.add_child(bank)
	else:
		add_child(bank)

	# Attach Batch 0 immediately (South Entrance, Biometric Terminal, MainHall shell, ExteriorGuard)
	_attach_next_mount_batch()

	# Only restore player camera if Aarav is actually active on foot (do not steal vehicle chase camera).
	if _player and is_instance_valid(_player) and _player.visible and _player.control_enabled:
		var player_cam := _player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
		if player_cam:
			player_cam.make_current()


func _attach_next_mount_batch() -> void:
	if _pending_mount_batches.is_empty():
		if _mount_started:
			_finalize_staged_mount()
			_is_mounted = true
		return
	var batch: Array = _pending_mount_batches.pop_front()
	var dist := _player.global_position.distance_to(get_entrance_world_pos()) if (_player and is_instance_valid(_player)) else 0.0
	var keep_occluded := _should_keep_wings_occluded(dist)
	var inv_scale := 1.0 / maxf(scale.x, 0.01)
	for pair in batch:
		var target_parent: Node = pair[0]
		var child_node: Node = pair[1]
		if not is_instance_valid(target_parent) or not is_instance_valid(child_node):
			continue
		if not keep_occluded and child_node is Node3D and child_node in _occluded_wing_nodes:
			(child_node as Node3D).visible = true
		if child_node.name in ["ExteriorGuard", "InsideGuard", "Guard"] and child_node is CharacterBody3D:
			var g := child_node as CharacterBody3D
			g.scale = Vector3.ONE * inv_scale
			g.velocity = Vector3.ZERO
			if g.name == "ExteriorGuard":
				g.position = Vector3(3.8, 0.05, 22.6)
			elif g.name == "InsideGuard":
				g.position = Vector3(-0.8, 0.05, 14.2)
				g.rotation = Vector3(0.0, PI, 0.0)
		target_parent.add_child(child_node)

	_refresh_entrance_trigger_refs()
	if _pending_mount_batches.is_empty():
		_finalize_staged_mount()
		_is_mounted = true


func _refresh_entrance_trigger_refs() -> void:
	if not _bank_instance or not is_instance_valid(_bank_instance):
		return
	for node_name in ["ExteriorCheckpointTrigger", "EntranceGuardTrigger"]:
		var trig := _bank_instance.get_node_or_null(node_name)
		if trig and trig.has_method("resolve_scene_references"):
			trig.resolve_scene_references()
		elif trig and trig.has_method("_resolve_scene_refs"):
			trig._resolve_scene_refs()


func _finalize_staged_mount() -> void:
	if _staged_finalized or not _bank_instance or not is_instance_valid(_bank_instance):
		return
	_staged_finalized = true
	_refresh_entrance_trigger_refs()
	for node_name in ["ZeroFirstContact", "TerminalInteractable", "GuardManager", "MissionController"]:
		var ctrl := _bank_instance.get_node_or_null(node_name)
		if ctrl and ctrl.has_method("resolve_scene_references"):
			ctrl.resolve_scene_references()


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
