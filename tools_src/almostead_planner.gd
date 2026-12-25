extends RefCounted
## O trabalho de tools_src/plan_almosteads.gd (só se lê depois de os autoloads existirem).

const STEP: float = 60.0
const RADIUS: float = 40.0
const FROM_TOWN: float = 900.0
const FROM_POST: float = 600.0
const FROM_CAMP: float = 350.0
const FROM_BOSS: float = 260.0
const FROM_ROAD: Vector2 = Vector2(110.0, 420.0)
## Cada um longe dos outros.
const APART: float = 1300.0
const MOST_FALL: float = 7.0
const RING: int = 12
const LISTED: int = 16
## Holdfast, que ainda não está no plano do andar.
const ALSO_LIVED_IN: Array[Vector2] = [Vector2(-720.0, -2262.0)]

var _terrain: WildsTerrain
var _roads: PackedVector2Array = PackedVector2Array()


func plan() -> void:
	var layout: FloorLayout = FloorLayout.of_floor(1)
	var found: Array[Dictionary] = []
	var kept: Array[Dictionary] = []
	var limit: float = WildsTerrain.WORLD_HALF_SIZE - WildsTerrain.EDGE_KEEP_OUT - 100.0
	var side: int = int(limit * 2.0 / STEP)

	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())

	for road: Dictionary in _terrain.clearing.trails.roads:
		_roads.append_array(_terrain.clearing.trails.points_of(road["name"]))

	for cell in side * side:
		@warning_ignore("integer_division")
		var spot: Vector2 = Vector2(cell % side, cell / side) * STEP - Vector2(limit, limit)
		var town: float = _from_towns(layout, spot)
		var road: float = _from_road(spot)

		if town < FROM_TOWN or road < FROM_ROAD.x or road > FROM_ROAD.y:
			continue

		if not _is_clear(layout, spot):
			continue

		var fall: float = _fall(spot)

		if fall < MOST_FALL:
			found.append({"at": spot, "town": town, "road": road, "fall": fall})

	found.sort_custom(
		func(one: Dictionary, other: Dictionary) -> bool: return _worth(one) > _worth(other)
	)

	for one in found:
		if kept.all(func(it: Dictionary) -> bool: return it["at"].distance_to(one["at"]) > APART):
			kept.append(one)

		if kept.size() == LISTED:
			break

	print("ALMOSTEADS %d fit" % found.size())

	for one in kept:
		var at: Vector2 = one["at"]

		print(
			(
				"SPOT %d %d town %d road %d fall %.1f woods %.2f hills %.2f high %.1f from %s"
				% [
					at.x,
					at.y,
					one["town"],
					one["road"],
					one["fall"],
					_terrain.forest_share(at.x, at.y),
					_terrain.mountain_share(at.x, at.y),
					_terrain.height_at(at.x, at.y),
					_road_beside(at).snapped(Vector2.ONE),
				]
			)
		)


## Mais longe das cidades, mais plano e na mata vale mais.
func _worth(one: Dictionary) -> float:
	var at: Vector2 = one["at"]

	return (
		minf(one["town"], 2200.0) / 1000.0
		- one["fall"] * 0.15
		+ 0.6 * _terrain.forest_share(at.x, at.y)
	)


func _from_towns(layout: FloorLayout, spot: Vector2) -> float:
	var nearest: float = spot.length() - 130.0

	for town: Dictionary in layout.towns:
		nearest = minf(nearest, spot.distance_to(FloorLayout.spot_of(town)) - town["size"] * 0.5)

	for post: Dictionary in layout.posts:
		var away: float = spot.distance_to(FloorLayout.spot_of(post)) - post["size"] * 0.5

		nearest = minf(nearest, away + FROM_TOWN - FROM_POST)

	for lived_in in ALSO_LIVED_IN:
		nearest = minf(nearest, spot.distance_to(lived_in) - 130.0)

	return nearest


func _from_road(spot: Vector2) -> float:
	var nearest: float = INF

	for point in _roads:
		nearest = minf(nearest, point.distance_squared_to(spot))

	return sqrt(nearest)


## O ponto de estrada mais perto: dali sai a trilha.
func _road_beside(spot: Vector2) -> Vector2:
	var nearest: Vector2 = Vector2.INF

	for point in _roads:
		if point.distance_squared_to(spot) < nearest.distance_squared_to(spot):
			nearest = point

	return nearest


func _is_clear(layout: FloorLayout, spot: Vector2) -> bool:
	for camp: Dictionary in layout.bandit_camps:
		if spot.distance_to(FloorLayout.spot_of(camp)) < camp["radius"] + FROM_CAMP:
			return false

	for boss: Dictionary in layout.bosses:
		if spot.distance_to(FloorLayout.spot_of(boss)) < FROM_BOSS + RADIUS:
			return false

	return (
		spot.distance_to(FloorLayout.spot_of(layout.lake)) > layout.lake["radius"] + 160.0
		and not DungeonCatalog.is_near_one(layout, spot)
	)


## Quanto o chão sobe e desce ali; INF com água ou outro lugar em cima.
func _fall(spot: Vector2) -> float:
	var lowest: float = INF
	var highest: float = -INF

	for index in RING * 2 + 1:
		var out: float = 0.0 if index == RING * 2 else RADIUS * (1.0 if index < RING else 0.5)
		var point: Vector2 = spot + Vector2.from_angle(TAU * index / RING) * out
		var height: float = _terrain.height_at(point.x, point.y)

		if _terrain.is_water_at(point.x, point.y) or _terrain.is_cleared(point.x, point.y, 8.0):
			return INF

		lowest = minf(lowest, height)
		highest = maxf(highest, height)

	return highest - lowest
