class_name WildsFauna
extends RefCounted
## Bichos do mundo gerado: quais nascem em cada pedaço (manadas sorteadas pela semente do pedaço,
## por bioma) e a regra do teto: nunca mais que CAP bichos vivos ao mesmo tempo.

enum Species { COW, HORSE, PIG, ZEBRA }

## Teto de bichos vivos no mundo carregado.
const CAP: int = 48
const HERD_SIZE: Vector2i = Vector2i(2, 5)
const HERD_REACH: float = 9.0
## A manada nasce a pelo menos isto da borda do pedaço.
const HERD_MARGIN: float = 12.0
const DRY_MARGIN: float = 0.3
## Margem além da clareira para o pasto do bicho (18 m) não invadir o anel de mistura.
const CLEARING_MARGIN: float = 10.0
## Folga entre o ponto de nascer e o tronco ou pedra mais perto (além do raio dele): cobre o giro do
## maior bicho no lugar (vaca e cavalo, 2,2 m de comprimento: 1,2 m) com sobra. Mais perto, o
## bicho nasce encostado e não acha passeio livre.
const OBSTACLE_CLEARANCE: float = 1.4
const SPECIES_BY_BIOME: Dictionary[WildsTerrain.Biome, Array] = {
	WildsTerrain.Biome.MEADOW: [Species.COW, Species.HORSE, Species.ZEBRA, Species.ZEBRA],
	WildsTerrain.Biome.FOREST: [Species.PIG, Species.PIG, Species.COW],
	WildsTerrain.Biome.HIGHLAND: [Species.HORSE, Species.ZEBRA],
}
## Chance de um pedaço ter manada, por bioma (o dono quer bastante bicho pelo mapa, 08/12).
const HERD_CHANCE_BY_BIOME: Dictionary[WildsTerrain.Biome, float] = {
	WildsTerrain.Biome.MEADOW: 0.4,
	WildsTerrain.Biome.FOREST: 0.28,
	WildsTerrain.Biome.HIGHLAND: 0.12,
}


## Quantos dos bichos pedidos podem nascer sem passar do teto.
static func admitted_count(alive: int, wanted: int, cap: int = CAP) -> int:
	return clampi(cap - alive, 0, wanted)


## Verdadeiro se `spot` (x, z dentro do pedaço) fica a mais de raio + OBSTACLE_CLEARANCE de cada
## tronco e pedra do pedaço (`obstacles`: x, raio, z, também dentro do pedaço).
static func is_spot_free(spot: Vector2, obstacles: PackedVector3Array) -> bool:
	for obstacle in obstacles:
		if spot.distance_to(Vector2(obstacle.x, obstacle.z)) < obstacle.y + OBSTACLE_CLEARANCE:
			return false

	return true


## Sorteia a manada do pedaço (ou nenhuma) e grava nele a espécie e o ponto de cada bicho.
static func scatter(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var chunk_area: Rect2 = chunk.area()
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var corner: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var inner: float = WildsChunk.SIZE - 2.0 * HERD_MARGIN
	var spot_in_chunk: Vector2
	var center: Vector2
	var biome: WildsTerrain.Biome
	var species_pool: Array
	var species: Species

	if terrain.is_area_cleared(chunk_area, CLEARING_MARGIN):
		return

	generator.seed = WildsSeed.sub_seed(
		terrain.world_seed,
		terrain.floor_index,
		chunk.coords.x,
		chunk.coords.y,
		WildsSeed.Layer.FAUNA
	)
	spot_in_chunk = Vector2(generator.randf(), generator.randf()) * inner
	center = corner + Vector2.ONE * HERD_MARGIN + spot_in_chunk
	biome = terrain.biome_at(center.x, center.y)
	species_pool = SPECIES_BY_BIOME[biome]
	species = species_pool[generator.randi() % species_pool.size()]

	if generator.randf() >= HERD_CHANCE_BY_BIOME[biome]:
		return

	for member in generator.randi_range(HERD_SIZE.x, HERD_SIZE.y):
		var away: Vector2 = Vector2.from_angle(generator.randf() * TAU) * HERD_REACH
		var spot: Vector2 = center + away * generator.randf()
		var height: float = chunk.height_at(spot.x, spot.y)
		var is_dry: bool = height > terrain.water_level_at(spot.x, spot.y) + DRY_MARGIN
		var is_cleared_spot: bool = terrain.is_cleared(spot.x, spot.y, CLEARING_MARGIN)
		var is_free: bool = is_spot_free(spot - corner, chunk.obstacles)

		if is_dry and not is_cleared_spot and is_free:
			chunk.animal_species.append(species)
			chunk.animal_spots.append(Vector3(spot.x, height, spot.y))
