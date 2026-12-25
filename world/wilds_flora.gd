class_name WildsFlora
extends RefCounted
## Espalha as plantas, pedras e frutas de um pedaço do mundo gerado. Cada espécie sorteia com a
## própria semente (WildsSeed.kind_seed), então acrescentar uma espécie não muda o lugar das outras.
## A chance de cada sorteio vingar é a densidade da espécie no bioma daquele ponto (rules); nada
## nasce dentro da água nem em ladeira íngreme demais para a espécie. A fruta vem no modelo da
## planta; chunk.fruit guarda onde está cada planta que dá fruta (para colher depois).
## Espécie miúda de chão e as que enchem a mata vêm repartidas em células (chave de chunk.flora =
## kind_key(espécie, célula)); o resto fica com a chave = espécie. kind_of(chave) devolve a espécie.

enum Kind {
	GRASS,
	GRASS_WISPY,
	FLOWER_SMALL,
	FLOWER_TALL,
	BUSH,
	FLOWER_BUSH,
	BERRY_BUSH,
	BROADLEAF_ROUND,
	BROADLEAF_TALL,
	BROADLEAF_SLIM,
	APPLE_TREE,
	ORANGE_TREE,
	OLD_TREE_WIDE,
	OLD_TREE_TALL,
	BLOOM_TREE,
	PINE_FULL,
	PINE_SLIM,
	PALM,
	ROCK,
	PEBBLE,
	SPIRE_TALL,
	SPIRE_TWIN,
	SPIRE_STUB,
	BROADLEAF_FULL,
	BROADLEAF_WIDE,
	PINE_MEDIUM,
	GRASS_SHORT,
	TIER_TREE_WIDE,
	TIER_TREE_BENT,
}
enum Fruit { APPLE, ORANGE, BERRY }
## Faixa no anel da clareira: NEAR (arbustos, flores, relva) nasce mais perto; FAR (árvores).
enum ClearingBand { NEAR, FAR }

## Células por lado do chão miúdo: grupos de 16 m.
const GROUND_CELLS: int = 4
## Das espécies que enchem a mata: grupos de 32 m. A placa corta e escolhe o detalhe por grupo, e
## num de 64 m vão também as árvores de trás da câmera. Só para as que têm muitas plantas por
## pedaço: nas raras o grupo a mais custa e quase não corta nada.
const FOREST_CELLS: int = 2
const HECTARES_PER_CHUNK: float = WildsChunk.SIZE * WildsChunk.SIZE / 10000.0
## A planta precisa do pé pelo menos isto acima da água.
const DRY_MARGIN: float = 0.25
## Floats até a origem x e z da planta, dentro da transformação do MultiMesh.
const ORIGIN_X: int = 3
const ORIGIN_Z: int = 11
const COMPANION_SCALE: Vector2 = Vector2(0.6, 0.9)
const HEIGHT_STRETCH: Vector2 = Vector2(0.9, 1.15)
const CLEARING_START_BY_BAND: Dictionary[ClearingBand, float] = {
	ClearingBand.NEAR: WildsClearing.FLORA_BUSH_START,
	ClearingBand.FAR: WildsClearing.FLORA_TREE_START,
}
const NEAR_FLORA_KINDS: Dictionary[Kind, ClearingBand] = {
	Kind.GRASS: ClearingBand.NEAR,
	Kind.GRASS_WISPY: ClearingBand.NEAR,
	Kind.GRASS_SHORT: ClearingBand.NEAR,
	Kind.FLOWER_SMALL: ClearingBand.NEAR,
	Kind.FLOWER_TALL: ClearingBand.NEAR,
	Kind.PEBBLE: ClearingBand.NEAR,
	Kind.BUSH: ClearingBand.NEAR,
	Kind.FLOWER_BUSH: ClearingBand.NEAR,
	Kind.BERRY_BUSH: ClearingBand.NEAR,
}
## Folga além da borda da estrada: plantas baixas chegam na beira, troncos ficam um passo atrás.
const ROAD_MARGIN_LOW: float = 1.2
const ROAD_MARGIN_TALL: float = 3.0

static var _rules: Dictionary[Kind, WildsFloraRule] = {}

var _chunk: WildsChunk
var _terrain: WildsTerrain
var _corner: Vector2


func _init(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	_chunk = chunk
	_terrain = terrain
	_corner = Vector2(chunk.coords) * WildsChunk.SIZE


## Regra de cada espécie. Densidades em plantas por hectare: campo, floresta, planalto.
static func rules() -> Dictionary[Kind, WildsFloraRule]:
	if _rules.is_empty():
		_rules = _build_rules()

	return _rules


static func scatter(chunk: WildsChunk, terrain: WildsTerrain) -> void:
	var chunk_area: Rect2 = chunk.area()
	var planter: WildsFlora

	if terrain.clearing != null and terrain.clearing.is_area_without_flora(chunk_area):
		return

	planter = WildsFlora.new(chunk, terrain)

	for kind: Kind in rules():
		planter.scatter_kind(kind)

	for tree: Dictionary in WildsPondTrees.in_chunk(terrain, chunk.coords):
		var spot: Vector2 = tree["world"] - chunk_area.position

		stand(chunk, tree["kind"], spot, tree["size"], tree["turn"], tree["stretch"])

	WildsLedgeRocks.scatter(chunk, terrain)


## Distância fora da pegada da vila a partir da qual a espécie pode nascer no anel de mistura.
static func clearing_start_of(kind: Kind) -> float:
	var band: ClearingBand = NEAR_FLORA_KINDS.get(kind, ClearingBand.FAR)

	return CLEARING_START_BY_BAND[band]


## Acrescenta uma Transform3D (giro em y, escala) no formato do buffer do MultiMesh.
static func append_transform(
	buffer: PackedFloat32Array, origin: Vector3, turn: float, size: Vector3
) -> void:
	var basis: Basis = Basis(Vector3.UP, turn).scaled_local(size)

	(
		buffer
		. append_array(
			[
				basis.x.x,
				basis.y.x,
				basis.z.x,
				origin.x,
				basis.x.y,
				basis.y.y,
				basis.z.y,
				origin.y,
				basis.x.z,
				basis.y.z,
				basis.z.z,
				origin.z,
			]
		)
	)


func scatter_kind(kind: Kind) -> void:
	var rule: WildsFloraRule = rules()[kind]
	var generator: RandomNumberGenerator = _generator_of(WildsSeed.Layer.FLORA, kind)
	var wanted: float = rule.peak_density() * HECTARES_PER_CHUNK
	var draws: int = floori(wanted) + int(generator.randf() < fposmod(wanted, 1.0))
	var plants: PackedFloat32Array = PackedFloat32Array()
	var fruits: PackedFloat32Array = _chunk.fruit.get(rule.fruit, PackedFloat32Array())

	for draw in draws:
		_try_plant(kind, rule, generator, plants, fruits)

	if rule.cells > 1:
		_store_in_cells(kind, plants, rule.cells)
	elif not plants.is_empty():
		_chunk.flora[kind] = plants

	if not fruits.is_empty():
		_chunk.fruit[rule.fruit] = fruits


## Planta posta a dedo (rua, quintal, largo): mesmo modelo, tronco, fruta e detalhe por distância
## das sorteadas. spot: x e z no pedaço; size: a escala dela.
static func stand(
	chunk: WildsChunk, kind: Kind, spot: Vector2, size: float, turn: float, stretch: float = 1.0
) -> void:
	var rule: WildsFloraRule = rules()[kind]
	var world: Vector2 = spot + chunk.area().position
	var foot: float = chunk.height_at(world.x, world.y) - rule.sink * size
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var planter: WildsFlora = WildsFlora.new(chunk, null)

	append_transform(
		buffer, Vector3(spot.x, foot, spot.y), turn, Vector3(size, size * stretch, size)
	)
	planter._store_plants(kind, buffer, rule.cells)

	if rule.trunk_radius > 0.0:
		chunk.obstacles.append(Vector3(spot.x, rule.trunk_radius * size, spot.y))
		chunk.obstacle_feet.append(spot)

	if rule.fruit >= 0:
		var fruits: PackedFloat32Array = chunk.fruit.get(rule.fruit, PackedFloat32Array())

		fruits.append_array(buffer)
		chunk.fruit[rule.fruit] = fruits


## Chave de chunk.flora para a espécie numa célula do pedaço.
static func kind_key(kind: Kind, cell: int) -> int:
	return kind + Kind.size() * (cell + 1)


static func kind_of(key: int) -> Kind:
	return (key % Kind.size()) as Kind


static func _build_rules() -> Dictionary[Kind, WildsFloraRule]:
	var tree_size: Vector2 = Vector2(0.9, 1.5)
	var rules_by_kind: Dictionary[Kind, WildsFloraRule] = {}

	rules_by_kind[Kind.GRASS] = _rule(Vector3(4000, 1200, 700), Vector2(0.8, 1.3))
	rules_by_kind[Kind.GRASS_WISPY] = _rule(Vector3(900, 400, 300), Vector2(0.35, 0.6))
	rules_by_kind[Kind.FLOWER_SMALL] = _rule(Vector3(170, 40, 12), Vector2(0.16, 0.26))
	rules_by_kind[Kind.FLOWER_TALL] = _rule(Vector3(70, 20, 0), Vector2(0.13, 0.2))
	rules_by_kind[Kind.BUSH] = _rule(Vector3(7, 48, 6), Vector2(0.7, 1.3))
	rules_by_kind[Kind.FLOWER_BUSH] = _rule(Vector3(14, 10, 0), Vector2(0.7, 1.2))
	rules_by_kind[Kind.BERRY_BUSH] = _rule(Vector3(9, 20, 2), Vector2(0.8, 1.2))
	rules_by_kind[Kind.BROADLEAF_ROUND] = _rule(Vector3(0.5, 24, 0), tree_size)
	rules_by_kind[Kind.BROADLEAF_TALL] = _rule(Vector3(0.4, 24, 0), tree_size)
	rules_by_kind[Kind.BROADLEAF_SLIM] = _rule(Vector3(0.4, 22, 0), tree_size)
	rules_by_kind[Kind.APPLE_TREE] = _rule(Vector3(1.4, 7, 0), Vector2(1.0, 1.3))
	rules_by_kind[Kind.ORANGE_TREE] = _rule(Vector3(1.4, 5, 0), Vector2(1.0, 1.3))
	rules_by_kind[Kind.OLD_TREE_WIDE] = _rule(Vector3(0.3, 3, 0), Vector2(0.9, 1.2))
	rules_by_kind[Kind.OLD_TREE_TALL] = _rule(Vector3(0.2, 3, 0), Vector2(0.9, 1.2))
	rules_by_kind[Kind.BLOOM_TREE] = _rule(Vector3(1.2, 1.5, 0), Vector2(1.0, 1.5))
	rules_by_kind[Kind.PINE_FULL] = _rule(Vector3(0.4, 22, 4), tree_size)
	rules_by_kind[Kind.PINE_SLIM] = _rule(Vector3(0.4, 22, 5), tree_size)
	rules_by_kind[Kind.PALM] = _rule(Vector3(1.4, 0.5, 0), Vector2(0.8, 1.1))
	rules_by_kind[Kind.ROCK] = _rule(Vector3(4.5, 6, 45), Vector2(0.6, 2.6))
	rules_by_kind[Kind.PEBBLE] = _rule(Vector3(70, 20, 110), Vector2(0.4, 1.1))
	rules_by_kind[Kind.SPIRE_TALL] = _rule(Vector3(1.6, 0, 3), Vector2(0.45, 1.45))
	rules_by_kind[Kind.SPIRE_TWIN] = _rule(Vector3(1.0, 0, 2.5), Vector2(0.5, 1.5))
	rules_by_kind[Kind.SPIRE_STUB] = _rule(Vector3(1.4, 0, 3), Vector2(0.7, 1.3))
	rules_by_kind[Kind.BROADLEAF_FULL] = _rule(Vector3(0.4, 14, 0), tree_size)
	rules_by_kind[Kind.BROADLEAF_WIDE] = _rule(Vector3(0.4, 12, 0), tree_size)
	rules_by_kind[Kind.PINE_MEDIUM] = _rule(Vector3(0.4, 14, 4), tree_size)
	rules_by_kind[Kind.GRASS_SHORT] = _rule(Vector3(650, 320, 220), Vector2(0.32, 0.58))
	rules_by_kind[Kind.TIER_TREE_WIDE] = _rule(Vector3(0.9, 4.0, 0.9), Vector2(0.75, 1.35))
	rules_by_kind[Kind.TIER_TREE_BENT] = _rule(Vector3(0.8, 3.0, 1.1), Vector2(0.75, 1.3))

	rules_by_kind[Kind.GRASS].on_slopes(0.6, 0.0).in_cells(GROUND_CELLS)
	rules_by_kind[Kind.GRASS_WISPY].on_slopes(0.6, 0.0).in_cells(GROUND_CELLS)
	rules_by_kind[Kind.GRASS_SHORT].on_slopes(0.6, 0.0).in_cells(GROUND_CELLS)
	rules_by_kind[Kind.FLOWER_SMALL].in_cells(GROUND_CELLS)
	rules_by_kind[Kind.FLOWER_TALL].in_cells(GROUND_CELLS)
	rules_by_kind[Kind.BUSH].in_cells(FOREST_CELLS)
	rules_by_kind[Kind.BERRY_BUSH].bearing(Fruit.BERRY)
	rules_by_kind[Kind.BROADLEAF_ROUND].in_climate(-0.2, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.BROADLEAF_ROUND].in_cells(FOREST_CELLS)
	rules_by_kind[Kind.BROADLEAF_TALL].in_climate(-0.2, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.BROADLEAF_TALL].in_cells(FOREST_CELLS)
	rules_by_kind[Kind.BROADLEAF_SLIM].in_climate(-0.2, 1.0).with_trunk(0.25)
	rules_by_kind[Kind.BROADLEAF_SLIM].in_cells(FOREST_CELLS)
	rules_by_kind[Kind.BROADLEAF_FULL].in_climate(-0.2, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.BROADLEAF_WIDE].in_climate(-0.2, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.APPLE_TREE].in_climate(-0.6, 0.5).with_trunk(0.25)
	rules_by_kind[Kind.APPLE_TREE].bearing(Fruit.APPLE)
	rules_by_kind[Kind.ORANGE_TREE].in_climate(-0.1, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.ORANGE_TREE].bearing(Fruit.ORANGE)
	rules_by_kind[Kind.OLD_TREE_WIDE].with_trunk(0.7)
	rules_by_kind[Kind.OLD_TREE_TALL].with_trunk(0.7)
	rules_by_kind[Kind.BLOOM_TREE].with_trunk(0.25)
	rules_by_kind[Kind.TIER_TREE_WIDE].in_climate(-0.5, 1.0).with_trunk(0.45)
	rules_by_kind[Kind.TIER_TREE_BENT].in_climate(-0.5, 1.0).with_trunk(0.45)
	rules_by_kind[Kind.PINE_FULL].in_climate(-1.0, 0.05).with_trunk(0.3)
	rules_by_kind[Kind.PINE_FULL].in_cells(FOREST_CELLS)
	rules_by_kind[Kind.PINE_SLIM].in_climate(-1.0, 0.05).with_trunk(0.3)
	rules_by_kind[Kind.PINE_SLIM].in_cells(FOREST_CELLS)
	rules_by_kind[Kind.PINE_MEDIUM].in_climate(-1.0, 0.05).with_trunk(0.3)
	rules_by_kind[Kind.PALM].in_climate(0.3, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.ROCK].on_slopes(0.6, 0.25).with_trunk(1.2).in_clusters(3, 4.5)
	rules_by_kind[Kind.PEBBLE].on_slopes(0.6, 0.02).in_cells(GROUND_CELLS)
	rules_by_kind[Kind.SPIRE_TALL].on_slopes(0.7, 0.2).with_trunk(0.55).in_clusters(3, 3.5)
	rules_by_kind[Kind.SPIRE_TWIN].on_slopes(0.7, 0.2).with_trunk(0.7).in_clusters(2, 3.0)
	rules_by_kind[Kind.SPIRE_STUB].on_slopes(0.7, 0.2).with_trunk(0.5)

	return rules_by_kind


static func _rule(per_hectare: Vector3, scale_range: Vector2) -> WildsFloraRule:
	return WildsFloraRule.new(per_hectare, scale_range)


func _store_plants(kind: Kind, plants: PackedFloat32Array, cells: int) -> void:
	var group: PackedFloat32Array = _chunk.flora.get(kind, PackedFloat32Array())

	if cells > 1:
		_store_in_cells(kind, plants, cells)

		return

	group.append_array(plants)
	_chunk.flora[kind] = group


## Reparte as plantas pela célula do pedaço em que caem (cells por lado).
func _store_in_cells(kind: Kind, plants: PackedFloat32Array, cells: int) -> void:
	var cell_size: float = WildsChunk.SIZE / cells
	@warning_ignore("integer_division")
	var plant_count: int = plants.size() / WildsChunk.TRANSFORM_FLOATS

	for plant_index in plant_count:
		var start: int = plant_index * WildsChunk.TRANSFORM_FLOATS
		var column: int = clampi(floori(plants[start + ORIGIN_X] / cell_size), 0, cells - 1)
		var row: int = clampi(floori(plants[start + ORIGIN_Z] / cell_size), 0, cells - 1)
		var key: int = kind_key(kind, row * cells + column)
		var group: PackedFloat32Array = _chunk.flora.get(key, PackedFloat32Array())

		group.append_array(plants.slice(start, start + WildsChunk.TRANSFORM_FLOATS))
		_chunk.flora[key] = group


func _generator_of(layer: WildsSeed.Layer, kind: Kind) -> RandomNumberGenerator:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()

	generator.seed = WildsSeed.kind_seed(
		_terrain.world_seed, _terrain.floor_index, _chunk.coords, layer, kind
	)

	return generator


func _try_plant(
	kind: Kind,
	rule: WildsFloraRule,
	generator: RandomNumberGenerator,
	plants: PackedFloat32Array,
	fruits: PackedFloat32Array
) -> void:
	var spot: Vector2 = Vector2(generator.randf(), generator.randf()) * WildsChunk.SIZE
	var chance: float = generator.randf()
	var size: float = generator.randf_range(rule.scale.x, rule.scale.y)
	var companions: int = generator.randi_range(0, rule.cluster_size)
	var world: Vector2 = _corner + spot
	var forest_share: float = _terrain.forest_share(world.x, world.y)
	var highland_share: float = _terrain.highland_share(world.x, world.y)
	var temperature: float = _terrain.temperature_at(world.x, world.y)
	var clearing_start: float = clearing_start_of(kind)
	var ring_share: float = _terrain.flora_share(world.x, world.y, clearing_start)
	var density: float = rule.density_at(forest_share, highland_share) * ring_share

	if chance * rule.peak_density() >= density:
		return

	if temperature < rule.temperature.x or temperature > rule.temperature.y:
		return

	_plant(rule, Vector3(spot.x, size, spot.y), clearing_start, generator, [plants, fruits])

	for companion in companions:
		var away: Vector2 = Vector2.from_angle(generator.randf() * TAU) * rule.cluster_reach
		var near: Vector2 = spot + away * generator.randf_range(0.35, 1.0)
		var near_size: float = size * generator.randf_range(COMPANION_SCALE.x, COMPANION_SCALE.y)

		_plant(
			rule, Vector3(near.x, near_size, near.y), clearing_start, generator, [plants, fruits]
		)


## place: x e z no pedaço, tamanho em y. buffers = [plantas, frutas].
func _plant(
	rule: WildsFloraRule,
	place: Vector3,
	clearing_start: float,
	generator: RandomNumberGenerator,
	buffers: Array[PackedFloat32Array]
) -> void:
	var turn: float = generator.randf() * TAU
	var stretch: float = generator.randf_range(HEIGHT_STRETCH.x, HEIGHT_STRETCH.y)
	var spot: Vector2 = Vector2(place.x, place.z)
	var world: Vector2 = _corner + spot
	var road_margin: float = (
		ROAD_MARGIN_TALL + rule.trunk_radius if rule.trunk_radius > 0.0 else ROAD_MARGIN_LOW
	)
	var height: float
	var foot: Vector3
	var size: Vector3

	if not Rect2(Vector2.ZERO, Vector2.ONE * WildsChunk.SIZE).has_point(spot):
		return

	if _terrain.flora_share(world.x, world.y, clearing_start) <= 0.0:
		return

	if _terrain.is_road_at(world.x, world.y, road_margin):
		return

	height = _chunk.height_at(world.x, world.y)

	if not _is_dry(world, height):
		return

	if _chunk.flatness_at(world.x, world.y) < rule.min_flatness:
		return

	foot = Vector3(place.x, height - rule.sink * place.y, place.z)
	size = Vector3(place.y, place.y * stretch, place.y)
	append_transform(buffers[0], foot, turn, size)

	if rule.trunk_radius > 0.0:
		_chunk.obstacles.append(Vector3(place.x, rule.trunk_radius * place.y, place.z))
		_chunk.obstacle_feet.append(spot)

	if rule.fruit >= 0:
		append_transform(buffers[1], foot, turn, size)


## O pé fica acima da água. Na margem, que é íngreme, vale a altura exata e não a da malha.
func _is_dry(world: Vector2, mesh_height: float) -> bool:
	var water: float = _terrain.water_level_at(world.x, world.y)

	if water == WildsRivers.NO_WATER:
		return true

	return minf(mesh_height, _terrain.height_at(world.x, world.y)) >= water + DRY_MARGIN
