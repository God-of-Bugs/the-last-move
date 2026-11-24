# city_config.gd
# Configuration resource for NEXUS CITY procedural streaming and layout parameters.
class_name CityConfig
extends Resource

@export var world_seed: int = 1337
@export var cell_size: float = 20.0
@export var chunk_cells: int = 4
@export var streaming_radius: int = 1 # 1 = 3x3 chunks (9 total chunks)
@export var hysteresis_margin: float = 8.0

# Landmark Reserve (The National Reserve facility is centered at 0, 0 with bounds [-45, 45] x [-35, 35])
# The reserved safety envelope protects [-80, +80] in X and Z from procedural obstruction.
@export var landmark_reserved_min: Vector3 = Vector3(-80.0, -10.0, -80.0)
@export var landmark_reserved_max: Vector3 = Vector3(80.0, 50.0, 80.0)

# Road Dimensions
@export var local_road_width: float = 12.0 # 2 lanes (6m each)
@export var avenue_road_width: float = 18.0 # 4 lanes (4.5m each)
@export var sidewalk_width: float = 2.5
@export var curb_height: float = 0.15 # Step height matches player step_height capability (0.25m max)

# Calculated Properties
var chunk_size: float:
	get:
		return float(chunk_cells) * cell_size

var landmark_aabb: AABB:
	get:
		return AABB(landmark_reserved_min, landmark_reserved_max - landmark_reserved_min)

## Returns true if a chunk's bounds intersect the National Reserve landmark area.
func is_chunk_landmark_reserved(chunk: Vector2i) -> bool:
	var chunk_origin := CityCoords.chunk_to_world_origin(chunk, chunk_size)
	var chunk_aabb := AABB(chunk_origin, Vector3(chunk_size, 50.0, chunk_size))
	return landmark_aabb.intersects(chunk_aabb)

## Returns true if a specific cell intersects the landmark reservation.
func is_cell_landmark_reserved(cell: Vector2i) -> bool:
	var cell_min := CityCoords.cell_to_world_min(cell, cell_size)
	var cell_aabb := AABB(cell_min, Vector3(cell_size, 50.0, cell_size))
	return landmark_aabb.intersects(cell_aabb)

## Returns true if an arbitrary AABB overlaps the landmark protected area.
func is_box_landmark_reserved(box: AABB) -> bool:
	return landmark_aabb.intersects(box)
