class_name WildsImpostors
extends RefCounted
## Regras puras dos impostores de árvores distantes no horizonte (até 2,8 km).
## Usa a mesma semente e sequência de sorteio de WildsFlora.scatter_kind, então cada impostor nasce
## no mesmo ponto (x, z) e com a mesma espécie e escala da árvore real. Nos anéis mais longes pula
## sorteios em passos fixos (stride) compensando na largura para manter o volume da floresta.

const ATLAS_PATH: String = "res://art/wilds/tree_impostors.png"
const METRICS_PATH: String = "res://art/wilds/tree_impostors.json"
const ATLAS_COLUMNS: int = 4
const ATLAS_ROWS: int = 4
const CELL_PIXELS: int = 256
## Faixa em metros onde o impostor aparece (cruza com o sumiço da árvore real em 280..320 m).
const FADE_IN_START: float = 265.0
const FADE_IN_END: float = 310.0
## Faixa em metros onde o impostor some na névoa do horizonte (visível além de 2,5 km).
const FADE_OUT_START: float = 2450.0
const FADE_OUT_END: float = 2800.0
## Grade e afundamento do relevo distante (espelham WildsHorizon.CELL e WildsHorizon.SINK).
const HORIZON_CELL: float = 32.0
const HORIZON_SINK: float = 2.5
## 12 floats do Transform3D + 4 floats do INSTANCE_CUSTOM no buffer do MultiMesh.
const FLOATS_PER_INSTANCE: int = 16
## Anéis de subamostragem: perto 100% das árvores, longe menos instâncias e um pouco mais cheias.
const NEAR_RING_END: float = 800.0
const MID_RING_END: float = 1600.0
const RING_STRIDES: PackedInt32Array = [1, 2, 4]
const RING_SCALE_BOOSTS: PackedFloat32Array = [1.0, 1.18, 1.35]
## Ordem das espécies de árvore no atlas (índice = célula 0..15 em 4 colunas x 4 linhas).
const TREE_KINDS: Array[WildsFlora.Kind] = [
	WildsFlora.Kind.BROADLEAF_ROUND,
	WildsFlora.Kind.BROADLEAF_TALL,
	WildsFlora.Kind.BROADLEAF_SLIM,
	WildsFlora.Kind.APPLE_TREE,
	WildsFlora.Kind.ORANGE_TREE,
	WildsFlora.Kind.OLD_TREE_WIDE,
	WildsFlora.Kind.OLD_TREE_TALL,
	WildsFlora.Kind.BLOOM_TREE,
	WildsFlora.Kind.PINE_FULL,
	WildsFlora.Kind.PINE_SLIM,
	WildsFlora.Kind.PALM,
	WildsFlora.Kind.BROADLEAF_FULL,
	WildsFlora.Kind.BROADLEAF_WIDE,
	WildsFlora.Kind.PINE_MEDIUM,
	WildsFlora.Kind.TIER_TREE_WIDE,
	WildsFlora.Kind.TIER_TREE_BENT,
]
const SLOT_BY_KIND: Dictionary[WildsFlora.Kind, int] = {
	WildsFlora.Kind.BROADLEAF_ROUND: 0,
	WildsFlora.Kind.BROADLEAF_TALL: 1,
	WildsFlora.Kind.BROADLEAF_SLIM: 2,
	WildsFlora.Kind.APPLE_TREE: 3,
	WildsFlora.Kind.ORANGE_TREE: 4,
	WildsFlora.Kind.OLD_TREE_WIDE: 5,
	WildsFlora.Kind.OLD_TREE_TALL: 6,
	WildsFlora.Kind.BLOOM_TREE: 7,
	WildsFlora.Kind.PINE_FULL: 8,
	WildsFlora.Kind.PINE_SLIM: 9,
	WildsFlora.Kind.PALM: 10,
	WildsFlora.Kind.BROADLEAF_FULL: 11,
	WildsFlora.Kind.BROADLEAF_WIDE: 12,
	WildsFlora.Kind.PINE_MEDIUM: 13,
	WildsFlora.Kind.TIER_TREE_WIDE: 14,
	WildsFlora.Kind.TIER_TREE_BENT: 15,
}
## Métricas padrão (x = lado em metros da célula quadrada, y = deslocamento da base em metros)
## caso o json gerado pelo baker ainda não exista.
const DEFAULT_METRICS_BY_KIND: Dictionary[WildsFlora.Kind, Vector2] = {
	WildsFlora.Kind.BROADLEAF_ROUND: Vector2(9.5, -0.2),
	WildsFlora.Kind.BROADLEAF_TALL: Vector2(10.5, -0.2),
	WildsFlora.Kind.BROADLEAF_SLIM: Vector2(9.5, -0.2),
	WildsFlora.Kind.APPLE_TREE: Vector2(8.5, -0.2),
	WildsFlora.Kind.ORANGE_TREE: Vector2(8.5, -0.2),
	WildsFlora.Kind.OLD_TREE_WIDE: Vector2(12.0, -0.25),
	WildsFlora.Kind.OLD_TREE_TALL: Vector2(13.0, -0.25),
	WildsFlora.Kind.BLOOM_TREE: Vector2(9.5, -0.2),
	WildsFlora.Kind.PINE_FULL: Vector2(11.5, -0.2),
	WildsFlora.Kind.PINE_SLIM: Vector2(11.5, -0.2),
	WildsFlora.Kind.PALM: Vector2(10.5, -0.2),
	WildsFlora.Kind.BROADLEAF_FULL: Vector2(9.5, -0.2),
	WildsFlora.Kind.BROADLEAF_WIDE: Vector2(9.5, -0.2),
	WildsFlora.Kind.PINE_MEDIUM: Vector2(11.0, -0.2),
	WildsFlora.Kind.TIER_TREE_WIDE: Vector2(11.0, -0.3),
	WildsFlora.Kind.TIER_TREE_BENT: Vector2(11.0, -0.3),
}

static var _cached_metrics: Dictionary[WildsFlora.Kind, Vector2] = {}


## Índice do anel (0 perto, 1 médio, 2 longe) para a distância em metros até o foco.
static func ring_for_distance(distance: float) -> int:
	if distance <= NEAR_RING_END:
		return 0

	if distance <= MID_RING_END:
		return 1

	return 2


static func stride_for_ring(ring: int) -> int:
	var clamped: int = clampi(ring, 0, RING_STRIDES.size() - 1)

	return RING_STRIDES[clamped]


static func scale_boost_for_ring(ring: int) -> float:
	var clamped: int = clampi(ring, 0, RING_SCALE_BOOSTS.size() - 1)

	return RING_SCALE_BOOSTS[clamped]


## Altura exata da superficie triangular do WildsHorizon em (x, z), ja descontando SINK.
## Usa a mesma grade global do horizonte, o mesmo raw_height nos cantos e a mesma diagonal
## ((0,0)-(1,0)-(0,1) para u + v <= 1; (1,0)-(1,1)-(0,1) para u + v > 1).
static func horizon_surface_height(
	terrain: WildsTerrain,
	x: float,
	z: float,
	cell: float = HORIZON_CELL,
	sink: float = HORIZON_SINK
) -> float:
	return _surface_at(terrain, x, z, cell, sink, {})


static func _surface_at(
	terrain: WildsTerrain,
	x: float,
	z: float,
	cell: float,
	sink: float,
	corners: Dictionary[Vector2i, float]
) -> float:
	var grid_x: float = x / cell
	var grid_z: float = z / cell
	var cell_x: int = floori(grid_x)
	var cell_z: int = floori(grid_z)
	var u: float = grid_x - float(cell_x)
	var v: float = grid_z - float(cell_z)
	var corner: Vector2i = Vector2i(cell_x, cell_z)
	var h10: float = _corner_height(terrain, corner + Vector2i.RIGHT, cell, corners)
	var h01: float = _corner_height(terrain, corner + Vector2i.DOWN, cell, corners)
	var surface: float

	if u + v <= 1.0:
		var h00: float = _corner_height(terrain, corner, cell, corners)

		surface = h00 + (h10 - h00) * u + (h01 - h00) * v
	else:
		var h11: float = _corner_height(terrain, corner + Vector2i.ONE, cell, corners)

		surface = h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)

	return surface - sink


## O horizonte de um pedaço tem poucos cantos, embora possa haver dezenas de árvores.
## O dicionário pertence só a essa chamada (um relevo, uma grade e uma thread).
static func _corner_height(
	terrain: WildsTerrain, corner: Vector2i, cell: float, stored: Dictionary[Vector2i, float]
) -> float:
	if not stored.has(corner):
		stored[corner] = terrain.raw_height(float(corner.x) * cell, float(corner.y) * cell)

	return stored[corner]


## Altura do chao visivel sob o impostor: terreno exato dentro do furo dos pedacos carregados,
## superficie triangular do WildsHorizon fora dele.
static func seated_ground_height(
	exact_y: float, horizon_y: float, distance_to_focus: float, hole_radius: float
) -> float:
	if distance_to_focus < hole_radius:
		return exact_y

	return horizon_y


## Cópia das métricas (lado da célula e base) lidas do json do baker; segura para outra thread.
static func metrics_snapshot() -> Dictionary[WildsFlora.Kind, Vector2]:
	if _cached_metrics.is_empty():
		_cached_metrics = _load_metrics()

	return _cached_metrics.duplicate()


## Lista estruturada das árvores impostoras num pedaço (1 em cada stride).
static func trees_in_chunk(
	terrain: WildsTerrain, coords: Vector2i, stride: int = 1
) -> Array[Dictionary]:
	var trees: Array[Dictionary] = []
	var corner: Vector2 = Vector2(coords) * WildsChunk.SIZE
	var chunk_area: Rect2 = Rect2(corner, Vector2.ONE * WildsChunk.SIZE)
	var flora_rules: Dictionary[WildsFlora.Kind, WildsFloraRule]
	var corners: Dictionary[Vector2i, float] = {}

	if terrain.clearing != null and terrain.clearing.is_area_without_flora(chunk_area):
		return trees

	flora_rules = WildsFlora.rules()

	for kind: WildsFlora.Kind in TREE_KINDS:
		var rule: WildsFloraRule = flora_rules[kind]

		_sample_kind_into_list(terrain, coords, kind, rule, stride, trees)

	for tree: Dictionary in WildsPondTrees.in_chunk(terrain, coords):
		trees.append(tree)

	for tree in trees:
		_seat(terrain, tree, corners)

	return trees


## Acrescenta os impostores de um pedaço direto no buffer do MultiMesh, relativos a tile_origin.
static func append_chunk_instances(
	buffer: PackedFloat32Array,
	terrain: WildsTerrain,
	coords: Vector2i,
	tile_origin: Vector2,
	ring: int,
	metrics: Dictionary[WildsFlora.Kind, Vector2]
) -> void:
	var stride: int = stride_for_ring(ring)
	var scale_boost: float = scale_boost_for_ring(ring)

	for tree: Dictionary in trees_in_chunk(terrain, coords, stride):
		_append_tree_instance(buffer, tree, tile_origin, scale_boost, metrics)


static func _sample_kind_into_list(
	terrain: WildsTerrain,
	coords: Vector2i,
	kind: WildsFlora.Kind,
	rule: WildsFloraRule,
	stride: int,
	trees: Array[Dictionary]
) -> void:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var wanted: float = rule.peak_density() * WildsFlora.HECTARES_PER_CHUNK
	var draws: int
	var corner: Vector2 = Vector2(coords) * WildsChunk.SIZE
	var clearing_start: float = WildsFlora.clearing_start_of(kind)

	generator.seed = WildsSeed.kind_seed(
		terrain.world_seed, terrain.floor_index, coords, WildsSeed.Layer.FLORA, kind
	)
	draws = floori(wanted) + int(generator.randf() < fposmod(wanted, 1.0))

	for draw in draws:
		var candidate: Dictionary = _draw_tree_candidate(
			terrain, corner, rule, clearing_start, generator
		)
		var ground_y: float

		if candidate.is_empty():
			continue

		if stride > 1 and draw % stride != 0:
			continue

		ground_y = ground_height_if_valid(terrain, candidate["world"], kind)

		if is_nan(ground_y):
			continue

		candidate["ground_y"] = ground_y
		candidate["kind"] = kind
		trees.append(candidate)


## Completa a árvore com o que a placa pede: a altura do horizonte ali, a célula e o afundamento.
static func _seat(
	terrain: WildsTerrain, tree: Dictionary, corners: Dictionary[Vector2i, float]
) -> void:
	var kind: WildsFlora.Kind = tree["kind"]

	tree["horizon_y"] = _surface_at(
		terrain, tree["world"].x, tree["world"].y, HORIZON_CELL, HORIZON_SINK, corners
	)
	tree["slot"] = SLOT_BY_KIND[kind]
	tree["sink"] = WildsFlora.rules()[kind].sink


## Consome exatamente a mesma sequência de aleatórios de WildsFlora._try_plant + _plant.
static func _draw_tree_candidate(
	terrain: WildsTerrain,
	corner: Vector2,
	rule: WildsFloraRule,
	clearing_start: float,
	generator: RandomNumberGenerator
) -> Dictionary:
	var spot: Vector2 = Vector2(generator.randf(), generator.randf()) * WildsChunk.SIZE
	var chance: float = generator.randf()
	var size: float = generator.randf_range(rule.scale.x, rule.scale.y)
	@warning_ignore("unused_variable")
	var companions: int = generator.randi_range(0, rule.cluster_size)
	var world: Vector2 = corner + spot
	var forest_share: float = terrain.forest_share(world.x, world.y)
	var highland_share: float = terrain.highland_share(world.x, world.y)
	var temperature: float = terrain.temperature_at(world.x, world.y)
	var ring_share: float = terrain.flora_share(world.x, world.y, clearing_start)
	var density: float = rule.density_at(forest_share, highland_share) * ring_share
	var turn: float
	var stretch: float

	if chance * rule.peak_density() >= density:
		return {}

	if temperature < rule.temperature.x or temperature > rule.temperature.y:
		return {}

	turn = generator.randf() * TAU
	stretch = generator.randf_range(WildsFlora.HEIGHT_STRETCH.x, WildsFlora.HEIGHT_STRETCH.y)

	return {
		"world": world,
		"size": size,
		"turn": turn,
		"stretch": stretch,
	}


## A altura do chão ali, ou NAN onde a espécie não se planta (clareira, estrada, água, ladeira).
static func ground_height_if_valid(
	terrain: WildsTerrain, world: Vector2, kind: WildsFlora.Kind
) -> float:
	var rule: WildsFloraRule = WildsFlora.rules()[kind]
	var clearing_start: float = WildsFlora.clearing_start_of(kind)
	var road_margin: float = WildsFlora.ROAD_MARGIN_TALL + rule.trunk_radius
	var water: float
	var ground_height: float
	var flatness: float

	if terrain.flora_share(world.x, world.y, clearing_start) <= 0.0:
		return NAN

	if terrain.is_road_at(world.x, world.y, road_margin):
		return NAN

	ground_height = terrain.height_at(world.x, world.y)
	water = terrain.water_level_at(world.x, world.y)

	if water != WildsRivers.NO_WATER and ground_height < water + WildsFlora.DRY_MARGIN:
		return NAN

	flatness = terrain.normal_at(world.x, world.y).y

	if flatness < rule.min_flatness:
		return NAN

	return ground_height


static func _append_tree_instance(
	buffer: PackedFloat32Array,
	tree: Dictionary,
	tile_origin: Vector2,
	scale_boost: float,
	metrics: Dictionary[WildsFlora.Kind, Vector2]
) -> void:
	var kind: WildsFlora.Kind = tree["kind"]
	var world: Vector2 = tree["world"]
	var ground_y: float = tree["ground_y"]
	var horizon_y: float = tree["horizon_y"]
	var size: float = tree["size"]
	var stretch: float = tree["stretch"]
	var turn: float = tree["turn"]
	var sink: float = tree["sink"]
	var metric: Vector2 = metrics.get(kind, DEFAULT_METRICS_BY_KIND[kind])
	var width: float = metric.x * size * scale_boost
	var height: float = metric.x * size * stretch * scale_boost
	var local_x: float = world.x - tile_origin.x
	var local_z: float = world.y - tile_origin.y
	var foot_y: float = ground_y - sink * size + metric.y * size * stretch * scale_boost
	var horizon_delta: float = horizon_y - ground_y
	var flip: float = -1.0 if turn > PI else 1.0
	var tint: float = fposmod(turn / TAU, 1.0)
	var slot_float: float = float(tree["slot"])

	(
		buffer
		. append_array(
			[
				width,
				0.0,
				0.0,
				local_x,
				0.0,
				height,
				0.0,
				foot_y,
				0.0,
				0.0,
				1.0,
				local_z,
				slot_float,
				tint,
				flip,
				horizon_delta,
			]
		)
	)


static func _load_metrics() -> Dictionary[WildsFlora.Kind, Vector2]:
	var loaded: Dictionary[WildsFlora.Kind, Vector2] = DEFAULT_METRICS_BY_KIND.duplicate()
	var text: String
	var parsed: Variant

	if not FileAccess.file_exists(METRICS_PATH):
		return loaded

	text = FileAccess.get_file_as_string(METRICS_PATH)
	parsed = JSON.parse_string(text)

	if not (parsed is Dictionary):
		return loaded

	for kind: WildsFlora.Kind in TREE_KINDS:
		var key: String = WildsFlora.Kind.keys()[kind]
		var entry: Variant = parsed.get(key)

		if entry is Dictionary:
			var entry_dict: Dictionary = entry as Dictionary
			var span: float = float(entry_dict.get("span", loaded[kind].x))
			var base_offset: float = float(entry_dict.get("base_offset", loaded[kind].y))

			loaded[kind] = Vector2(span, base_offset)

	return loaded
