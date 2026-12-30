class_name WildsLedgeRocks
extends RefCounted
## O que caiu da parede: pedras de vários tamanhos, com um arbusto aqui e ali, ao pé dos degraus de
## pedra do campo aberto (WildsLedges). Sorteia pontos no pedaço e fica com os que dão numa parede.

const DRAWS: int = 420
## Quanto o chão sobe em quatro metros, no mínimo, para ser parede.
const WALL_RISE: float = 1.7
## Do meio da parede ao pé dela, morro abaixo.
const FOOT_DISTANCE: Vector2 = Vector2(2.2, 4.6)
const SIZE: Vector2 = Vector2(0.5, 1.8)
const CHIPS: Vector2i = Vector2i(1, 4)
const CHIP_SIZE: Vector2 = Vector2(0.2, 0.6)
const CHIP_REACH: float = 3.4
const BUSH_CHANCE: float = 0.3
const BUSH_SIZE: Vector2 = Vector2(0.6, 1.0)
## Altura em que o pé assenta, na escala 1: nas menores o herói sobe, de um passo ou de um pulo.
const ROCK_HEIGHT: float = 1.5
## Mais que isto num pedaço vira entulho.
const MOST_GROUPS: int = 14
## Na serra quem manda são as falésias (WildsCrags).
const MOST_MOUNTAIN: float = 0.1


static func scatter(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var groups: int = 0

	generator.seed = WildsSeed.kind_seed(
		terrain.world_seed, terrain.floor_index, chunk.coords, WildsSeed.Layer.LEDGE_ROCKS, 0
	)

	for draw in DRAWS:
		var spot: Vector2 = Vector2(generator.randf(), generator.randf()) * WildsChunk.SIZE
		var away: float = generator.randf_range(FOOT_DISTANCE.x, FOOT_DISTANCE.y)
		var downhill: Vector2 = _downhill_of_wall(chunk, spot + chunk.area().position)

		if downhill == Vector2.ZERO:
			continue

		if _drop_group(chunk, terrain, spot + downhill * away, generator):
			groups += 1

		if groups >= MOST_GROUPS:
			return


## Para onde a parede desce ali, ou zero onde não há parede.
static func _downhill_of_wall(chunk: WildsChunk, world: Vector2) -> Vector2:
	var step: float = WildsChunk.CELL
	var rise: Vector2 = Vector2(
		chunk.height_at(world.x + step, world.y) - chunk.height_at(world.x - step, world.y),
		chunk.height_at(world.x, world.y + step) - chunk.height_at(world.x, world.y - step)
	)

	return -rise.normalized() if rise.length() >= WALL_RISE else Vector2.ZERO


static func _drop_group(
	chunk: WildsChunk, terrain: WildsTerrain, foot: Vector2, generator: RandomNumberGenerator
) -> bool:
	var size: float = generator.randf_range(SIZE.x, SIZE.y)
	var chips: int = generator.randi_range(CHIPS.x, CHIPS.y)

	if not _drop(chunk, terrain, WildsFlora.Kind.ROCK, foot, size, generator):
		return false

	for chip in chips:
		var away: Vector2 = Vector2.from_angle(generator.randf() * TAU) * CHIP_REACH
		var chip_size: float = generator.randf_range(CHIP_SIZE.x, CHIP_SIZE.y)

		_drop(
			chunk,
			terrain,
			WildsFlora.Kind.ROCK,
			foot + away * generator.randf_range(0.5, 1.0),
			chip_size,
			generator
		)

	if generator.randf() < BUSH_CHANCE:
		var beside: Vector2 = Vector2.from_angle(generator.randf() * TAU) * CHIP_REACH
		var bush_size: float = generator.randf_range(BUSH_SIZE.x, BUSH_SIZE.y)

		_drop(chunk, terrain, WildsFlora.Kind.BUSH, foot + beside, bush_size, generator)

	return true


static func _drop(
	chunk: WildsChunk,
	terrain: WildsTerrain,
	kind: WildsFlora.Kind,
	spot: Vector2,
	size: float,
	generator: RandomNumberGenerator
) -> bool:
	var turn: float = generator.randf() * TAU
	var world: Vector2 = spot + chunk.area().position

	if not Rect2(Vector2.ZERO, Vector2.ONE * WildsChunk.SIZE).has_point(spot):
		return false

	if not _holds(chunk, terrain, kind, world):
		return false

	WildsFlora.stand(chunk, kind, spot, size, turn)

	if kind == WildsFlora.Kind.ROCK:
		chunk.low_obstacles[spot] = size * ROCK_HEIGHT

	return true


## As regras de WildsFlora para a espécie, lidas na malha do pedaço: a altura exata do terreno, em
## cada pedra, custava mais que o resto da etapa.
static func _holds(
	chunk: WildsChunk, terrain: WildsTerrain, kind: WildsFlora.Kind, world: Vector2
) -> bool:
	var rule: WildsFloraRule = WildsFlora.rules()[kind]
	var water: float

	if chunk.flatness_at(world.x, world.y) < rule.min_flatness:
		return false

	if terrain.flora_share(world.x, world.y, WildsFlora.clearing_start_of(kind)) <= 0.0:
		return false

	if terrain.is_road_at(world.x, world.y, WildsFlora.ROAD_MARGIN_TALL + rule.trunk_radius):
		return false

	if terrain.mountain_share(world.x, world.y) > MOST_MOUNTAIN:
		return false

	water = terrain.water_level_at(world.x, world.y)

	if water == WildsRivers.NO_WATER:
		return true

	# Na margem, que é íngreme, vale também a altura exata (como em WildsFlora).
	return (
		minf(chunk.height_at(world.x, world.y), terrain.height_at(world.x, world.y))
		>= water + WildsFlora.DRY_MARGIN
	)
