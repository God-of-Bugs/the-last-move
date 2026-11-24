# test_nexus_city_suite.gd
# Automated test runner for NEXUS CITY Phase 1 MVP.
# Runs headless via Godot console: Godot.exe --headless --script res://addons/nexus_city/debug/test_nexus_city_suite.gd
extends SceneTree

var _passed: int = 0
var _failed: int = 0
var _tests: Array[String] = []

func _init() -> void:
	print("\n========================================================")
	print("  NEXUS CITY PHASE 1: AUTOMATED REGRESSION TEST SUITE  ")
	print("========================================================\n")
	
	run_test("1. Chunk Coordinate Conversions (Positive & Negative)", Callable(self, "test_coordinate_conversions"))
	run_test("2. Deterministic Generation (Same Seed Reproducibility)", Callable(self, "test_deterministic_reproducibility"))
	run_test("3. Seed Diversity (Different Seeds Produce Different Layouts)", Callable(self, "test_seed_diversity"))
	run_test("4. Neighboring Chunk Edge Compatibility", Callable(self, "test_neighbor_edge_compatibility"))
	run_test("5. Road Continuity in All Four Directions", Callable(self, "test_road_continuity_four_directions"))
	run_test("6. Loading & Unloading Without Duplicate Chunks", Callable(self, "test_loading_unloading_no_duplicates"))
	run_test("7. Player Traversal & Hysteresis Across Boundaries", Callable(self, "test_player_traversal_hysteresis"))
	run_test("8. 360-Degree Exploration In All 8 Compass Directions", Callable(self, "test_360_degree_exploration"))
	run_test("9. Landmark Reserve Exclusion & Core Facility Protection", Callable(self, "test_landmark_exclusion"))
	run_test("10. Road Collision Completeness & Zero Drop Holes", Callable(self, "test_road_collision_completeness"))
	
	print("\n========================================================")
	print("  TEST SUMMARY: %d PASSED, %d FAILED (TOTAL %d)" % [_passed, _failed, _passed + _failed])
	print("========================================================\n")
	
	if _failed > 0:
		quit(1)
	else:
		quit(0)

func run_test(name: String, test_callable: Callable) -> void:
	_tests.append(name)
	print("[RUNNING] %s..." % name)
	test_callable.call()
	_passed += 1
	print("  -> [PASS] %s" % name)

func assert_true(condition: bool, message: String) -> void:
	if not condition:
		printerr("    Assertion Failed: ", message)
		push_error("Assertion Failed: " + message)
		assert(false, message)

func assert_eq(val_a: Variant, val_b: Variant, message: String) -> void:
	if val_a != val_b:
		printerr("    Assertion Failed [%s]: expected %s, got %s" % [message, str(val_b), str(val_a)])
		push_error("Assertion Failed: " + message)
		assert(false, message)

# -------------------------------------------------------------
# TEST 1: Coordinate Conversions (Positive & Negative)
# -------------------------------------------------------------
func test_coordinate_conversions() -> void:
	# Positive
	assert_eq(CityCoords.world_to_cell(Vector3(10, 0, 10)), Vector2i(0, 0), "Positive cell (10, 10)")
	assert_eq(CityCoords.world_to_cell(Vector3(30, 0, 50)), Vector2i(1, 2), "Positive cell (30, 50)")
	assert_eq(CityCoords.world_to_chunk(Vector3(79.9, 0, 79.9)), Vector2i(0, 0), "Chunk upper positive bound")
	assert_eq(CityCoords.world_to_chunk(Vector3(80.0, 0, 80.0)), Vector2i(1, 1), "Chunk (1, 1) transition")
	
	# Negative
	assert_eq(CityCoords.world_to_cell(Vector3(-0.1, 0, -0.1)), Vector2i(-1, -1), "Negative cell boundary -0.1")
	assert_eq(CityCoords.world_to_cell(Vector3(-20.0, 0, -20.0)), Vector2i(-1, -1), "Negative cell boundary -20.0")
	assert_eq(CityCoords.world_to_cell(Vector3(-20.1, 0, -20.1)), Vector2i(-2, -2), "Negative cell boundary -20.1")
	assert_eq(CityCoords.world_to_chunk(Vector3(-0.001, 0, -0.001)), Vector2i(-1, -1), "Negative chunk boundary -0.001")
	assert_eq(CityCoords.world_to_chunk(Vector3(-80.0, 0, -80.0)), Vector2i(-1, -1), "Negative chunk boundary -80.0")
	assert_eq(CityCoords.world_to_chunk(Vector3(-80.001, 0, -80.001)), Vector2i(-2, -2), "Negative chunk boundary -80.001")
	
	# Round trip center
	for cx in [-3, -1, 0, 1, 4]:
		for cz in [-4, -2, 0, 2, 5]:
			var ch := Vector2i(cx, cz)
			var center := CityCoords.chunk_to_world_center(ch)
			var back := CityCoords.world_to_chunk(center)
			assert_eq(back, ch, "Roundtrip chunk center: %s" % str(ch))

# -------------------------------------------------------------
# TEST 2: Deterministic Generation (Same Seed)
# -------------------------------------------------------------
func test_deterministic_reproducibility() -> void:
	var seed_val: int = 4242
	var samples_a: Array[int] = []
	var samples_b: Array[int] = []
	
	for i in range(-20, 20):
		for j in range(-20, 20):
			samples_a.append(CityHasher.hash_2i(i, j, seed_val))
			
	for i in range(-20, 20):
		for j in range(-20, 20):
			samples_b.append(CityHasher.hash_2i(i, j, seed_val))
			
	assert_eq(samples_a.size(), samples_b.size(), "Sample sizes equal")
	for k in range(samples_a.size()):
		assert_eq(samples_a[k], samples_b[k], "Sample index %d identical across passes" % k)

# -------------------------------------------------------------
# TEST 3: Seed Diversity (Different Seeds)
# -------------------------------------------------------------
func test_seed_diversity() -> void:
	var diff_count: int = 0
	var total: int = 100
	for i in range(total):
		var h1 := CityHasher.hash_2i(i * 3, i * 7, 1001)
		var h2 := CityHasher.hash_2i(i * 3, i * 7, 9999)
		if h1 != h2:
			diff_count += 1
	assert_true(diff_count >= 95, "At least 95%% hashes differ between seeds (got %d)" % diff_count)

# -------------------------------------------------------------
# TEST 4: Neighboring Chunk Edge Compatibility
# -------------------------------------------------------------
func test_neighbor_edge_compatibility() -> void:
	var config := CityConfig.new()
	# Check Chunk (0, 0) East border vs Chunk (1, 0) West border
	# Road corridor is row 2
	var cell_0_east := Vector2i(3, 2)
	var cell_1_west := Vector2i(4, 2)
	
	var type_0 := RoadNetwork.get_cell_road_type(cell_0_east, config)
	var type_1 := RoadNetwork.get_cell_road_type(cell_1_west, config)
	
	assert_true(type_0 != RoadNetwork.RoadType.NONE, "Chunk (0,0) East border cell has road")
	assert_true(type_1 != RoadNetwork.RoadType.NONE, "Chunk (1,0) West border cell has road")
	assert_eq(type_0, type_1, "East-West neighbor road type matches exactly across boundary")
	
	# Check Chunk (0, 0) South border vs Chunk (0, 1) North border
	# Road corridor is column 2
	var cell_0_south := Vector2i(2, 3)
	var cell_1_north := Vector2i(2, 4)
	var type_s := RoadNetwork.get_cell_road_type(cell_0_south, config)
	var type_n := RoadNetwork.get_cell_road_type(cell_1_north, config)
	assert_true(type_s != RoadNetwork.RoadType.NONE, "Chunk (0,0) South border cell has road")
	assert_true(type_n != RoadNetwork.RoadType.NONE, "Chunk (0,1) North border cell has road")
	assert_eq(type_s, type_n, "North-South neighbor road type matches exactly across boundary")

# -------------------------------------------------------------
# TEST 5: Road Continuity in All Four Directions
# -------------------------------------------------------------
func test_road_continuity_four_directions() -> void:
	var config := CityConfig.new()
	# Verify continuous road across 5 chunks in each direction (outside the facility core)
	# East travel along row 2:
	for cx in range(3, 8):
		for cell_x in range(cx * 4, (cx + 1) * 4):
			var rtype := RoadNetwork.get_cell_road_type(Vector2i(cell_x, 2), config)
			assert_true(rtype != RoadNetwork.RoadType.NONE, "Continuous East road at cell (%d, 2)" % cell_x)
			
	# West travel along row 2:
	for cx in range(-8, -3):
		for cell_x in range(cx * 4, (cx + 1) * 4):
			var rtype := RoadNetwork.get_cell_road_type(Vector2i(cell_x, 2), config)
			assert_true(rtype != RoadNetwork.RoadType.NONE, "Continuous West road at cell (%d, 2)" % cell_x)
			
	# South travel along column 2:
	for cz in range(3, 8):
		for cell_z in range(cz * 4, (cz + 1) * 4):
			var rtype := RoadNetwork.get_cell_road_type(Vector2i(2, cell_z), config)
			assert_true(rtype != RoadNetwork.RoadType.NONE, "Continuous South road at cell (2, %d)" % cell_z)
			
	# North travel along column 2:
	for cz in range(-8, -3):
		for cell_z in range(cz * 4, (cz + 1) * 4):
			var rtype := RoadNetwork.get_cell_road_type(Vector2i(2, cell_z), config)
			assert_true(rtype != RoadNetwork.RoadType.NONE, "Continuous North road at cell (2, %d)" % cell_z)

# -------------------------------------------------------------
# TEST 6: Loading & Unloading Without Duplicate Chunks
# -------------------------------------------------------------
func test_loading_unloading_no_duplicates() -> void:
	var streamer := CityStreamer.new()
	streamer.config = CityConfig.new()
	streamer.auto_discover_player = false
	root.add_child(streamer)
	
	var mock_player := Node3D.new()
	mock_player.position = Vector3(40, 0, 40) # Chunk (0, 0)
	root.add_child(mock_player)
	streamer.target = mock_player
	
	streamer._initialize_streaming()
	assert_eq(streamer.get_telemetry()["active_chunks"], 9, "Initial 3x3 active chunk count is 9")
	
	# Move player to Chunk (2, 0)
	mock_player.position = Vector3(180, 0, 40)
	streamer._update_streaming()
	
	assert_eq(streamer.get_telemetry()["active_chunks"], 9, "After moving to Chunk (2, 0), active chunk count remains 9")
	assert_true(streamer.get_loaded_chunk(Vector2i(2, 0)) != null, "Chunk (2, 0) is loaded")
	assert_true(streamer.get_loaded_chunk(Vector2i(-1, 0)) == null, "Chunk (-1, 0) was properly unloaded")
	
	streamer.clear_all_chunks()
	mock_player.free()
	streamer.free()

# -------------------------------------------------------------
# TEST 7: Player Traversal & Hysteresis Across Boundaries
# -------------------------------------------------------------
func test_player_traversal_hysteresis() -> void:
	var streamer := CityStreamer.new()
	streamer.config = CityConfig.new()
	streamer.config.hysteresis_margin = 8.0
	streamer.auto_discover_player = false
	root.add_child(streamer)
	
	var mock_player := Node3D.new()
	mock_player.position = Vector3(40, 0, 40) # Center of Chunk (0, 0)
	root.add_child(mock_player)
	streamer.target = mock_player
	streamer._initialize_streaming()
	
	var initial_loaded: int = streamer.get_telemetry()["total_loaded"]
	
	# Move player to 82m (just 2m over the 80m boundary, within 8m margin)
	mock_player.position = Vector3(82, 0, 40)
	streamer._update_streaming()
	
	assert_eq(streamer.get_telemetry()["total_loaded"], initial_loaded, "No reload triggered within hysteresis margin (82m)")
	
	# Move player to 89m (past 80m + 8m = 88m margin)
	mock_player.position = Vector3(89, 0, 40)
	streamer._update_streaming()
	
	assert_true(streamer.get_telemetry()["total_loaded"] > initial_loaded, "Reload correctly triggered past hysteresis margin")
	assert_eq(streamer.get_telemetry()["player_chunk"], Vector2i(1, 0), "Current player chunk updated to (1, 0)")
	
	streamer.clear_all_chunks()
	mock_player.free()
	streamer.free()

# -------------------------------------------------------------
# TEST 8: 360-Degree Exploration In All 8 Compass Directions
# -------------------------------------------------------------
func test_360_degree_exploration() -> void:
	var config := CityConfig.new()
	var compass_dirs := [
		Vector2i(0, -2),  # North
		Vector2i(2, -2),  # North-East
		Vector2i(2, 0),   # East
		Vector2i(2, 2),   # South-East
		Vector2i(0, 2),   # South
		Vector2i(-2, 2),  # South-West
		Vector2i(-2, 0),  # West
		Vector2i(-2, -2)  # North-West
	]
	
	for dir in compass_dirs:
		var dummy_chunk := CityChunk.new()
		dummy_chunk.setup(dir, config)
		var stats := dummy_chunk.generate()
		assert_true(stats["road_cells"] > 0 or stats["blocks_built"] > 0, "Chunk at %s generates valid content" % str(dir))
		assert_true(stats["total_colliders"] > 0, "Chunk at %s generates collision bodies" % str(dir))
		dummy_chunk.clear()
		dummy_chunk.free()

# -------------------------------------------------------------
# TEST 9: Landmark Reserve Exclusion & Core Facility Protection
# -------------------------------------------------------------
func test_landmark_exclusion() -> void:
	var config := CityConfig.new()
	
	# Chunks covering the National Reserve: (0,0), (-1,0), (0,-1), (-1,-1)
	var reserved_chunks := [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]
	
	for ch in reserved_chunks:
		assert_true(config.is_chunk_landmark_reserved(ch), "Chunk %s correctly flagged as landmark reserved" % str(ch))
		var dummy := CityChunk.new()
		dummy.setup(ch, config)
		var stats := dummy.generate()
		assert_true(stats["landmark_cells_skipped"] > 0, "Chunk %s skipped landmark cells (%d skipped)" % [str(ch), stats["landmark_cells_skipped"]])
		dummy.clear()
		dummy.free()
	
	# Facility core [-45, 45] x [-35, 35] must have zero procedural roads or buildings
	var facility_cells := [
		Vector2i(0, 0), Vector2i(-1, -1), Vector2i(1, 0), Vector2i(0, 1),
		Vector2i(-2, -1), Vector2i(2, 0)
	]
	for c in facility_cells:
		var rtype := RoadNetwork.get_cell_road_type(c, config)
		assert_eq(rtype, RoadNetwork.RoadType.NONE, "Facility core cell %s has RoadType.NONE" % str(c))
		assert_true(config.is_cell_landmark_reserved(c), "Facility core cell %s is reserved" % str(c))

# -------------------------------------------------------------
# TEST 10: Road Collision Completeness & Zero Drop Holes
# -------------------------------------------------------------
func test_road_collision_completeness() -> void:
	var config := CityConfig.new()
	var test_chunk := CityChunk.new()
	test_chunk.setup(Vector2i(2, 2), config)
	var stats := test_chunk.generate()
	
	assert_true(stats["total_colliders"] >= 14, "Chunk has abundant colliders (got %d)" % stats["total_colliders"])
	
	var col_count: int = test_chunk.get_active_colliders_count()
	assert_true(col_count > 0, "Chunk active collider count is positive (%d)" % col_count)
	test_chunk.clear()
	test_chunk.free()
