# building_generator.gd
# Procedural building block and green space generator for NEXUS CITY.
# Builds distinct modular architectural families with full 360-degree facade detailing:
# 1. Commercial Towers (curtain-wall glass, double-height lobbies, setbacks, antennas, aviation beacons)
# 2. Mid-Rise Indian Residential Apartments (balconies, iron railings, AC compressor units, chhajjas, Sintex tanks)
# 3. Mixed-Use Street-Facing Bazaars (bilingual storefronts, roll-down shutters, awnings, upper flats)
# 4. Corporate Office Blocks (granite plinths, sandstone facades, vertical ribbon windows)
# 5. Civic Parks & Public Plazas (boundary walls, iron railings, walking paths, benches, shade trees, kiosks)
# Strictly respects the National Reserve landmark exclusion zone.
class_name BuildingGenerator
extends RefCounted

enum LotType {
	COMMERCIAL_TOWER = 0,
	RESIDENTIAL_APARTMENTS = 1,
	MIXED_USE_BAZAAR = 2,
	CORPORATE_OFFICE = 3,
	CIVIC_PARK = 4,
	CIVIC_PLAZA = 5
}

## Builds procedural structures for all non-road cells in a chunk.
static func build_chunk_blocks(chunk: Vector2i, config: CityConfig, parent_node: Node3D) -> Dictionary:
	var sts: Dictionary = {
		"granite": SurfaceTool.new(),
		"sandstone": SurfaceTool.new(),
		"plaster_cream": SurfaceTool.new(),
		"plaster_terra": SurfaceTool.new(),
		"plaster_ochre": SurfaceTool.new(),
		"plaster_teal": SurfaceTool.new(),
		"glass_dark": SurfaceTool.new(),
		"win_warm": SurfaceTool.new(),
		"win_cool": SurfaceTool.new(),
		"metal": SurfaceTool.new(),
		"grill": SurfaceTool.new(),
		"shutter": SurfaceTool.new(),
		"ac": SurfaceTool.new(),
		"tank": SurfaceTool.new(),
		"sign_warm": SurfaceTool.new(),
		"sign_cyan": SurfaceTool.new(),
		"sign_red": SurfaceTool.new(),
		"awning": SurfaceTool.new(),
		"beacon": SurfaceTool.new(),
		"grass": SurfaceTool.new(),
		"paver": SurfaceTool.new(),
		"foliage": SurfaceTool.new(),
		"bark": SurfaceTool.new(),
		"lamp": SurfaceTool.new()
	}
	
	for st in sts.values():
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	
	var static_body := StaticBody3D.new()
	static_body.name = "BuildingColliders"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	
	var cell_range := CityCoords.chunk_to_cell_range(chunk, config.chunk_cells)
	var cell_min: Vector2i = cell_range["min"]
	var cell_max: Vector2i = cell_range["max"]
	
	var blocks_built: int = 0
	var landmark_cells_skipped: int = 0
	
	for cz in range(cell_min.y, cell_max.y + 1):
		for cx in range(cell_min.x, cell_max.x + 1):
			var cell := Vector2i(cx, cz)
			
			if RoadNetwork.get_cell_road_type(cell, config) != RoadNetwork.RoadType.NONE:
				continue
			
			if config.is_cell_landmark_reserved(cell):
				landmark_cells_skipped += 1
				continue
			
			var cell_hash: int = CityHasher.hash_2i(cell.x, cell.y, config.world_seed)
			var lot_roll: int = cell_hash % 100
			var cell_world_min := CityCoords.cell_to_world_min(cell, config.cell_size)
			
			if lot_roll < 26:
				_build_commercial_tower(cell_world_min, config, cell_hash, sts, static_body)
				blocks_built += 1
			elif lot_roll < 56:
				_build_residential_apartments(cell_world_min, config, cell_hash, sts, static_body)
				blocks_built += 1
			elif lot_roll < 76:
				_build_mixed_use_bazaar(cell_world_min, config, cell_hash, sts, static_body)
				blocks_built += 1
			elif lot_roll < 88:
				_build_corporate_office(cell_world_min, config, cell_hash, sts, static_body)
				blocks_built += 1
			elif lot_roll < 95:
				_build_civic_park(cell_world_min, config, cell_hash, sts, static_body, parent_node)
				blocks_built += 1
			else:
				_build_civic_plaza(cell_world_min, config, cell_hash, sts, static_body, parent_node)
				blocks_built += 1
	
	var mesh_count: int = 0
	mesh_count += _commit(sts["granite"], "BldGranite", "dark_granite", parent_node)
	mesh_count += _commit(sts["sandstone"], "BldSandstone", "sandstone", parent_node)
	mesh_count += _commit(sts["plaster_cream"], "BldPlasterCream", "plaster_cream", parent_node)
	mesh_count += _commit(sts["plaster_terra"], "BldPlasterTerra", "plaster_terracotta", parent_node)
	mesh_count += _commit(sts["plaster_ochre"], "BldPlasterOchre", "plaster_ochre", parent_node)
	mesh_count += _commit(sts["plaster_teal"], "BldPlasterTeal", "plaster_teal", parent_node)
	mesh_count += _commit(sts["glass_dark"], "BldGlassDark", "commercial_glass", parent_node)
	mesh_count += _commit(sts["win_warm"], "BldWindowsWarm", "window_warm_lit", parent_node)
	mesh_count += _commit(sts["win_cool"], "BldWindowsCool", "window_cool_lit", parent_node)
	mesh_count += _commit(sts["metal"], "BldMetalTrim", "metal_steel", parent_node)
	mesh_count += _commit(sts["grill"], "BldBalconyGrills", "metal_black_grill", parent_node)
	mesh_count += _commit(sts["shutter"], "BldShutters", "metal_shutter", parent_node)
	mesh_count += _commit(sts["ac"], "BldACUnits", "ac_unit_white", parent_node)
	mesh_count += _commit(sts["tank"], "BldWaterTanks", "rooftop_tank_black", parent_node)
	mesh_count += _commit(sts["sign_warm"], "BldSignsWarm", "shop_sign_warm", parent_node)
	mesh_count += _commit(sts["sign_cyan"], "BldSignsCyan", "shop_sign_cyan", parent_node)
	mesh_count += _commit(sts["sign_red"], "BldSignsRed", "shop_sign_red", parent_node)
	mesh_count += _commit(sts["awning"], "BldAwnings", "shop_awning_striped", parent_node)
	mesh_count += _commit(sts["beacon"], "BldAviationBeacons", "aviation_beacon", parent_node)
	mesh_count += _commit(sts["grass"], "ParkGrass", "park_grass", parent_node)
	mesh_count += _commit(sts["paver"], "ParkPavers", "sidewalk_paver", parent_node)
	mesh_count += _commit(sts["foliage"], "ParkFoliage", "foliage_green", parent_node)
	mesh_count += _commit(sts["bark"], "ParkBark", "tree_bark", parent_node)
	mesh_count += _commit(sts["lamp"], "ParkLamps", "amber_lamp", parent_node)
	
	if static_body.get_child_count() > 0:
		parent_node.add_child(static_body)
	
	return {
		"blocks_built": blocks_built,
		"landmark_cells_skipped": landmark_cells_skipped,
		"meshes_created": mesh_count,
		"colliders_created": static_body.get_child_count()
	}

static func _commit(st: SurfaceTool, node_name: String, mat_name: String, parent_node: Node3D) -> int:
	var m := st.commit()
	if m and m.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = m
		mi.material_override = CityMaterials.get_material(mat_name)
		parent_node.add_child(mi)
		return 1
	return 0

# -------------------------------------------------------------
# 1. COMMERCIAL TOWERS (HIGH-RISE)
# -------------------------------------------------------------
static func _build_commercial_tower(
	cell_min: Vector3,
	config: CityConfig,
	h: int,
	sts: Dictionary,
	static_body: StaticBody3D
) -> void:
	var cs: float = config.cell_size
	var setback: float = 1.2
	var size_x: float = cs - setback * 2.0
	var size_z: float = cs - setback * 2.0
	var height: float = 46.0 + float(h % 26) # 46m to 72m
	var center_xz := cell_min + Vector3(cs * 0.5, 0.0, cs * 0.5)
	
	# Solid core box collider
	RoadNetwork._add_box_collider(static_body, center_xz + Vector3(0.0, height * 0.5, 0.0), Vector3(size_x, height, size_z))
	
	# Ground Floor Double-Height Lobby (6.0m)
	var lobby_h: float = 6.0
	RoadNetwork._add_box_mesh(sts["glass_dark"], center_xz + Vector3(0.0, lobby_h * 0.5, 0.0), Vector3(size_x - 0.6, lobby_h, size_z - 0.6))
	
	# Corner Granite Colonnade Pilotis
	var col_w: float = 1.0
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(-size_x * 0.5 + col_w * 0.5, lobby_h * 0.5, -size_z * 0.5 + col_w * 0.5), Vector3(col_w, lobby_h, col_w))
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(size_x * 0.5 - col_w * 0.5, lobby_h * 0.5, -size_z * 0.5 + col_w * 0.5), Vector3(col_w, lobby_h, col_w))
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(-size_x * 0.5 + col_w * 0.5, lobby_h * 0.5, size_z * 0.5 - col_w * 0.5), Vector3(col_w, lobby_h, col_w))
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(size_x * 0.5 - col_w * 0.5, lobby_h * 0.5, size_z * 0.5 - col_w * 0.5), Vector3(col_w, lobby_h, col_w))
	
	# Cantilevered Entrance Canopies on South and East
	RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(0.0, 4.2, size_z * 0.5 + 1.2), Vector3(5.5, 0.25, 2.6))
	RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(size_x * 0.5 + 1.2, 4.2, 0.0), Vector3(2.6, 0.25, 5.5))
	
	# Illuminated interior lobby floor
	RoadNetwork._add_box_mesh(sts["win_warm"], center_xz + Vector3(0.0, 0.05, 0.0), Vector3(size_x - 1.2, 0.1, size_z - 1.2))
	
	# Main Tower Body Glass & Grid
	var tower_base_y: float = lobby_h
	var tower_body_h: float = height - lobby_h
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(0.0, tower_base_y + tower_body_h * 0.5, 0.0), Vector3(size_x, tower_body_h, size_z))
	
	# Storey Facade with rhythmic window ribbons
	var floor_h: float = 3.2
	var num_floors: int = int(tower_body_h / floor_h)
	for f in range(num_floors):
		var fy: float = tower_base_y + float(f) * floor_h + floor_h * 0.5
		# Horizontal spandrel band (granite)
		RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(0.0, fy - floor_h * 0.4, 0.0), Vector3(size_x + 0.15, 0.6, size_z + 0.15))
		
		# Windows grid on all 4 facades
		var is_lit_s: bool = ((h + f * 7) % 5 < 3)
		var is_lit_e: bool = ((h + f * 3) % 5 < 3)
		var win_st_s: SurfaceTool = sts["win_cool"] if is_lit_s else sts["glass_dark"]
		var win_st_e: SurfaceTool = sts["win_cool"] if is_lit_e else sts["glass_dark"]
		
		# South & North window strips
		RoadNetwork._add_box_mesh(win_st_s, center_xz + Vector3(0.0, fy + 0.2, size_z * 0.5 + 0.08), Vector3(size_x - 2.0, 1.8, 0.12))
		RoadNetwork._add_box_mesh(win_st_s, center_xz + Vector3(0.0, fy + 0.2, -size_z * 0.5 - 0.08), Vector3(size_x - 2.0, 1.8, 0.12))
		# East & West window strips
		RoadNetwork._add_box_mesh(win_st_e, center_xz + Vector3(size_x * 0.5 + 0.08, fy + 0.2, 0.0), Vector3(0.12, 1.8, size_z - 2.0))
		RoadNetwork._add_box_mesh(win_st_e, center_xz + Vector3(-size_x * 0.5 - 0.08, fy + 0.2, 0.0), Vector3(0.12, 1.8, size_z - 2.0))
		
		# Vertical aluminum mullions
		for mx in [-size_x * 0.25, 0.0, size_x * 0.25]:
			RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(mx, fy + 0.2, size_z * 0.5 + 0.12), Vector3(0.12, 2.0, 0.06))
			RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(mx, fy + 0.2, -size_z * 0.5 - 0.12), Vector3(0.12, 2.0, 0.06))
		for mz in [-size_z * 0.25, 0.0, size_z * 0.25]:
			RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(size_x * 0.5 + 0.12, fy + 0.2, mz), Vector3(0.06, 2.0, 0.12))
			RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(-size_x * 0.5 - 0.12, fy + 0.2, mz), Vector3(0.06, 2.0, 0.12))
			
	# Rooftop Parapet Wall (1.4m)
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(0.0, height + 0.7, size_z * 0.5 - 0.2), Vector3(size_x, 1.4, 0.4))
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(0.0, height + 0.7, -size_z * 0.5 + 0.2), Vector3(size_x, 1.4, 0.4))
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(size_x * 0.5 - 0.2, height + 0.7, 0.0), Vector3(0.4, 1.4, size_z))
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(-size_x * 0.5 + 0.2, height + 0.7, 0.0), Vector3(0.4, 1.4, size_z))
	
	# Rooftop Mechanical Chiller / Elevator Penthouse
	var pent_size := Vector3(size_x * 0.45, 3.8, size_z * 0.45)
	RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(0.0, height + 1.9, 0.0), pent_size)
	
	# Rooftop Communications Mast (6.0m lattice mast) + Red Aviation Beacon
	var mast_base := height + 3.8
	RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(0.0, mast_base + 3.0, 0.0), Vector3(0.25, 6.0, 0.25))
	RoadNetwork._add_box_mesh(sts["beacon"], center_xz + Vector3(0.0, mast_base + 6.1, 0.0), Vector3(0.45, 0.45, 0.45))

# -------------------------------------------------------------
# 2. MID-RISE RESIDENTIAL APARTMENTS (INDIAN METROPOLITAN)
# -------------------------------------------------------------
static func _build_residential_apartments(
	cell_min: Vector3,
	config: CityConfig,
	h: int,
	sts: Dictionary,
	static_body: StaticBody3D
) -> void:
	var cs: float = config.cell_size
	var size_x: float = cs - 3.2 # 16.8m
	var size_z: float = cs - 3.2
	var height: float = 20.0 + float(h % 13) # 20m - 32m
	var center_xz := cell_min + Vector3(cs * 0.5, 0.0, cs * 0.5)
	
	var p_st: SurfaceTool = sts["plaster_cream"]
	if h % 10 < 3:
		p_st = sts["plaster_terra"]
	elif h % 10 < 5:
		p_st = sts["plaster_ochre"]
		
	RoadNetwork._add_box_collider(static_body, center_xz + Vector3(0.0, height * 0.5, 0.0), Vector3(size_x, height, size_z))
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(0.0, height * 0.5, 0.0), Vector3(size_x, height, size_z))
	
	# Ground Floor Stilt Entrance / Security Post
	var stilt_h: float = 3.6
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(0.0, stilt_h * 0.5, size_z * 0.5 + 0.05), Vector3(size_x + 0.1, stilt_h, 0.2))
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(size_x * 0.5 + 0.05, stilt_h * 0.5, 0.0), Vector3(0.2, stilt_h, size_z + 0.1))
	
	# Security guard cabin at corner
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(size_x * 0.5 - 1.2, 1.4, size_z * 0.5 + 0.8), Vector3(2.0, 2.8, 1.6))
	RoadNetwork._add_box_mesh(sts["win_warm"], center_xz + Vector3(size_x * 0.5 - 1.2, 1.5, size_z * 0.5 + 1.62), Vector3(1.2, 1.0, 0.08))
	
	# Storeys: Bands, Windows with Chhajjas, Balconies, and AC Units across ALL 4 FACADES
	var floor_h: float = 3.0
	var num_floors: int = int((height - stilt_h) / floor_h)
	
	for f in range(num_floors):
		var fy: float = stilt_h + float(f) * floor_h + floor_h * 0.5
		
		# White/stone concrete floor slab belt line
		RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(0.0, fy - floor_h * 0.5, 0.0), Vector3(size_x + 0.25, 0.25, size_z + 0.25))
		
		# A. SOUTH & NORTH FACADES (Windows + Chhajjas + AC units)
		for wx in [-size_x * 0.28, size_x * 0.28]:
			var is_lit_s: bool = ((h + f * 3 + int(wx)) % 4 < 2)
			var w_st_s: SurfaceTool = sts["win_warm"] if is_lit_s else sts["glass_dark"]
			RoadNetwork._add_box_mesh(w_st_s, center_xz + Vector3(wx, fy, size_z * 0.5 + 0.06), Vector3(1.4, 1.4, 0.12))
			RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(wx, fy + 0.8, size_z * 0.5 + 0.25), Vector3(1.8, 0.12, 0.5))
			if (h + f + int(wx)) % 3 < 2:
				RoadNetwork._add_box_mesh(sts["ac"], center_xz + Vector3(wx, fy - 0.9, size_z * 0.5 + 0.3), Vector3(0.85, 0.55, 0.45))
				RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(wx, fy - 1.2, size_z * 0.5 + 0.2), Vector3(0.7, 0.08, 0.35))
				
			var is_lit_n: bool = ((h + f * 5 + int(wx)) % 4 < 2)
			var w_st_n: SurfaceTool = sts["win_warm"] if is_lit_n else sts["glass_dark"]
			RoadNetwork._add_box_mesh(w_st_n, center_xz + Vector3(wx, fy, -size_z * 0.5 - 0.06), Vector3(1.4, 1.4, 0.12))
			RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(wx, fy + 0.8, -size_z * 0.5 - 0.25), Vector3(1.8, 0.12, 0.5))
			if (h + f) % 2 == 0:
				RoadNetwork._add_box_mesh(sts["ac"], center_xz + Vector3(wx, fy - 0.9, -size_z * 0.5 - 0.3), Vector3(0.85, 0.55, 0.45))
				
		# B. EAST & WEST FACADES (Windows + Chhajjas + AC units)
		for wz in [-size_z * 0.28, size_z * 0.28]:
			var is_lit_e: bool = ((h + f * 4 + int(wz)) % 4 < 2)
			var w_st_e: SurfaceTool = sts["win_warm"] if is_lit_e else sts["glass_dark"]
			RoadNetwork._add_box_mesh(w_st_e, center_xz + Vector3(size_x * 0.5 + 0.06, fy, wz), Vector3(0.12, 1.4, 1.4))
			RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(size_x * 0.5 + 0.25, fy + 0.8, wz), Vector3(0.5, 0.12, 1.8))
			if (h + f + int(wz)) % 3 < 2:
				RoadNetwork._add_box_mesh(sts["ac"], center_xz + Vector3(size_x * 0.5 + 0.3, fy - 0.9, wz), Vector3(0.45, 0.55, 0.85))
				RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(size_x * 0.5 + 0.2, fy - 1.2, wz), Vector3(0.35, 0.08, 0.7))
				
			var is_lit_w: bool = ((h + f * 2 + int(wz)) % 4 < 2)
			var w_st_w: SurfaceTool = sts["win_warm"] if is_lit_w else sts["glass_dark"]
			RoadNetwork._add_box_mesh(w_st_w, center_xz + Vector3(-size_x * 0.5 - 0.06, fy, wz), Vector3(0.12, 1.4, 1.4))
			RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(-size_x * 0.5 - 0.25, fy + 0.8, wz), Vector3(0.5, 0.12, 1.8))
			if (h + f) % 2 == 1:
				RoadNetwork._add_box_mesh(sts["ac"], center_xz + Vector3(-size_x * 0.5 - 0.3, fy - 0.9, wz), Vector3(0.45, 0.55, 0.85))

		# C. CANTILEVERED BALCONIES (South & East Facades)
		var balc_w: float = 3.6
		var balc_proj: float = 1.4
		var balc_y: float = fy - floor_h * 0.45
		var rail_h: float = 0.95
		
		# South Balcony
		RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(0.0, balc_y, size_z * 0.5 + balc_proj * 0.5), Vector3(balc_w, 0.2, balc_proj))
		RoadNetwork._add_box_mesh(sts["win_warm"], center_xz + Vector3(0.0, fy, size_z * 0.5 + 0.05), Vector3(2.0, 2.0, 0.1))
		RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(0.0, balc_y + rail_h * 0.5, size_z * 0.5 + balc_proj), Vector3(balc_w, rail_h, 0.06))
		RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(-balc_w * 0.5, balc_y + rail_h * 0.5, size_z * 0.5 + balc_proj * 0.5), Vector3(0.06, rail_h, balc_proj))
		RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(balc_w * 0.5, balc_y + rail_h * 0.5, size_z * 0.5 + balc_proj * 0.5), Vector3(0.06, rail_h, balc_proj))
		
		# East Balcony
		RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(size_x * 0.5 + balc_proj * 0.5, balc_y, 0.0), Vector3(balc_proj, 0.2, balc_w))
		RoadNetwork._add_box_mesh(sts["win_warm"], center_xz + Vector3(size_x * 0.5 + 0.05, fy, 0.0), Vector3(0.1, 2.0, 2.0))
		RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(size_x * 0.5 + balc_proj, balc_y + rail_h * 0.5, 0.0), Vector3(0.06, rail_h, balc_w))
		RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(size_x * 0.5 + balc_proj * 0.5, balc_y + rail_h * 0.5, -balc_w * 0.5), Vector3(balc_proj, rail_h, 0.06))
		RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(size_x * 0.5 + balc_proj * 0.5, balc_y + rail_h * 0.5, balc_w * 0.5), Vector3(balc_proj, rail_h, 0.06))
		
	# Rooftop Parapet Wall (1.2m)
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(0.0, height + 0.6, size_z * 0.5 - 0.15), Vector3(size_x, 1.2, 0.3))
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(0.0, height + 0.6, -size_z * 0.5 + 0.15), Vector3(size_x, 1.2, 0.3))
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(size_x * 0.5 - 0.15, height + 0.6, 0.0), Vector3(0.3, 1.2, size_z))
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(-size_x * 0.5 + 0.15, height + 0.6, 0.0), Vector3(0.3, 1.2, size_z))
	
	# Rooftop Staircase Mumty Cabin
	var mumty_pos := center_xz + Vector3(-size_x * 0.25, height + 1.4, -size_z * 0.25)
	RoadNetwork._add_box_mesh(p_st, mumty_pos, Vector3(3.2, 2.8, 3.2))
	
	# Sintex Cylindrical Water Storage Tanks
	var tank_pos1 := center_xz + Vector3(size_x * 0.25, height + 1.4, size_z * 0.25)
	var tank_pos2 := center_xz + Vector3(size_x * 0.25, height + 1.4, -size_z * 0.25)
	RoadNetwork._add_box_mesh(sts["metal"], tank_pos1 + Vector3(0.0, -0.6, 0.0), Vector3(1.6, 0.8, 1.6))
	RoadNetwork._add_box_mesh(sts["metal"], tank_pos2 + Vector3(0.0, -0.6, 0.0), Vector3(1.6, 0.8, 1.6))
	RoadNetwork._add_box_mesh(sts["tank"], tank_pos1 + Vector3(0.0, 0.5, 0.0), Vector3(1.5, 1.4, 1.5))
	RoadNetwork._add_box_mesh(sts["tank"], tank_pos2 + Vector3(0.0, 0.5, 0.0), Vector3(1.5, 1.4, 1.5))

# -------------------------------------------------------------
# 3. MIXED-USE STREET-FACING BAZAARS (INDIAN SHOPS & FLATS)
# -------------------------------------------------------------
static func _build_mixed_use_bazaar(
	cell_min: Vector3,
	config: CityConfig,
	h: int,
	sts: Dictionary,
	static_body: StaticBody3D
) -> void:
	var cs: float = config.cell_size
	var size_x: float = cs - 2.5 # 17.5m
	var size_z: float = cs - 2.5
	var height: float = 12.0 + float(h % 7) # 12m - 18m
	var center_xz := cell_min + Vector3(cs * 0.5, 0.0, cs * 0.5)
	
	var p_st: SurfaceTool = sts["plaster_cream"]
	if h % 3 == 1:
		p_st = sts["plaster_teal"]
	elif h % 3 == 2:
		p_st = sts["plaster_ochre"]
		
	RoadNetwork._add_box_collider(static_body, center_xz + Vector3(0.0, height * 0.5, 0.0), Vector3(size_x, height, size_z))
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(0.0, height * 0.5, 0.0), Vector3(size_x, height, size_z))
	
	# GROUND FLOOR STREET RETAIL (Both South and East Facades)
	var shop_w: float = size_x / 3.0 # ~5.8m per shop
	var shop_h: float = 3.6
	
	# A. South Street Frontage Shops
	for s in range(3):
		var sx: float = -size_x * 0.5 + float(s) * shop_w + shop_w * 0.5
		var shop_center := center_xz + Vector3(sx, shop_h * 0.5, size_z * 0.5 + 0.08)
		
		var shutter_state := (h + s) % 3
		if shutter_state == 0:
			RoadNetwork._add_box_mesh(sts["win_warm"], shop_center + Vector3(0.0, -0.2, 0.0), Vector3(shop_w - 0.8, 2.4, 0.12))
		elif shutter_state == 1:
			RoadNetwork._add_box_mesh(sts["shutter"], shop_center + Vector3(0.0, 0.5, 0.0), Vector3(shop_w - 0.8, 1.4, 0.14))
			RoadNetwork._add_box_mesh(sts["win_warm"], shop_center + Vector3(0.0, -0.8, 0.0), Vector3(shop_w - 0.8, 1.2, 0.12))
		else:
			RoadNetwork._add_box_mesh(sts["shutter"], shop_center + Vector3(0.0, -0.2, 0.0), Vector3(shop_w - 0.8, 2.5, 0.14))
			
		var sign_st: SurfaceTool = sts["sign_warm"]
		if s == 1:
			sign_st = sts["sign_cyan"]
		elif s == 2:
			sign_st = sts["sign_red"]
			
		RoadNetwork._add_box_mesh(sign_st, center_xz + Vector3(sx, shop_h + 0.35, size_z * 0.5 + 0.22), Vector3(shop_w - 0.4, 0.75, 0.16))
		RoadNetwork._add_box_mesh(sts["awning"], center_xz + Vector3(sx, shop_h - 0.1, size_z * 0.5 + 0.8), Vector3(shop_w - 0.3, 0.15, 1.4))
		
	# B. East Street Frontage Shops (Corner street activation)
	for s in range(3):
		var sz: float = -size_z * 0.5 + float(s) * shop_w + shop_w * 0.5
		var shop_center := center_xz + Vector3(size_x * 0.5 + 0.08, shop_h * 0.5, sz)
		
		var shutter_state := (h + s * 2) % 3
		if shutter_state == 0:
			RoadNetwork._add_box_mesh(sts["win_warm"], shop_center + Vector3(0.0, -0.2, 0.0), Vector3(0.12, 2.4, shop_w - 0.8))
		elif shutter_state == 1:
			RoadNetwork._add_box_mesh(sts["shutter"], shop_center + Vector3(0.0, 0.5, 0.0), Vector3(0.14, 1.4, shop_w - 0.8))
			RoadNetwork._add_box_mesh(sts["win_warm"], shop_center + Vector3(0.0, -0.8, 0.0), Vector3(0.12, 1.2, shop_w - 0.8))
		else:
			RoadNetwork._add_box_mesh(sts["shutter"], shop_center + Vector3(0.0, -0.2, 0.0), Vector3(0.14, 2.5, shop_w - 0.8))
			
		var sign_st: SurfaceTool = sts["sign_cyan"] if s % 2 == 0 else sts["sign_warm"]
		RoadNetwork._add_box_mesh(sign_st, center_xz + Vector3(size_x * 0.5 + 0.22, shop_h + 0.35, sz), Vector3(0.16, 0.75, shop_w - 0.4))
		RoadNetwork._add_box_mesh(sts["awning"], center_xz + Vector3(size_x * 0.5 + 0.8, shop_h - 0.1, sz), Vector3(1.4, 0.15, shop_w - 0.3))

	# Upper Storeys: Windows & Small Balconies on ALL FACADES
	var floor_h: float = 3.0
	var num_floors: int = int((height - shop_h) / floor_h)
	for f in range(num_floors):
		var fy: float = shop_h + float(f) * floor_h + floor_h * 0.5
		RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(0.0, fy - floor_h * 0.5, 0.0), Vector3(size_x + 0.2, 0.2, size_z + 0.2))
		
		# South & North Windows
		for wx in [-size_x * 0.3, 0.0, size_x * 0.3]:
			var is_lit: bool = ((h + f * 2 + int(wx)) % 3 < 2)
			var w_st: SurfaceTool = sts["win_warm"] if is_lit else sts["glass_dark"]
			RoadNetwork._add_box_mesh(w_st, center_xz + Vector3(wx, fy, size_z * 0.5 + 0.06), Vector3(1.3, 1.4, 0.12))
			RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(wx, fy + 0.8, size_z * 0.5 + 0.2), Vector3(1.6, 0.12, 0.4))
			if (h + f) % 2 == 0:
				RoadNetwork._add_box_mesh(sts["ac"], center_xz + Vector3(wx, fy - 0.85, size_z * 0.5 + 0.25), Vector3(0.8, 0.5, 0.4))
				
		# East & West Windows
		for wz in [-size_z * 0.3, 0.0, size_z * 0.3]:
			var is_lit: bool = ((h + f * 3 + int(wz)) % 3 < 2)
			var w_st: SurfaceTool = sts["win_warm"] if is_lit else sts["glass_dark"]
			RoadNetwork._add_box_mesh(w_st, center_xz + Vector3(size_x * 0.5 + 0.06, fy, wz), Vector3(0.12, 1.4, 1.3))
			RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(size_x * 0.5 + 0.2, fy + 0.8, wz), Vector3(0.4, 0.12, 1.6))
			if (h + f) % 2 == 1:
				RoadNetwork._add_box_mesh(sts["ac"], center_xz + Vector3(size_x * 0.5 + 0.25, fy - 0.85, wz), Vector3(0.4, 0.5, 0.8))
				
	# Rooftop Parapet & Water Tanks
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(0.0, height + 0.5, size_z * 0.5 - 0.15), Vector3(size_x, 1.0, 0.3))
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(0.0, height + 0.5, -size_z * 0.5 + 0.15), Vector3(size_x, 1.0, 0.3))
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(size_x * 0.5 - 0.15, height + 0.5, 0.0), Vector3(0.3, 1.0, size_z))
	RoadNetwork._add_box_mesh(p_st, center_xz + Vector3(-size_x * 0.5 + 0.15, height + 0.5, 0.0), Vector3(0.3, 1.0, size_z))
	RoadNetwork._add_box_mesh(sts["tank"], center_xz + Vector3(0.0, height + 0.8, 0.0), Vector3(1.4, 1.3, 1.4))

# -------------------------------------------------------------
# 4. CORPORATE OFFICE BLOCKS / INSTITUTIONAL BUILDINGS
# -------------------------------------------------------------
static func _build_corporate_office(
	cell_min: Vector3,
	config: CityConfig,
	h: int,
	sts: Dictionary,
	static_body: StaticBody3D
) -> void:
	var cs: float = config.cell_size
	var size_x: float = cs - 3.0 # 17.0m
	var size_z: float = cs - 3.0
	var height: float = 18.0 + float(h % 9) # 18m - 26m
	var center_xz := cell_min + Vector3(cs * 0.5, 0.0, cs * 0.5)
	
	RoadNetwork._add_box_collider(static_body, center_xz + Vector3(0.0, height * 0.5, 0.0), Vector3(size_x, height, size_z))
	
	# Ground Plinth: 4.5m Dark Granite Colonnade
	var plinth_h: float = 4.5
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(0.0, plinth_h * 0.5, 0.0), Vector3(size_x, plinth_h, size_z))
	RoadNetwork._add_box_mesh(sts["win_cool"], center_xz + Vector3(0.0, 1.8, size_z * 0.5 + 0.06), Vector3(size_x * 0.5, 2.8, 0.12))
	RoadNetwork._add_box_mesh(sts["win_cool"], center_xz + Vector3(size_x * 0.5 + 0.06, 1.8, 0.0), Vector3(0.12, 2.8, size_z * 0.5))
	
	# Upper Facade: Dressed Sandstone with Vertical Ribbon Windows on ALL 4 Facades
	var upper_h: float = height - plinth_h
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(0.0, plinth_h + upper_h * 0.5, 0.0), Vector3(size_x - 0.4, upper_h, size_z - 0.4))
	
	var num_bays: int = 4
	for b in range(num_bays):
		var bx: float = -size_x * 0.35 + float(b) * (size_x * 0.7 / float(num_bays - 1))
		var is_lit: bool = ((h + b * 2) % 3 < 2)
		var w_st: SurfaceTool = sts["win_cool"] if is_lit else sts["glass_dark"]
		# South & North vertical ribbons
		RoadNetwork._add_box_mesh(w_st, center_xz + Vector3(bx, plinth_h + upper_h * 0.5, size_z * 0.5 - 0.12), Vector3(1.2, upper_h - 1.5, 0.15))
		RoadNetwork._add_box_mesh(w_st, center_xz + Vector3(bx, plinth_h + upper_h * 0.5, -size_z * 0.5 + 0.12), Vector3(1.2, upper_h - 1.5, 0.15))
		# East & West vertical ribbons
		var bz: float = -size_z * 0.35 + float(b) * (size_z * 0.7 / float(num_bays - 1))
		RoadNetwork._add_box_mesh(w_st, center_xz + Vector3(size_x * 0.5 - 0.12, plinth_h + upper_h * 0.5, bz), Vector3(0.15, upper_h - 1.5, 1.2))
		RoadNetwork._add_box_mesh(w_st, center_xz + Vector3(-size_x * 0.5 + 0.12, plinth_h + upper_h * 0.5, bz), Vector3(0.15, upper_h - 1.5, 1.2))
		
	# Stepped Architectural Cornice at Roofline
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(0.0, height + 0.4, 0.0), Vector3(size_x + 0.4, 0.8, size_z + 0.4))
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(0.0, height + 1.0, 0.0), Vector3(size_x, 0.6, size_z))

# -------------------------------------------------------------
# 5. CIVIC PARKS & GREEN SPACES
# -------------------------------------------------------------
static func _build_civic_park(
	cell_min: Vector3,
	config: CityConfig,
	h: int,
	sts: Dictionary,
	static_body: StaticBody3D,
	parent_node: Node3D
) -> void:
	var cs: float = config.cell_size
	var size_x: float = cs - 1.0
	var size_z: float = cs - 1.0
	var center_xz := cell_min + Vector3(cs * 0.5, 0.0, cs * 0.5)
	
	# Grass Lawn Ground Slab
	RoadNetwork._add_box_mesh(sts["grass"], center_xz + Vector3(0.0, 0.08, 0.0), Vector3(size_x, 0.16, size_z))
	RoadNetwork._add_box_collider(static_body, center_xz + Vector3(0.0, 0.08, 0.0), Vector3(size_x, 0.16, size_z))
	
	# Perimeter Stone Wall (0.6m) with Wrought-Iron Railing (1.0m)
	var wall_h: float = 0.6
	var rail_h: float = 1.0
	var gate_w: float = 4.0
	
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(0.0, wall_h * 0.5, -size_z * 0.5 + 0.2), Vector3(size_x, wall_h, 0.4))
	RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(0.0, wall_h + rail_h * 0.5, -size_z * 0.5 + 0.2), Vector3(size_x, rail_h, 0.06))
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(-size_x * 0.5 + 0.2, wall_h * 0.5, 0.0), Vector3(0.4, wall_h, size_z))
	RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(-size_x * 0.5 + 0.2, wall_h + rail_h * 0.5, 0.0), Vector3(0.06, rail_h, size_z))
	
	var seg_w: float = (size_x - gate_w) * 0.5
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(-gate_w * 0.5 - seg_w * 0.5, wall_h * 0.5, size_z * 0.5 - 0.2), Vector3(seg_w, wall_h, 0.4))
	RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(-gate_w * 0.5 - seg_w * 0.5, wall_h + rail_h * 0.5, size_z * 0.5 - 0.2), Vector3(seg_w, rail_h, 0.06))
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(gate_w * 0.5 + seg_w * 0.5, wall_h * 0.5, size_z * 0.5 - 0.2), Vector3(seg_w, wall_h, 0.4))
	RoadNetwork._add_box_mesh(sts["grill"], center_xz + Vector3(gate_w * 0.5 + seg_w * 0.5, wall_h + rail_h * 0.5, size_z * 0.5 - 0.2), Vector3(seg_w, rail_h, 0.06))
	
	# Entrance Gate Stone Pillars
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(-gate_w * 0.5, 1.1, size_z * 0.5 - 0.2), Vector3(0.6, 2.2, 0.6))
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(gate_w * 0.5, 1.1, size_z * 0.5 - 0.2), Vector3(0.6, 2.2, 0.6))
	
	# Paved Stone Walking Paths inside Park
	RoadNetwork._add_box_mesh(sts["paver"], center_xz + Vector3(0.0, 0.10, 0.0), Vector3(2.4, 0.02, size_z - 1.0))
	RoadNetwork._add_box_mesh(sts["paver"], center_xz + Vector3(0.0, 0.10, 0.0), Vector3(size_x - 1.0, 0.02, 2.4))
	
	# 3 Shade Trees with natural clustered spacing
	var tree_offsets: Array[Vector2] = [
		Vector2(-4.5, -4.5),
		Vector2(4.5, -3.5),
		Vector2(-4.0, 4.0)
	]
	for t_off in tree_offsets:
		var tp := center_xz + Vector3(t_off.x, 0.0, t_off.y)
		RoadNetwork._add_box_mesh(sts["bark"], tp + Vector3(0.0, 2.0, 0.0), Vector3(0.4, 4.0, 0.4))
		RoadNetwork._add_box_mesh(sts["foliage"], tp + Vector3(0.0, 4.5, 0.0), Vector3(3.4, 2.2, 3.4))
		RoadNetwork._add_box_mesh(sts["foliage"], tp + Vector3(0.0, 5.8, 0.0), Vector3(2.4, 1.6, 2.4))
		
	# Park Benches
	var bench_pos1 := center_xz + Vector3(1.8, 0.35, 1.5)
	var bench_pos2 := center_xz + Vector3(-1.8, 0.35, -1.5)
	RoadNetwork._add_box_mesh(sts["metal"], bench_pos1, Vector3(0.5, 0.45, 1.6))
	RoadNetwork._add_box_mesh(sts["metal"], bench_pos2, Vector3(0.5, 0.45, 1.6))
	
	# Central Park Lamp Post
	var lamp_pos := center_xz + Vector3(0.0, 0.0, 0.0)
	RoadNetwork._add_box_mesh(sts["metal"], lamp_pos + Vector3(0.0, 2.0, 0.0), Vector3(0.18, 4.0, 0.18))
	RoadNetwork._add_box_mesh(sts["lamp"], lamp_pos + Vector3(0.0, 3.8, 0.0), Vector3(0.45, 0.45, 0.45))
	
	var light := OmniLight3D.new()
	light.position = lamp_pos + Vector3(0.0, 4.2, 0.0)
	light.light_color = Color(1.0, 0.78, 0.38)
	light.light_energy = 1.4
	light.omni_range = 14.0
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	light.add_to_group("city_streetlights")
	parent_node.add_child(light)

# -------------------------------------------------------------
# 6. CIVIC PLAZAS (URBAN PUBLIC TERRACES)
# -------------------------------------------------------------
static func _build_civic_plaza(
	cell_min: Vector3,
	config: CityConfig,
	h: int,
	sts: Dictionary,
	static_body: StaticBody3D,
	parent_node: Node3D
) -> void:
	var cs: float = config.cell_size
	var size_x: float = cs - 1.0
	var size_z: float = cs - 1.0
	var center_xz := cell_min + Vector3(cs * 0.5, 0.0, cs * 0.5)
	
	# Stepped Granite Paved Plaza Slab
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(0.0, 0.15, 0.0), Vector3(size_x, 0.3, size_z))
	RoadNetwork._add_box_collider(static_body, center_xz + Vector3(0.0, 0.15, 0.0), Vector3(size_x, 0.3, size_z))
	
	# Inner elevated terrace
	RoadNetwork._add_box_mesh(sts["paver"], center_xz + Vector3(0.0, 0.42, 0.0), Vector3(size_x - 3.0, 0.25, size_z - 3.0))
	RoadNetwork._add_box_collider(static_body, center_xz + Vector3(0.0, 0.42, 0.0), Vector3(size_x - 3.0, 0.25, size_z - 3.0))
	
	# Central Civic Monument
	RoadNetwork._add_box_mesh(sts["granite"], center_xz + Vector3(0.0, 0.8, 0.0), Vector3(3.2, 0.5, 3.2))
	RoadNetwork._add_box_mesh(sts["sandstone"], center_xz + Vector3(0.0, 3.2, 0.0), Vector3(1.2, 4.4, 1.2))
	RoadNetwork._add_box_mesh(sts["win_warm"], center_xz + Vector3(0.0, 5.6, 0.0), Vector3(1.4, 0.8, 1.4))
	
	# Street Kiosk / Chai Stall
	var kiosk_pos := center_xz + Vector3(size_x * 0.35, 0.54, -size_z * 0.35)
	RoadNetwork._add_box_mesh(sts["plaster_teal"], kiosk_pos + Vector3(0.0, 1.2, 0.0), Vector3(2.6, 2.4, 2.0))
	RoadNetwork._add_box_mesh(sts["awning"], kiosk_pos + Vector3(0.0, 2.3, 1.1), Vector3(2.8, 0.12, 1.2))
	RoadNetwork._add_box_mesh(sts["sign_warm"], kiosk_pos + Vector3(0.0, 2.1, 1.05), Vector3(2.2, 0.5, 0.1))
	RoadNetwork._add_box_mesh(sts["win_warm"], kiosk_pos + Vector3(0.0, 1.1, 1.02), Vector3(1.8, 1.0, 0.08))
	
	# Planter Boxes with Trees
	for p_off in [Vector2(-size_x * 0.32, -size_z * 0.32), Vector2(-size_x * 0.32, size_z * 0.32)]:
		var pp := center_xz + Vector3(p_off.x, 0.54, p_off.y)
		RoadNetwork._add_box_mesh(sts["sandstone"], pp + Vector3(0.0, 0.3, 0.0), Vector3(2.2, 0.6, 2.2))
		RoadNetwork._add_box_mesh(sts["bark"], pp + Vector3(0.0, 2.0, 0.0), Vector3(0.3, 3.0, 0.3))
		RoadNetwork._add_box_mesh(sts["foliage"], pp + Vector3(0.0, 3.8, 0.0), Vector3(2.4, 1.8, 2.4))
		
	# Plaza Perimeter Bollards
	for bx in [-size_x * 0.4, 0.0, size_x * 0.4]:
		RoadNetwork._add_box_mesh(sts["metal"], center_xz + Vector3(bx, 0.6, size_z * 0.45), Vector3(0.18, 0.6, 0.18))
