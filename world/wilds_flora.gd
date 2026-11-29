class_name WildsFlora
extends RefCounted
## Espalha as plantas, pedras e frutas de um pedaço do mundo gerado. Cada espécie sorteia com a
## própria semente (WildsSeed.kind_seed), então acrescentar uma espécie não muda o lugar das outras.
## A chance de cada sorteio vingar é a densidade da espécie no bioma daquele ponto (rules); nada
## nasce dentro da água nem em ladeira íngreme demais para a espécie.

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
}
enum Fruit { APPLE, ORANGE, BERRY }

const HECTARES_PER_CHUNK: float = WildsChunk.SIZE * WildsChunk.SIZE / 10000.0
## A planta precisa do pé pelo menos isto acima da água.
const DRY_MARGIN: float = 0.25
## Frutas penduram do alto da copa para baixo até aqui (y da direção, -1 a 1).
const LOWEST_FRUIT: float = -0.35
const COMPANION_SCALE: Vector2 = Vector2(0.45, 0.85)
const HEIGHT_STRETCH: Vector2 = Vector2(0.9, 1.15)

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
	var planter: WildsFlora = WildsFlora.new(chunk, terrain)

	for kind: Kind in rules():
		planter.scatter_kind(kind)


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
	var fruit_generator: RandomNumberGenerator = _generator_of(WildsSeed.Layer.FRUIT, kind)
	var wanted: float = rule.peak_density() * HECTARES_PER_CHUNK
	var draws: int = floori(wanted) + int(generator.randf() < fposmod(wanted, 1.0))
	var plants: PackedFloat32Array = PackedFloat32Array()
	var fruits: PackedFloat32Array = _chunk.fruit.get(rule.fruit, PackedFloat32Array())

	for draw in draws:
		_try_plant(rule, [generator, fruit_generator], plants, fruits)

	if not plants.is_empty():
		_chunk.flora[kind] = plants

	if not fruits.is_empty():
		_chunk.fruit[rule.fruit] = fruits


static func _build_rules() -> Dictionary[Kind, WildsFloraRule]:
	var apple_crown: Array[Vector3] = [Vector3(0.0, 3.9, 0.0), Vector3(0.85, 1.15, 0.85)]
	var orange_crown: Array[Vector3] = [Vector3(0.0, 4.7, 0.0), Vector3(1.2, 1.4, 1.2)]
	var berry_crown: Array[Vector3] = [Vector3(0.0, 0.62, 0.0), Vector3(0.8, 0.55, 0.8)]
	var tree_size: Vector2 = Vector2(0.9, 1.5)
	var rules_by_kind: Dictionary[Kind, WildsFloraRule] = {}

	rules_by_kind[Kind.GRASS] = _rule(Vector3(2600, 900, 500), Vector2(0.9, 1.9))
	rules_by_kind[Kind.GRASS_WISPY] = _rule(Vector3(700, 320, 260), Vector2(0.8, 1.5))
	rules_by_kind[Kind.FLOWER_SMALL] = _rule(Vector3(170, 40, 12), Vector2(0.35, 0.6))
	rules_by_kind[Kind.FLOWER_TALL] = _rule(Vector3(70, 20, 0), Vector2(0.3, 0.5))
	rules_by_kind[Kind.BUSH] = _rule(Vector3(10, 48, 6), Vector2(0.7, 1.3))
	rules_by_kind[Kind.FLOWER_BUSH] = _rule(Vector3(14, 10, 0), Vector2(0.7, 1.2))
	rules_by_kind[Kind.BERRY_BUSH] = _rule(Vector3(9, 20, 2), Vector2(0.8, 1.2))
	rules_by_kind[Kind.BROADLEAF_ROUND] = _rule(Vector3(1.2, 24, 0), tree_size)
	rules_by_kind[Kind.BROADLEAF_TALL] = _rule(Vector3(1.0, 24, 0), tree_size)
	rules_by_kind[Kind.BROADLEAF_SLIM] = _rule(Vector3(1.0, 22, 0), tree_size)
	rules_by_kind[Kind.APPLE_TREE] = _rule(Vector3(3.0, 7, 0), Vector2(1.0, 1.4))
	rules_by_kind[Kind.ORANGE_TREE] = _rule(Vector3(3.0, 5, 0), Vector2(0.9, 1.2))
	rules_by_kind[Kind.OLD_TREE_WIDE] = _rule(Vector3(0.3, 3, 0), Vector2(0.9, 1.2))
	rules_by_kind[Kind.OLD_TREE_TALL] = _rule(Vector3(0.2, 3, 0), Vector2(0.9, 1.2))
	rules_by_kind[Kind.BLOOM_TREE] = _rule(Vector3(2.2, 1.5, 0), Vector2(1.0, 1.5))
	rules_by_kind[Kind.PINE_FULL] = _rule(Vector3(0.4, 22, 4), tree_size)
	rules_by_kind[Kind.PINE_SLIM] = _rule(Vector3(0.4, 22, 5), tree_size)
	rules_by_kind[Kind.PALM] = _rule(Vector3(3.5, 0.5, 0), Vector2(0.8, 1.1))
	rules_by_kind[Kind.ROCK] = _rule(Vector3(5, 6, 45), Vector2(0.6, 1.8))
	rules_by_kind[Kind.PEBBLE] = _rule(Vector3(70, 20, 110), Vector2(0.08, 0.22))
	rules_by_kind[Kind.SPIRE_TALL] = _rule(Vector3(5.5, 0, 3), Vector2(0.6, 1.6))
	rules_by_kind[Kind.SPIRE_TWIN] = _rule(Vector3(4, 0, 2.5), Vector2(0.6, 1.5))
	rules_by_kind[Kind.SPIRE_STUB] = _rule(Vector3(5, 0, 3), Vector2(0.5, 1.3))

	rules_by_kind[Kind.GRASS].on_slopes(0.6, 0.0)
	rules_by_kind[Kind.GRASS_WISPY].on_slopes(0.6, 0.0)
	rules_by_kind[Kind.BERRY_BUSH].bearing(Fruit.BERRY, 16, berry_crown[0], berry_crown[1])
	rules_by_kind[Kind.BROADLEAF_ROUND].in_climate(-0.2, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.BROADLEAF_TALL].in_climate(-0.2, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.BROADLEAF_SLIM].in_climate(-0.2, 1.0).with_trunk(0.25)
	rules_by_kind[Kind.APPLE_TREE].in_climate(-0.6, 0.5).with_trunk(0.25)
	rules_by_kind[Kind.APPLE_TREE].bearing(Fruit.APPLE, 12, apple_crown[0], apple_crown[1])
	rules_by_kind[Kind.ORANGE_TREE].in_climate(-0.1, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.ORANGE_TREE].bearing(Fruit.ORANGE, 14, orange_crown[0], orange_crown[1])
	rules_by_kind[Kind.OLD_TREE_WIDE].with_trunk(0.7)
	rules_by_kind[Kind.OLD_TREE_TALL].with_trunk(0.7)
	rules_by_kind[Kind.BLOOM_TREE].with_trunk(0.25)
	rules_by_kind[Kind.PINE_FULL].in_climate(-1.0, 0.05).with_trunk(0.3)
	rules_by_kind[Kind.PINE_SLIM].in_climate(-1.0, 0.05).with_trunk(0.3)
	rules_by_kind[Kind.PALM].in_climate(0.3, 1.0).with_trunk(0.3)
	rules_by_kind[Kind.ROCK].on_slopes(0.35, 0.25).with_trunk(1.2)
	rules_by_kind[Kind.PEBBLE].on_slopes(0.35, 0.3)
	rules_by_kind[Kind.SPIRE_TALL].on_slopes(0.7, 0.2).with_trunk(0.55).in_clusters(3, 3.5)
	rules_by_kind[Kind.SPIRE_TWIN].on_slopes(0.7, 0.2).with_trunk(0.7).in_clusters(2, 3.0)
	rules_by_kind[Kind.SPIRE_STUB].on_slopes(0.7, 0.2).with_trunk(0.5)

	return rules_by_kind


static func _rule(per_hectare: Vector3, scale_range: Vector2) -> WildsFloraRule:
	return WildsFloraRule.new(per_hectare, scale_range)


func _generator_of(layer: WildsSeed.Layer, kind: Kind) -> RandomNumberGenerator:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()

	generator.seed = WildsSeed.kind_seed(
		_terrain.world_seed, _terrain.floor_index, _chunk.coords, layer, kind
	)

	return generator


## Um sorteio: generators = [o da planta, o das frutas dela].
func _try_plant(
	rule: WildsFloraRule,
	generators: Array[RandomNumberGenerator],
	plants: PackedFloat32Array,
	fruits: PackedFloat32Array
) -> void:
	var generator: RandomNumberGenerator = generators[0]
	var spot: Vector2 = Vector2(generator.randf(), generator.randf()) * WildsChunk.SIZE
	var chance: float = generator.randf()
	var size: float = generator.randf_range(rule.scale.x, rule.scale.y)
	var companions: int = generator.randi_range(0, rule.cluster_size)
	var world: Vector2 = _corner + spot
	var forest_share: float = _terrain.forest_share(world.x, world.y)
	var highland_share: float = _terrain.highland_share(world.x, world.y)
	var temperature: float = _terrain.temperature_at(world.x, world.y)

	if chance * rule.peak_density() >= rule.density_at(forest_share, highland_share):
		return

	if temperature < rule.temperature.x or temperature > rule.temperature.y:
		return

	_plant(rule, Vector3(spot.x, size, spot.y), generators, [plants, fruits])

	for companion in companions:
		var away: Vector2 = Vector2.from_angle(generator.randf() * TAU) * rule.cluster_reach
		var near: Vector2 = spot + away * generator.randf_range(0.35, 1.0)
		var near_size: float = size * generator.randf_range(COMPANION_SCALE.x, COMPANION_SCALE.y)

		_plant(rule, Vector3(near.x, near_size, near.y), generators, [plants, fruits])


## place: x e z no pedaço, tamanho em y. buffers = [plantas, frutas].
func _plant(
	rule: WildsFloraRule,
	place: Vector3,
	generators: Array[RandomNumberGenerator],
	buffers: Array[PackedFloat32Array]
) -> void:
	var generator: RandomNumberGenerator = generators[0]
	var turn: float = generator.randf() * TAU
	var stretch: float = generator.randf_range(HEIGHT_STRETCH.x, HEIGHT_STRETCH.y)
	var spot: Vector2 = Vector2(place.x, place.z)
	var world: Vector2 = _corner + spot
	var height: float
	var foot: Vector3

	if not Rect2(Vector2.ZERO, Vector2.ONE * WildsChunk.SIZE).has_point(spot):
		return

	height = _chunk.height_at(world.x, world.y)

	if not _is_dry(world, height):
		return

	if _chunk.flatness_at(world.x, world.y) < rule.min_flatness:
		return

	foot = Vector3(place.x, height - rule.sink * place.y, place.z)
	append_transform(buffers[0], foot, turn, Vector3(place.y, place.y * stretch, place.y))

	if rule.trunk_radius > 0.0:
		_chunk.obstacles.append(Vector3(place.x, rule.trunk_radius * place.y, place.z))

	if rule.fruit >= 0:
		_hang_fruit(rule, foot, place.y, [generators[1], buffers[1]])


## O pé fica acima da água. Na margem, que é íngreme, vale a altura exata e não a da malha.
func _is_dry(world: Vector2, mesh_height: float) -> bool:
	var water: float = _terrain.water_level_at(world.x, world.y)

	if water == WildsRivers.NO_WATER:
		return true

	return minf(mesh_height, _terrain.height_at(world.x, world.y)) >= water + DRY_MARGIN


## hanging = [gerador das frutas, buffer das frutas].
func _hang_fruit(rule: WildsFloraRule, foot: Vector3, size: float, hanging: Array) -> void:
	var generator: RandomNumberGenerator = hanging[0]
	var fruits: PackedFloat32Array = hanging[1]

	for fruit_index in rule.fruit_count:
		var around: float = generator.randf() * TAU
		var up: float = generator.randf_range(LOWEST_FRUIT, 0.9)
		var flat: float = sqrt(1.0 - up * up)
		var outward: Vector3 = Vector3(cos(around) * flat, up, sin(around) * flat)
		var at: Vector3 = foot + (rule.canopy_center + outward * rule.canopy_radius) * size

		append_transform(fruits, at, around, Vector3.ONE)
