class_name WildsClutter
extends RefCounted
## Regras puras do detalhe miúdo próximo ao jogador (raio ~30 m): seixos, pedrinhas semienterradas
## e moitinhas de flores agrupadas sob e ao redor de árvores, pedras e arbustos.
## Determinístico por ladrilho de TILE_SIZE m; nunca nasce em estradas, água, vila ou crateras.

enum Prop { PEBBLE, SMALL_STONE, FLOWER_SMALL, FLOWER_TALL }
enum AnchorType { TREE, ROCK, BUSH }

const TILE_SIZE: float = 16.0
const REACH: float = 32.0
## De quantos a quantos metros da câmera o detalhe some (WildsPlantFade).
const FADE_WINDOW: Vector2 = Vector2(24.0, 40.0)
const ROAD_MARGIN: float = 1.0
const SHORE_LIMIT: float = 0.3
const ANCHOR_MARGIN: float = 5.5
const STONE_SCALE_RANGE: Vector2 = Vector2(0.12, 0.4)
const PEBBLE_SCALE_RANGE: Vector2 = Vector2(0.35, 0.85)
const FLOWER_SMALL_SCALE_RANGE: Vector2 = Vector2(0.16, 0.28)
const FLOWER_TALL_SCALE_RANGE: Vector2 = Vector2(0.14, 0.24)
const STONE_HALF_SINK_SHARE: float = 0.45
const PEBBLE_SINK: float = 0.03
const FLOWER_SINK: float = 0.02
const STONE_MIN_FLATNESS: float = 0.65
const FLOWER_MIN_FLATNESS: float = 0.78
const FIELD_CLUMPS_PER_TILE: int = 1
const FLORA_KIND_BY_PROP: Dictionary[Prop, WildsFlora.Kind] = {
	Prop.PEBBLE: WildsFlora.Kind.PEBBLE,
	Prop.SMALL_STONE: WildsFlora.Kind.ROCK,
	Prop.FLOWER_SMALL: WildsFlora.Kind.FLOWER_SMALL,
	Prop.FLOWER_TALL: WildsFlora.Kind.FLOWER_TALL,
}
const ANCHOR_TYPE_BY_KIND: Dictionary[WildsFlora.Kind, AnchorType] = {
	WildsFlora.Kind.BROADLEAF_ROUND: AnchorType.TREE,
	WildsFlora.Kind.BROADLEAF_TALL: AnchorType.TREE,
	WildsFlora.Kind.BROADLEAF_SLIM: AnchorType.TREE,
	WildsFlora.Kind.BROADLEAF_FULL: AnchorType.TREE,
	WildsFlora.Kind.BROADLEAF_WIDE: AnchorType.TREE,
	WildsFlora.Kind.APPLE_TREE: AnchorType.TREE,
	WildsFlora.Kind.ORANGE_TREE: AnchorType.TREE,
	WildsFlora.Kind.OLD_TREE_WIDE: AnchorType.TREE,
	WildsFlora.Kind.OLD_TREE_TALL: AnchorType.TREE,
	WildsFlora.Kind.BLOOM_TREE: AnchorType.TREE,
	WildsFlora.Kind.TIER_TREE_WIDE: AnchorType.TREE,
	WildsFlora.Kind.TIER_TREE_BENT: AnchorType.TREE,
	WildsFlora.Kind.PINE_FULL: AnchorType.TREE,
	WildsFlora.Kind.PINE_MEDIUM: AnchorType.TREE,
	WildsFlora.Kind.PINE_SLIM: AnchorType.TREE,
	WildsFlora.Kind.PALM: AnchorType.TREE,
	WildsFlora.Kind.ROCK: AnchorType.ROCK,
	WildsFlora.Kind.SPIRE_TALL: AnchorType.ROCK,
	WildsFlora.Kind.SPIRE_TWIN: AnchorType.ROCK,
	WildsFlora.Kind.SPIRE_STUB: AnchorType.ROCK,
	WildsFlora.Kind.BUSH: AnchorType.BUSH,
	WildsFlora.Kind.FLOWER_BUSH: AnchorType.BUSH,
	WildsFlora.Kind.BERRY_BUSH: AnchorType.BUSH,
}
## Contagens (x = min, y = max) e raios de agrupamento ao redor de cada âncora.
const CLUSTER_SPEC_BY_ANCHOR: Dictionary[AnchorType, Dictionary] = {
	AnchorType.TREE:
	{
		"radius": Vector2(0.8, 4.8),
		"pebbles": Vector2i(3, 6),
		"stones": Vector2i(1, 3),
		"flowers": Vector2i(2, 5),
	},
	AnchorType.ROCK:
	{
		"radius": Vector2(0.7, 3.8),
		"pebbles": Vector2i(4, 8),
		"stones": Vector2i(2, 5),
		"flowers": Vector2i(0, 2),
	},
	AnchorType.BUSH:
	{
		"radius": Vector2(0.6, 2.6),
		"pebbles": Vector2i(1, 3),
		"stones": Vector2i(0, 1),
		"flowers": Vector2i(2, 4),
	},
}


static func tile_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / TILE_SIZE), floori(z / TILE_SIZE))


static func tile_distance(coords: Vector2i, center: Vector2) -> float:
	var corner: Vector2 = Vector2(coords) * TILE_SIZE
	var closest: Vector2 = center.clamp(corner, corner + Vector2.ONE * TILE_SIZE)

	return center.distance_to(closest)


static func is_town_tile(coords: Vector2i, clearing: WildsClearing) -> bool:
	var corner: Vector2 = Vector2(coords) * TILE_SIZE
	var area: Rect2 = Rect2(corner, Vector2.ONE * TILE_SIZE)

	if clearing == null:
		return false

	return clearing.is_area_built(area)


## Âncoras (árvores, pedras e arbustos) dentro do ladrilho ou na borda dele.
static func anchors_near_tile(chunk: WildsChunk, coords: Vector2i) -> Array[Dictionary]:
	var corner: Vector2 = Vector2(coords) * TILE_SIZE
	var tile_area: Rect2 = Rect2(corner, Vector2.ONE * TILE_SIZE)
	var search_area: Rect2 = tile_area.grow(ANCHOR_MARGIN)
	var chunk_origin: Vector2 = Vector2(chunk.coords) * WildsChunk.SIZE
	var anchors: Array[Dictionary] = []

	for key: int in chunk.flora:
		var kind: WildsFlora.Kind = WildsFlora.kind_of(key)

		if not ANCHOR_TYPE_BY_KIND.has(kind):
			continue

		_collect_kind_anchors(
			chunk.flora[key], chunk_origin, ANCHOR_TYPE_BY_KIND[kind], search_area, anchors
		)

	return anchors


## Gera os buffers de MultiMesh (em coordenadas locais do ladrilho) por tipo de detalhe miúdo.
static func generate_tile(
	chunk: WildsChunk,
	coords: Vector2i,
	world_seed: int,
	clearing: WildsClearing = null,
	scar_rects: Array[Rect2] = []
) -> Dictionary[Prop, PackedFloat32Array]:
	var buffers: Dictionary[Prop, PackedFloat32Array] = {
		Prop.PEBBLE: PackedFloat32Array(),
		Prop.SMALL_STONE: PackedFloat32Array(),
		Prop.FLOWER_SMALL: PackedFloat32Array(),
		Prop.FLOWER_TALL: PackedFloat32Array(),
	}
	var corner: Vector2 = Vector2(coords) * TILE_SIZE
	var tile_area: Rect2 = Rect2(corner, Vector2.ONE * TILE_SIZE)
	var generator: RandomNumberGenerator
	var context: Dictionary
	var anchors: Array[Dictionary]

	if chunk == null or is_town_tile(coords, clearing):
		return buffers

	generator = RandomNumberGenerator.new()
	generator.seed = WildsSeed.sub_seed(world_seed, 0, coords.x, coords.y, WildsSeed.Layer.CLUTTER)
	context = {
		"chunk": chunk,
		"corner": corner,
		"tile_area": tile_area,
		"chunk_area": chunk.area(),
		"clearing": clearing,
		"scar_rects": scar_rects,
		"generator": generator,
		"buffers": buffers,
	}
	anchors = anchors_near_tile(chunk, coords)

	for anchor: Dictionary in anchors:
		_scatter_around_anchor(context, anchor)

	_scatter_field_clumps(context)

	return buffers


static func _collect_kind_anchors(
	transforms: PackedFloat32Array,
	chunk_origin: Vector2,
	anchor_type: AnchorType,
	search_area: Rect2,
	anchors: Array[Dictionary]
) -> void:
	@warning_ignore("integer_division")
	var count: int = transforms.size() / WildsChunk.TRANSFORM_FLOATS

	for index in count:
		var start: int = index * WildsChunk.TRANSFORM_FLOATS
		var world_x: float = chunk_origin.x + transforms[start + WildsFlora.ORIGIN_X]
		var world_z: float = chunk_origin.y + transforms[start + WildsFlora.ORIGIN_Z]
		var world: Vector2 = Vector2(world_x, world_z)

		if search_area.has_point(world):
			anchors.append({"world": world, "type": anchor_type})


static func _scatter_around_anchor(context: Dictionary, anchor: Dictionary) -> void:
	var generator: RandomNumberGenerator = context["generator"]
	var center: Vector2 = anchor["world"]
	var anchor_type: AnchorType = anchor["type"]
	var spec: Dictionary = CLUSTER_SPEC_BY_ANCHOR[anchor_type]
	var radius: Vector2 = spec["radius"]
	var pebble_range: Vector2i = spec["pebbles"]
	var stone_range: Vector2i = spec["stones"]
	var flower_range: Vector2i = spec["flowers"]
	var pebble_count: int = generator.randi_range(pebble_range.x, pebble_range.y)
	var stone_count: int = generator.randi_range(stone_range.x, stone_range.y)
	var flower_count: int = generator.randi_range(flower_range.x, flower_range.y)

	_place_ring_props(context, center, radius, Prop.PEBBLE, pebble_count)
	_place_ring_props(context, center, radius, Prop.SMALL_STONE, stone_count)
	_place_ring_flowers(context, center, radius, flower_count)


static func _scatter_field_clumps(context: Dictionary) -> void:
	var generator: RandomNumberGenerator = context["generator"]
	var corner: Vector2 = context["corner"]

	for _clump in FIELD_CLUMPS_PER_TILE:
		var offset: Vector2 = Vector2(generator.randf(), generator.randf()) * TILE_SIZE
		var center: Vector2 = corner + offset
		var is_flower_clump: bool = generator.randf() < 0.65

		if is_flower_clump:
			var count: int = generator.randi_range(2, 4)

			_place_ring_flowers(context, center, Vector2(0.2, 1.8), count)
		else:
			var count: int = generator.randi_range(1, 3)

			_place_ring_props(context, center, Vector2(0.2, 1.6), Prop.PEBBLE, count)


static func _place_ring_props(
	context: Dictionary, center: Vector2, radius: Vector2, prop: Prop, count: int
) -> void:
	var generator: RandomNumberGenerator = context["generator"]

	for _index in count:
		var angle: float = generator.randf() * TAU
		var t: float = generator.randf()
		var dist: float = lerpf(radius.x, radius.y, t * t)
		var world: Vector2 = center + Vector2.from_angle(angle) * dist

		_try_place_prop(context, world, prop)


static func _place_ring_flowers(
	context: Dictionary, center: Vector2, radius: Vector2, count: int
) -> void:
	var generator: RandomNumberGenerator = context["generator"]

	for _index in count:
		var angle: float = generator.randf() * TAU
		var dist: float = generator.randf_range(radius.x, radius.y)
		var world: Vector2 = center + Vector2.from_angle(angle) * dist
		var prop: Prop = Prop.FLOWER_SMALL if generator.randf() < 0.68 else Prop.FLOWER_TALL

		_try_place_prop(context, world, prop)


static func _try_place_prop(context: Dictionary, world: Vector2, prop: Prop) -> void:
	var chunk: WildsChunk = context["chunk"]
	var corner: Vector2 = context["corner"]
	var generator: RandomNumberGenerator = context["generator"]
	var buffers: Dictionary = context["buffers"]
	var is_stone_like: bool = prop == Prop.PEBBLE or prop == Prop.SMALL_STONE
	var min_flatness: float = STONE_MIN_FLATNESS if is_stone_like else FLOWER_MIN_FLATNESS
	var basis: Basis
	var ground_y: float
	var sink: float
	var origin: Vector3

	if not _can_place_at(context, world, min_flatness):
		return

	ground_y = chunk.height_at(world.x, world.y)
	basis = _prop_basis(prop, generator)
	sink = _prop_sink(prop, basis)
	origin = Vector3(world.x - corner.x, ground_y - sink, world.y - corner.y)
	_append_basis_transform(buffers[prop], origin, basis)


static func _can_place_at(context: Dictionary, world: Vector2, min_flatness: float) -> bool:
	var chunk: WildsChunk = context["chunk"]
	var tile_area: Rect2 = context["tile_area"]
	var chunk_area: Rect2 = context["chunk_area"]
	var clearing: WildsClearing = context["clearing"]
	var scar_rects: Array[Rect2] = context["scar_rects"]

	if not tile_area.has_point(world) or not chunk_area.has_point(world):
		return false

	if _is_excluded_by_clearing(world, clearing):
		return false

	if _is_road_in_chunk(chunk, world) or _is_in_scar(world, scar_rects):
		return false

	if chunk.is_wet_at(world.x, world.y) or _shore_alpha_at(chunk, world) >= SHORE_LIMIT:
		return false

	return chunk.flatness_at(world.x, world.y) >= min_flatness


static func _is_excluded_by_clearing(world: Vector2, clearing: WildsClearing) -> bool:
	if clearing == null:
		return false

	if clearing.is_built(world.x, world.y):
		return true

	# Nas hortas e lavouras de fora do muro também não: a terra é capinada.
	if clearing.outskirts != null and clearing.outskirts.is_kept(world.x, world.y, 0.0):
		return true

	return clearing.is_road(world.x, world.y, ROAD_MARGIN)


static func _is_road_in_chunk(chunk: WildsChunk, world: Vector2) -> bool:
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var local: Vector2
	var cell: Vector2i
	var corner: int

	if chunk.roads.is_empty():
		return false

	local = (world - Vector2(chunk.coords) * WildsChunk.SIZE) / WildsChunk.CELL
	cell = Vector2i(local.floor()).clampi(0, WildsChunk.CELLS_PER_SIDE - 1)
	corner = cell.y * samples + cell.x

	return (
		chunk.roads[corner] > 0
		or chunk.roads[corner + 1] > 0
		or chunk.roads[corner + samples] > 0
		or chunk.roads[corner + samples + 1] > 0
	)


static func _shore_alpha_at(chunk: WildsChunk, world: Vector2) -> float:
	var samples: int = WildsChunk.SAMPLES_PER_SIDE
	var local: Vector2 = (world - Vector2(chunk.coords) * WildsChunk.SIZE) / WildsChunk.CELL
	var cell: Vector2i = Vector2i(local.floor()).clampi(0, WildsChunk.CELLS_PER_SIDE - 1)
	var share: Vector2 = (local - Vector2(cell)).clampf(0.0, 1.0)
	var corner: int = cell.y * samples + cell.x
	var near_row: float = lerpf(chunk.colors[corner].a, chunk.colors[corner + 1].a, share.x)
	var far_row: float = lerpf(
		chunk.colors[corner + samples].a, chunk.colors[corner + samples + 1].a, share.x
	)

	return lerpf(near_row, far_row, share.y)


static func _is_in_scar(world: Vector2, scar_rects: Array[Rect2]) -> bool:
	for rect: Rect2 in scar_rects:
		if rect.has_point(world):
			return true

	return false


static func _prop_basis(prop: Prop, generator: RandomNumberGenerator) -> Basis:
	var yaw: float = generator.randf() * TAU

	if prop == Prop.SMALL_STONE:
		var scale: float = generator.randf_range(STONE_SCALE_RANGE.x, STONE_SCALE_RANGE.y)
		var squash: float = generator.randf_range(0.7, 1.05)
		var pitch: float = generator.randf_range(-0.9, 0.9)
		var roll: float = generator.randf_range(-0.9, 0.9)
		var rotation: Basis = Basis.from_euler(Vector3(pitch, yaw, roll))

		return rotation.scaled_local(Vector3(scale, scale * squash, scale))

	if prop == Prop.PEBBLE:
		var scale: float = generator.randf_range(PEBBLE_SCALE_RANGE.x, PEBBLE_SCALE_RANGE.y)
		var pitch: float = generator.randf_range(-0.25, 0.25)
		var roll: float = generator.randf_range(-0.25, 0.25)
		var rotation: Basis = Basis.from_euler(Vector3(pitch, yaw, roll))

		return rotation.scaled_local(Vector3.ONE * scale)

	return _flower_basis(prop, yaw, generator)


static func _flower_basis(prop: Prop, yaw: float, generator: RandomNumberGenerator) -> Basis:
	var range_vec: Vector2 = (
		FLOWER_SMALL_SCALE_RANGE if prop == Prop.FLOWER_SMALL else FLOWER_TALL_SCALE_RANGE
	)
	var scale: float = generator.randf_range(range_vec.x, range_vec.y)
	var stretch: float = generator.randf_range(0.9, 1.18)
	var rotation: Basis = Basis(Vector3.UP, yaw)

	return rotation.scaled_local(Vector3(scale, scale * stretch, scale))


static func _prop_sink(prop: Prop, basis: Basis) -> float:
	if prop == Prop.SMALL_STONE:
		return basis.y.length() * STONE_HALF_SINK_SHARE

	if prop == Prop.PEBBLE:
		return PEBBLE_SINK

	return FLOWER_SINK


static func _append_basis_transform(
	buffer: PackedFloat32Array, origin: Vector3, basis: Basis
) -> void:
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
