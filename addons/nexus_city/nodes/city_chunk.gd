# city_chunk.gd
# Node3D container representing a single 80m x 80m streaming chunk in NEXUS CITY.
# Manages the procedural geometry, colliders, and lifecycle for its coordinate block.
class_name CityChunk
extends Node3D

@export var chunk_coords: Vector2i = Vector2i.ZERO
var config: CityConfig
var is_generated: bool = false
var generation_time_ms: float = 0.0
var stats: Dictionary = {}

func setup(coords: Vector2i, p_config: CityConfig) -> void:
	chunk_coords = coords
	config = p_config
	name = "Chunk_%d_%d" % [coords.x, coords.y]

func generate() -> Dictionary:
	if is_generated:
		return stats
	
	var t0: int = Time.get_ticks_usec()
	
	# Generate road network (roadways, curbs, crosswalks, colliders)
	var road_stats := RoadNetwork.build_chunk_roads(chunk_coords, config, self)
	
	# Generate building blocks, plazas, and parks (with landmark exclusion)
	var block_stats := BuildingGenerator.build_chunk_blocks(chunk_coords, config, self)
	
	var t1: int = Time.get_ticks_usec()
	generation_time_ms = float(t1 - t0) / 1000.0
	is_generated = true
	
	stats = {
		"coords": chunk_coords,
		"generation_time_ms": generation_time_ms,
		"road_cells": road_stats.get("road_cells", 0),
		"blocks_built": block_stats.get("blocks_built", 0),
		"landmark_cells_skipped": block_stats.get("landmark_cells_skipped", 0),
		"total_meshes": road_stats.get("meshes_created", 0) + block_stats.get("meshes_created", 0),
		"total_colliders": road_stats.get("colliders_created", 0) + block_stats.get("colliders_created", 0)
	}
	
	return stats

func get_active_colliders_count() -> int:
	var count: int = 0
	for child in get_children():
		if child is StaticBody3D:
			count += child.get_child_count()
	return count

func unload() -> void:
	is_generated = false
	for child in get_children():
		child.free()
	queue_free()

func clear() -> void:
	is_generated = false
	for child in get_children():
		child.free()
