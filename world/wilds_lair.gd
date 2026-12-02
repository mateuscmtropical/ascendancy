class_name WildsLair
extends RefCounted
## Onde mora o Boitatá no mundo gerado: um ponto sorteado pela semente do mundo, seco, quase plano,
## fora da vila e das estradas, de preferência na beira de um rio ou lago; sem água por perto, na
## orla da mata; sem orla, no primeiro campo que servir. A mesma semente dá sempre o mesmo lugar.
## Só consulta o relevo (WildsTerrain), que não é dividido entre threads: chamar antes de o
## WildsStreamer começar a montar pedaços.

const ATTEMPTS: int = 500
## Anel em volta da origem (onde ficam a vila e o ponto de nascer) em que a toca é procurada.
const SEARCH_DISTANCE: Vector2 = Vector2(210.0, 430.0)
## Folga além da clareira da vila e das estradas.
const TOWN_MARGIN: float = 35.0
const ROAD_MARGIN: float = 14.0
const DRY_MARGIN: float = 0.6
const MIN_FLATNESS: float = 0.93
## O corpo deitado tem ~14 m: o chão é conferido no meio e a esta distância para os quatro lados.
const ROOM_REACH: float = 8.0
const MAX_MOUNTAIN_SHARE: float = 0.2
## Há água "perto" se algum ponto a estas distâncias, numa de 8 direções, é rio ou lago.
const WATER_REACHES: Array[float] = [16.0, 28.0, 40.0]
const WATER_DIRECTIONS: int = 8
const FOREST_EDGE_SHARE: Vector2 = Vector2(0.2, 0.75)
const LAST_RESORT: Vector2 = Vector2(300.0, 0.0)


## Ponto do chão (x, altura, z) onde o Boitatá mora neste mundo.
static func find_home(terrain: WildsTerrain) -> Vector3:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var forest_edge: Vector2 = Vector2.INF
	var open_field: Vector2 = Vector2.INF
	var chosen: Vector2 = Vector2.INF

	generator.seed = WildsSeed.sub_seed(
		terrain.world_seed, terrain.floor_index, 0, 0, WildsSeed.Layer.LAIR
	)

	for attempt in ATTEMPTS:
		var distance: float = generator.randf_range(SEARCH_DISTANCE.x, SEARCH_DISTANCE.y)
		var spot: Vector2 = Vector2.from_angle(generator.randf() * TAU) * distance

		if not is_livable(terrain, spot):
			continue

		if is_near_water(terrain, spot):
			chosen = spot

			break

		if forest_edge == Vector2.INF and is_forest_edge(terrain, spot):
			forest_edge = spot

		if open_field == Vector2.INF:
			open_field = spot

	for fallback: Vector2 in [forest_edge, open_field, LAST_RESORT]:
		if chosen == Vector2.INF:
			chosen = fallback

	return Vector3(chosen.x, terrain.height_at(chosen.x, chosen.y), chosen.y)


## Seco, quase plano em volta, fora da vila, das estradas e da serra.
static func is_livable(terrain: WildsTerrain, spot: Vector2) -> bool:
	var probes: Array[Vector2] = [
		spot,
		spot + Vector2(ROOM_REACH, 0.0),
		spot - Vector2(ROOM_REACH, 0.0),
		spot + Vector2(0.0, ROOM_REACH),
		spot - Vector2(0.0, ROOM_REACH),
	]

	if terrain.is_cleared(spot.x, spot.y, TOWN_MARGIN + ROOM_REACH):
		return false

	if terrain.is_road_at(spot.x, spot.y, ROAD_MARGIN):
		return false

	if terrain.mountain_share(spot.x, spot.y) > MAX_MOUNTAIN_SHARE:
		return false

	return probes.all(func(probe: Vector2) -> bool: return _is_dry_and_flat(terrain, probe))


static func is_near_water(terrain: WildsTerrain, spot: Vector2) -> bool:
	for probe in WATER_DIRECTIONS * WATER_REACHES.size():
		var direction: Vector2 = Vector2.from_angle(
			TAU * (probe % WATER_DIRECTIONS) / WATER_DIRECTIONS
		)
		@warning_ignore("integer_division")
		var reach: float = WATER_REACHES[probe / WATER_DIRECTIONS]
		var point: Vector2 = spot + direction * reach

		if terrain.is_water_at(point.x, point.y):
			return true

	return false


static func is_forest_edge(terrain: WildsTerrain, spot: Vector2) -> bool:
	var share: float = terrain.forest_share(spot.x, spot.y)

	return share > FOREST_EDGE_SHARE.x and share < FOREST_EDGE_SHARE.y


static func _is_dry_and_flat(terrain: WildsTerrain, spot: Vector2) -> bool:
	var height: float = terrain.height_at(spot.x, spot.y)
	var water: float = terrain.water_level_at(spot.x, spot.y)
	var is_dry: bool = water == WildsRivers.NO_WATER or height > water + DRY_MARGIN

	return is_dry and terrain.normal_at(spot.x, spot.y).y >= MIN_FLATNESS
