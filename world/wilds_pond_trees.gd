class_name WildsPondTrees
extends RefCounted
## Bosquetes de outono em volta das lagoas: árvores finas e novas, amarelas e laranja, em grupos na
## beira. A mesma conta serve à árvore de perto (WildsFlora) e à placa de longe (WildsImpostors).
##
## Quem pinta é o shader (art/shaders/autumn_grove.gdshaderinc), que conhece a árvore pela forma:
## nenhuma outra passa de WildsFlora.HEIGHT_STRETCH, e estas são mais esticadas que isso.

const KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.BROADLEAF_SLIM,
	WildsFlora.Kind.BROADLEAF_TALL,
	WildsFlora.Kind.BROADLEAF_ROUND,
]
const GROUPS: Vector2i = Vector2i(5, 8)
const TREES_PER_GROUP: Vector2i = Vector2i(3, 7)
## Metros entre o meio do grupo e as árvores dele.
const GROUP_REACH: float = 9.0
## Onde o meio do grupo cai, em partes da distância do centro à borda de fora da margem.
const SHORE: Vector2 = Vector2(0.72, 1.12)
const SIZE: Vector2 = Vector2(0.5, 0.85)
## Altura e cor da copa formam duas a quatro massas visuais. A largura, o pé e a espécie
## permanecem os mesmos: cada árvore continua com o tronco/obstáculo original.
const STRETCH: Vector2 = Vector2(1.25, 1.57)
const ORIGINAL_STRETCH: Vector2 = Vector2(1.3, 1.45)
const MASS_COUNT: Vector2i = Vector2i(2, 4)
const MEMBER_VARIATION: float = 0.22
## Numa mata fechada o grupo não se veria: só entra onde a mata é menos que isto.
const MOST_FOREST: float = 0.55
## Aguentam mais frio que as árvores de folha larga da mata, como a bétula; só falta no mais gelado.
const COLDEST: float = -0.85
## A maior distância do centro de uma lagoa a uma árvore dela.
const REACH: float = WildsRivers.LAKE_RADIUS.y * WildsRivers.BANK_REACH * 1.12 + GROUP_REACH


## As árvores com o pé neste pedaço: kind, world, size, turn, stretch e ground_y de cada uma.
static func in_chunk(terrain: WildsTerrain, coords: Vector2i) -> Array[Dictionary]:
	var trees: Array[Dictionary] = []
	var area: Rect2 = Rect2(Vector2(coords) * WildsChunk.SIZE, Vector2.ONE * WildsChunk.SIZE)

	for pond: Vector3 in ponds_in(terrain, area.grow(REACH)):
		_add_around(terrain, pond, area, trees)

	return trees


## As lagoas com o centro na área: x e z do centro, raio em z. No rio são trechos sem comprimento.
static func ponds_in(terrain: WildsTerrain, area: Rect2) -> PackedVector3Array:
	var ponds: PackedVector3Array = PackedVector3Array()
	var strips: PackedFloat32Array = terrain.rivers.water_strips_in(area)

	for start in range(0, strips.size(), WildsRivers.STRIP_FLOATS):
		if strips[start] == strips[start + 2] and strips[start + 1] == strips[start + 3]:
			ponds.append(Vector3(strips[start], strips[start + 1], strips[start + 4]))

	return ponds


## pond: x e z do centro, raio em z. O sorteio é da lagoa, igual para todo pedaço que ela toca.
static func _add_around(
	terrain: WildsTerrain, pond: Vector3, area: Rect2, trees: Array[Dictionary]
) -> void:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var center: Vector2 = Vector2(pond.x, pond.y)

	generator.seed = WildsSeed.kind_seed(
		terrain.world_seed, terrain.floor_index, Vector2i(center), WildsSeed.Layer.POND_TREES, 0
	)

	# A composição é derivada de outra chave, nunca consumindo os sorteios existentes
	# de quantidade, posição, espécie, largura ou rotação da árvore.
	var mass_seed: int = WildsSeed.kind_seed(
		terrain.world_seed, terrain.floor_index, Vector2i(center), WildsSeed.Layer.POND_TREES, 1
	)
	var masses: int = MASS_COUNT.x + posmod(mass_seed, MASS_COUNT.y - MASS_COUNT.x + 1)
	var phase: float = float(posmod(mass_seed, 2048)) * TAU / 2048.0

	for group in generator.randi_range(GROUPS.x, GROUPS.y):
		var toward: Vector2 = Vector2.from_angle(generator.randf() * TAU)
		var mass: float = _mass_height(toward.angle(), masses, phase)
		var bank: float = (
			pond.z * WildsRivers.BANK_REACH * WildsRiverFlow.pond_reach(toward, center)
		)
		var middle: Vector2 = center + toward * bank * generator.randf_range(SHORE.x, SHORE.y)

		for tree in generator.randi_range(TREES_PER_GROUP.x, TREES_PER_GROUP.y):
			var away: Vector2 = Vector2.from_angle(generator.randf() * TAU) * GROUP_REACH
			var found: Dictionary = {
				"kind": KINDS[generator.randi() % KINDS.size()],
				"world": middle + away * sqrt(generator.randf()),
				"size": generator.randf_range(SIZE.x, SIZE.y),
				"turn": generator.randf() * TAU,
				"stretch": generator.randf_range(ORIGINAL_STRETCH.x, ORIGINAL_STRETCH.y),
			}

			if area.has_point(found["world"]) and _holds(terrain, found):
				found["stretch"] = _grove_stretch(mass, found["stretch"])
				trees.append(found)


## Copa alta no centro de uma massa, baixa entre massas. O desenho no bosque muda só no
## eixo vertical e no tom outonal (que o shader lê da própria proporção da árvore).
static func _mass_height(angle: float, masses: int, phase: float) -> float:
	return smoothstep(-0.65, 0.72, cos(angle * float(masses) + phase))


static func _grove_stretch(mass: float, original: float) -> float:
	var member: float = inverse_lerp(ORIGINAL_STRETCH.x, ORIGINAL_STRETCH.y, original)
	return lerpf(STRETCH.x, STRETCH.y, lerpf(mass, member, MEMBER_VARIATION))


static func _holds(terrain: WildsTerrain, tree: Dictionary) -> bool:
	var world: Vector2 = tree["world"]
	var kind: WildsFlora.Kind = tree["kind"]

	var rule: WildsFloraRule = WildsFlora.rules()[kind]
	var forest_share: float = terrain.forest_share(world.x, world.y)
	var highland_share: float = terrain.highland_share(world.x, world.y)
	var temperature: float = terrain.temperature_at(world.x, world.y)

	if forest_share > MOST_FOREST or rule.density_at(forest_share, highland_share) <= 0.0:
		return false

	if temperature < COLDEST or temperature > rule.temperature.y:
		return false

	tree["ground_y"] = WildsImpostors.ground_height_if_valid(terrain, world, kind)

	return not is_nan(tree["ground_y"])
