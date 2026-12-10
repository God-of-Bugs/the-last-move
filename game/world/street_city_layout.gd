## Stage 1 gameplay district layout mapping nexus_city grid chunks into racing & fighting zones.
class_name StreetCityLayout
extends RefCounted

const CHUNK_SIZE := 64.0
const CITY_HALF_EXTENT := 2

const DISTRICTS: Dictionary = {
	"hub": {
		"id": "hub",
		"name": "Central Hub Plaza",
		"role": "Meetup Plaza & Event Selector",
		"beacon_label": "CENTRAL HUB",
		"spawn_player": Vector3(-5.5, 1.05, -112.0),
		"spawn_car": Vector3(-2.6, 0.02, -116.0),
		"beacon_pos": Vector3(0.0, 0.15, -124.0),
		"color": Color(0.32, 0.85, 0.96, 1.0),
		"summary": "Central Hub Plaza connects Downtown street racing, Commercial garages, Industrial drift routes, and the Underground Arena."
	},
	"downtown": {
		"id": "downtown",
		"name": "Downtown — Hero Street",
		"role": "Sprint & Circuit Racing Grid",
		"beacon_label": "DOWNTOWN RACE",
		"spawn_player": Vector3(-5.8, 1.05, 18.0),
		"spawn_car": Vector3(-2.65, 0.02, 14.5),
		"beacon_pos": Vector3(4.2, 0.15, 0.0),
		"color": Color(0.96, 0.64, 0.16, 1.0),
		"summary": "Hero Street starting grid ready for Stage 2 Downtown Sprint & Checkpoint Street Races."
	},
	"commercial": {
		"id": "commercial",
		"name": "Commercial District",
		"role": "Garage & Vehicle Service Zone",
		"beacon_label": "GARAGE ZONE",
		"spawn_player": Vector3(-68.0, 1.05, 14.0),
		"spawn_car": Vector3(-64.0, 0.02, 10.0),
		"beacon_pos": Vector3(-59.5, 0.15, 0.0),
		"color": Color(0.36, 0.92, 0.62, 1.0),
		"summary": "Commercial vehicle bays designated for Stage 4 Garage upgrades, class switching, and tuning."
	},
	"industrial": {
		"id": "industrial",
		"name": "Industrial & Market Drift Sector",
		"role": "Technical Corners & Drift Events",
		"beacon_label": "DRIFT SECTOR",
		"spawn_player": Vector3(58.0, 1.05, 14.0),
		"spawn_car": Vector3(64.0, 0.02, 10.0),
		"beacon_pos": Vector3(68.2, 0.15, 0.0),
		"color": Color(0.95, 0.44, 0.24, 1.0),
		"summary": "East Market & Industrial turning lanes mapped for Stage 2 drift circuits and time trials."
	},
	"arena": {
		"id": "arena",
		"name": "Underground Arena District",
		"role": "1v1 Grounded Combat Pit",
		"beacon_label": "FIGHT ARENA",
		"spawn_player": Vector3(-64.0, 1.05, -48.0),
		"spawn_car": Vector3(-58.0, 0.02, -52.0),
		"beacon_pos": Vector3(-64.0, 0.15, -60.0),
		"color": Color(0.92, 0.28, 0.42, 1.0),
		"summary": "Underground fighting entrance designated for Stage 3 1v1 melee stamina & timing encounters."
	}
}

const BEACON_ORDER: Array[String] = ["hub", "downtown", "commercial", "industrial", "arena"]


static func world_to_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(
		int(floorf((pos.x + CHUNK_SIZE * 0.5) / CHUNK_SIZE)),
		int(floorf((pos.z + CHUNK_SIZE * 0.5) / CHUNK_SIZE))
	)


static func get_zone_info(world_pos: Vector3) -> Dictionary:
	var c := world_to_chunk(world_pos)
	if abs(c.x) > CITY_HALF_EXTENT or abs(c.y) > CITY_HALF_EXTENT:
		return {"name": "Outer Ring Boulevard", "role": "Perimeter Highway Loop"}
	if c == Vector2i(0, -2):
		return DISTRICTS["hub"]
	if c == Vector2i(0, 0) or c == Vector2i(0, -1):
		return DISTRICTS["downtown"]
	if c in [Vector2i(-1, 0), Vector2i(0, 1), Vector2i(-2, 0)]:
		return DISTRICTS["commercial"]
	if c in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 0), Vector2i(2, 1)]:
		return DISTRICTS["industrial"]
	if c in [Vector2i(-1, -1), Vector2i(-1, -2), Vector2i(-2, -1)]:
		return DISTRICTS["arena"]
	return {"name": "Metro Sector (%d, %d)" % [c.x, c.y], "role": "Open Street Roam"}
