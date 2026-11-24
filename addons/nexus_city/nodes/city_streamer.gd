# city_streamer.gd
# Player-centered procedural chunk streaming manager for NEXUS CITY.
# Dynamically pages a 3x3 chunk grid (240m x 240m) around the player with hysteresis boundary smoothing.
class_name CityStreamer
extends Node3D

signal chunk_loaded(chunk_coords: Vector2i)
signal chunk_unloaded(chunk_coords: Vector2i)
signal player_chunk_changed(old_chunk: Vector2i, new_chunk: Vector2i)

@export var config: CityConfig
@export var target: Node3D = null
@export var auto_discover_player: bool = true

# Streaming State
var _loaded_chunks: Dictionary = {} # Vector2i -> CityChunk
var _current_player_chunk: Vector2i = Vector2i(999999, 999999)
var _is_initialized: bool = false
var _total_loaded_count: int = 0
var _total_unloaded_count: int = 0
var _last_gen_times: Array[float] = []

func _ready() -> void:
	if not config:
		config = CityConfig.new()
	
	if auto_discover_player and not target:
		_find_player()
	
	if target:
		_initialize_streaming()

func _process(_delta: float) -> void:
	if not target and auto_discover_player:
		_find_player()
		if target and not _is_initialized:
			_initialize_streaming()
	
	if target:
		_update_streaming()

func _find_player() -> void:
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node is Node3D:
		target = player_node

func _get_target_pos() -> Vector3:
	if not target:
		return Vector3.ZERO
	return target.global_position if target.is_inside_tree() else target.position

func _initialize_streaming() -> void:
	if not target:
		return
	
	var p_pos := _get_target_pos()
	var initial_chunk := CityCoords.world_to_chunk(p_pos, config.chunk_size)
	_current_player_chunk = initial_chunk
	_is_initialized = true
	
	_load_ring(initial_chunk)

func _update_streaming() -> void:
	if not target or not _is_initialized:
		return
	
	var p_pos := _get_target_pos()
	var half_size: float = config.chunk_size * 0.5
	var center := CityCoords.chunk_to_world_center(_current_player_chunk, config.chunk_size)
	var margin: float = config.hysteresis_margin # e.g. 8.0m deadband
	
	var new_chunk_x: int = _current_player_chunk.x
	var new_chunk_y: int = _current_player_chunk.y
	
	# X-axis hysteresis check
	if p_pos.x > center.x + half_size + margin:
		new_chunk_x = int(floorf(p_pos.x / config.chunk_size))
	elif p_pos.x < center.x - half_size - margin:
		new_chunk_x = int(floorf(p_pos.x / config.chunk_size))
	
	# Z-axis hysteresis check
	if p_pos.z > center.z + half_size + margin:
		new_chunk_y = int(floorf(p_pos.z / config.chunk_size))
	elif p_pos.z < center.z - half_size - margin:
		new_chunk_y = int(floorf(p_pos.z / config.chunk_size))
	
	var candidate_chunk := Vector2i(new_chunk_x, new_chunk_y)
	if candidate_chunk != _current_player_chunk:
		var old_chunk := _current_player_chunk
		_current_player_chunk = candidate_chunk
		player_chunk_changed.emit(old_chunk, candidate_chunk)
		_load_ring(candidate_chunk)

func _load_ring(center_chunk: Vector2i) -> void:
	var r: int = config.streaming_radius # 1 = 3x3 chunks
	var required_chunks: Dictionary = {}
	
	# Determine the (2r+1) x (2r+1) chunk set around center
	for cz in range(center_chunk.y - r, center_chunk.y + r + 1):
		for cx in range(center_chunk.x - r, center_chunk.x + r + 1):
			var coords := Vector2i(cx, cz)
			required_chunks[coords] = true
	
	# 1. Unload chunks outside the active set
	var to_unload: Array[Vector2i] = []
	for coords in _loaded_chunks.keys():
		if not required_chunks.has(coords):
			to_unload.append(coords)
	
	for coords in to_unload:
		var chunk_node: CityChunk = _loaded_chunks[coords]
		_loaded_chunks.erase(coords)
		chunk_unloaded.emit(coords)
		chunk_node.unload()
		_total_unloaded_count += 1
	
	# 2. Load missing chunks in the active set
	for coords in required_chunks.keys():
		if not _loaded_chunks.has(coords):
			_load_chunk(coords)

func _load_chunk(coords: Vector2i) -> void:
	var chunk := CityChunk.new()
	chunk.setup(coords, config)
	add_child(chunk)
	
	var stats := chunk.generate()
	_loaded_chunks[coords] = chunk
	_total_loaded_count += 1
	
	var gen_time: float = stats.get("generation_time_ms", 0.0)
	_last_gen_times.append(gen_time)
	if _last_gen_times.size() > 20:
		_last_gen_times.pop_front()
	
	chunk_loaded.emit(coords)

## Force immediate evaluation of player position and streaming
func force_update_streaming() -> void:
	if target:
		_initialize_streaming()

## Returns runtime diagnostic metrics
func get_telemetry() -> Dictionary:
	var colliders_total: int = 0
	for chunk in _loaded_chunks.values():
		colliders_total += chunk.get_active_colliders_count()
	
	var avg_gen_time: float = 0.0
	if _last_gen_times.size() > 0:
		var sum: float = 0.0
		for t in _last_gen_times:
			sum += t
		avg_gen_time = sum / float(_last_gen_times.size())
	
	return {
		"active_chunks": _loaded_chunks.size(),
		"player_chunk": _current_player_chunk,
		"player_pos": _get_target_pos(),
		"total_loaded": _total_loaded_count,
		"total_unloaded": _total_unloaded_count,
		"active_colliders": colliders_total,
		"avg_gen_time_ms": avg_gen_time,
		"loaded_coords": _loaded_chunks.keys()
	}

func get_loaded_chunk(coords: Vector2i) -> CityChunk:
	return _loaded_chunks.get(coords, null)

func clear_all_chunks() -> void:
	for coords in _loaded_chunks.keys():
		var chunk_node: CityChunk = _loaded_chunks[coords]
		if is_instance_valid(chunk_node):
			chunk_node.free()
	_loaded_chunks.clear()
