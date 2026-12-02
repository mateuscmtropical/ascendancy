class_name WildsGrass
extends Node3D
## Grama alta e flores sobre o mundo gerado, perto do foco do WildsStreamer (a meta são os campos
## densos do jogo de referência). Ladrilhos de TILE_SIZE metros com os tufos do GrassCover num raio
## REACH em volta do foco: perto denso, longe mais ralo e com tufos maiores; depois de
## GrassCover.FADE_TO metros sobra o chão pintado. Altura, cor e normal vêm dos vértices dos pedaços
## já carregados, então o ladrilho espera o pedaço dele; nada nasce na água, na areia da margem nem
## na rocha das ladeiras. Flores em manchas de uma cor só (azul, roxa ou vermelha) e margaridas
## soltas. Ladrilho sobre um chão de cratera (lay_on_ground) afunda e queima com ele.

## Campos de flores silvestres: manchas grandes de papoulas vermelhas, centáureas azuis, violetas
## e prados mistos (papoula + centáurea + margarida), além de margaridas esparsas.
enum FieldKind { POPPY, CORNFLOWER, VIOLET, MIXED }

const SHADER: Shader = preload("res://art/shaders/grass_blades.gdshader")
const TILE_SIZE: float = 16.0
const CELLS_PER_TILE: int = int(TILE_SIZE / WildsChunk.CELL)
const SAMPLES_PER_TILE: int = CELLS_PER_TILE + 1
const REACH: float = 64.0
## Até aqui (da borda do ladrilho ao foco) o ladrilho é denso; depois, ralo.
const NEAR_REACH: float = 36.0
const NEAR_SPACING: float = 0.28
const FAR_SPACING: float = 0.42
## Escala dos tufos: a grama do campo é mais alta que a do BlastGround; a rala compensa no tamanho.
const NEAR_SCALE: float = 1.45
const FAR_SCALE: float = 1.75
## Alfa da cor do chão (areia de margem) acima do qual não nasce grama, e normal mínima (rocha).
const SHORE_LIMIT: float = 0.3
const FLATNESS_LIMIT: float = 0.8
const DAISY_SHARE: float = 0.018
## Manchas largas de campos de flores silvestres (~30 a 50 m), não ruído uniforme.
const PATCH_FREQUENCY: float = 1.0 / 34.0
const PATCH_THRESHOLD: float = 0.16
const PATCH_CORE_THRESHOLD: float = 0.44
const PATCH_MIN_SHARE: float = 0.14
const PATCH_MAX_SHARE: float = 0.36
const PATCH_COLOR_FREQUENCY: float = 1.0 / 95.0
## Códigos de flor (GrassCover.flower_code): 1 margarida, 2 centáurea azul, 3 violeta, 4 papoula.
const DAISY_KIND: int = 1
const CORNFLOWER_KIND: int = 2
const VIOLET_KIND: int = 3
const POPPY_KIND: int = 4
## Limiares do ruído de tipo de campo: papoula (~31%), centáurea (~32%), misto (~22%),
## violeta (~15%).
const POPPY_FIELD_MAX: float = -0.14
const CORNFLOWER_FIELD_MAX: float = 0.1
const MIXED_FIELD_MAX: float = 0.28
const PURE_FIELD_KINDS: Dictionary[FieldKind, int] = {
	FieldKind.POPPY: POPPY_KIND,
	FieldKind.CORNFLOWER: CORNFLOWER_KIND,
	FieldKind.VIOLET: VIOLET_KIND,
}
const TILES_PER_FRAME: int = 1
## Folga em volta da pegada da vila sem grama (muro, cerca, beira das plantações).
const TOWN_MARGIN: float = 3.0
const CULL_MARGIN: float = 2.0
## Faixas cortadas guardadas (as mais velhas saem) e quanto tempo a relva leva para voltar.
const MAX_CUTS: int = 16
const CUT_REGROW_SECONDS: float = 90.0
const FLOWERS_NODE: StringName = &"Flowers"
## Distância ao quadrado (0,5 m) que o foco precisa andar para refazer a varredura de ladrilhos.
const REPLAN_DISTANCE_SQ: float = 0.25

var streamer: WildsStreamer
## Chão da vila no primeiro andar: sem grama na pegada (o hub tem o próprio chão, plantações e
## muros); null no modo só mundo gerado.
var clearing: WildsClearing
var world_seed: int = 0

var _tiles: Dictionary[Vector2i, MultiMeshInstance3D] = {}
var _tile_is_near: Dictionary[Vector2i, bool] = {}
var _material: ShaderMaterial = ShaderMaterial.new()
## Material de cada chão de cratera vivo (pela área dele), lendo o estrago daquele chão.
var _ground_materials: Dictionary[Rect2, ShaderMaterial] = {}
var _tuft: ArrayMesh
var _blades: ArrayMesh
## Faixas cortadas (x, z do começo e do fim), meia largura e quando cada uma foi cortada (ms).
var _cut_lines: PackedVector4Array = PackedVector4Array()
var _cut_half_widths: PackedFloat32Array = PackedFloat32Array()
var _cut_msecs: PackedInt64Array = PackedInt64Array()
var _patch_noise: FastNoiseLite = FastNoiseLite.new()
var _color_noise: FastNoiseLite = FastNoiseLite.new()
var _last_center: Vector2 = Vector2.INF
var _has_pending: bool = true


func _ready() -> void:
	_material.shader = SHADER
	_material.set_shader_parameter(&"ground_from_textures", false)
	_material.set_shader_parameter(&"detailed_flowers", true)
	_material.set_shader_parameter(&"head_height", WildsGrassMesh.HEAD_HEIGHT)
	_material.set_shader_parameter(&"tile_size", TILE_SIZE)
	_material.set_shader_parameter(&"fade_from", GrassCover.FADE_FROM)
	_material.set_shader_parameter(&"fade_to", GrassCover.FADE_TO)
	_tuft = WildsGrassMesh.tuft_mesh()
	_blades = WildsGrassMesh.blades_mesh()
	_patch_noise.seed = world_seed
	_patch_noise.frequency = PATCH_FREQUENCY
	_color_noise.seed = world_seed + 1
	_color_noise.frequency = PATCH_COLOR_FREQUENCY


func _process(_delta: float) -> void:
	var center: Vector2

	if streamer == null or streamer.focus == null:
		return

	center = Vector2(streamer.focus.global_position.x, streamer.focus.global_position.z)

	if not _has_pending and center.distance_squared_to(_last_center) < REPLAN_DISTANCE_SQ:
		return

	_last_center = center
	_drop_far_tiles(center)
	_build_missing_tiles(center)


## Ladrilho que contém o ponto (x, z) do mundo.
static func tile_of(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / TILE_SIZE), floori(z / TILE_SIZE))


## Distância do ponto ao ladrilho (0 dentro dele).
static func tile_distance(coords: Vector2i, center: Vector2) -> float:
	var corner: Vector2 = Vector2(coords) * TILE_SIZE
	var closest: Vector2 = center.clamp(corner, corner + Vector2.ONE * TILE_SIZE)

	return center.distance_to(closest)


## Código de flor da papoula vermelha (GrassCover.flower_code).
static func poppy_code() -> float:
	return GrassCover.flower_code(POPPY_KIND)


## Tipo de campo de flores silvestres na região (papoula, centáurea, violeta ou prado misto).
func field_kind_at(x: float, z: float) -> FieldKind:
	var pick: float = _color_noise.get_noise_2d(x, z)

	if pick < POPPY_FIELD_MAX:
		return FieldKind.POPPY

	if pick < CORNFLOWER_FIELD_MAX:
		return FieldKind.CORNFLOWER

	if pick < MIXED_FIELD_MAX:
		return FieldKind.MIXED

	return FieldKind.VIOLET


## Verdadeiro dentro do miolo de uma mancha de flores silvestres (usado pela vista closeup).
func is_in_flower_patch(x: float, z: float) -> bool:
	return _patch_noise.get_noise_2d(x, z) > PATCH_THRESHOLD + 0.1


## Cor de flor do tufo no ponto: 0 sem flor, senão o código do GrassCover.
func flower_at(x: float, z: float, draw: float) -> float:
	var patch: float = _patch_noise.get_noise_2d(x, z)
	var strength: float
	var share: float
	var field_kind: FieldKind
	var sub_draw: float

	if patch > PATCH_THRESHOLD:
		strength = smoothstep(PATCH_THRESHOLD, PATCH_CORE_THRESHOLD, patch)
		share = lerpf(PATCH_MIN_SHARE, PATCH_MAX_SHARE, strength)

		if draw < share:
			var flower_kind: int

			field_kind = field_kind_at(x, z)
			sub_draw = draw / maxf(share, 0.001)
			flower_kind = _flower_kind_in_field(field_kind, sub_draw)

			return GrassCover.flower_code(flower_kind)

	if draw > 1.0 - DAISY_SHARE:
		return GrassCover.flower_code(DAISY_KIND)

	return 0.0


func _flower_kind_in_field(field_kind: FieldKind, sub_draw: float) -> int:
	if field_kind == FieldKind.MIXED:
		if sub_draw < 0.42:
			return POPPY_KIND

		if sub_draw < 0.8:
			return CORNFLOWER_KIND

		return DAISY_KIND

	if sub_draw > 0.88:
		return DAISY_KIND

	return PURE_FIELD_KINDS[field_kind]


func tile_count() -> int:
	return _tiles.size()


## Os tufos dentro de area leem o estrago de ground (BlastGround que cobre area exatamente): afundam
## com a cratera, secam e somem no queimado e voltam quando ele sara.
func lay_on_ground(area: Rect2, ground: BlastGround) -> void:
	var material: ShaderMaterial = _material.duplicate()

	material.set_shader_parameter(&"ground_by_position", true)
	material.set_shader_parameter(
		&"ground_rect", Vector3(area.position.x, area.position.y, area.size.x)
	)
	material.set_shader_parameter(
		&"height_texture", ground.surface_material.get_shader_parameter(&"height_texture")
	)
	material.set_shader_parameter(
		&"mask_texture", ground.surface_material.get_shader_parameter(&"mask_texture")
	)
	_ground_materials[area] = material
	_show_cuts()
	_refresh_materials()


## O chão de cratera em area saiu: os tufos voltam ao normal.
func lift_off_ground(area: Rect2) -> void:
	_ground_materials.erase(area)
	_refresh_materials()


## A lâmina passou de start a end com half_width de cada lado: os tufos ali viram toco (voltam em
## CUT_REGROW_SECONDS; passando de MAX_CUTS a faixa mais velha sai antes).
func cut_along(start: Vector3, end: Vector3, half_width: float) -> void:
	var now: int = Time.get_ticks_msec()

	_cut_lines.append(Vector4(start.x, start.z, end.x, end.z))
	_cut_half_widths.append(half_width)
	_cut_msecs.append(now)

	while _cut_lines.size() > MAX_CUTS or now - _cut_msecs[0] > CUT_REGROW_SECONDS * 1000.0:
		_cut_lines.remove_at(0)
		_cut_half_widths.remove_at(0)
		_cut_msecs.remove_at(0)

	_show_cuts()


func cut_count() -> int:
	return _cut_lines.size()


func material_of(coords: Vector2i) -> ShaderMaterial:
	return _tiles[coords].material_override


func _show_cuts() -> void:
	var lines: PackedVector4Array = _cut_lines.duplicate()
	var half_widths: PackedFloat32Array = _cut_half_widths.duplicate()

	lines.resize(MAX_CUTS)
	half_widths.resize(MAX_CUTS)

	for material: ShaderMaterial in [_material] + _ground_materials.values():
		material.set_shader_parameter(&"cut_lines", lines)
		material.set_shader_parameter(&"cut_half_widths", half_widths)
		material.set_shader_parameter(&"cut_count", _cut_lines.size())


func _refresh_materials() -> void:
	for coords in _tiles:
		var material: ShaderMaterial = _material_for(coords)
		var tile: MultiMeshInstance3D = _tiles[coords]
		var flowers: MultiMeshInstance3D = tile.get_node_or_null(NodePath(FLOWERS_NODE))

		tile.material_override = material

		if flowers != null:
			flowers.material_override = material


## O material do primeiro chão de cratera que toca o ladrilho, ou o comum.
# ponytail: um ladrilho entre dois chões de cratera (raro: eles se juntam quando se encostam) só lê
# o primeiro; resolver passando dois retângulos ao shader se aparecer.
func _material_for(coords: Vector2i) -> ShaderMaterial:
	var tile_area: Rect2 = Rect2(Vector2(coords) * TILE_SIZE, Vector2.ONE * TILE_SIZE)

	for area in _ground_materials:
		if area.intersects(tile_area):
			return _ground_materials[area]

	return _material


func _drop_far_tiles(center: Vector2) -> void:
	for coords: Vector2i in _tiles.keys():
		if tile_distance(coords, center) > REACH + TILE_SIZE:
			_tiles[coords].queue_free()
			_tiles.erase(coords)
			_tile_is_near.erase(coords)


## Monta os ladrilhos que faltam (ou que trocaram de denso para ralo), o mais perto primeiro.
func _build_missing_tiles(center: Vector2) -> void:
	var reach_tiles: int = ceili(REACH / TILE_SIZE) + 1
	var side: int = reach_tiles * 2 + 1
	var middle: Vector2i = tile_of(center.x, center.y)
	var wanted: Array[Vector2i] = []
	var built: int = 0

	for index in side * side:
		var coords: Vector2i = (
			middle + Vector2i(index % side, index / side) - Vector2i.ONE * reach_tiles
		)
		var distance: float = tile_distance(coords, center)
		var is_near: bool = distance <= NEAR_REACH

		if distance <= REACH and _tile_is_near.get(coords, not is_near) != is_near:
			wanted.append(coords)

	wanted.sort_custom(
		func(first: Vector2i, second: Vector2i) -> bool:
			return tile_distance(first, center) < tile_distance(second, center)
	)

	for coords in wanted:
		if built >= TILES_PER_FRAME:
			_has_pending = true
			return

		built += int(_build_tile(coords, tile_distance(coords, center) <= NEAR_REACH))

	_has_pending = built < wanted.size()


## Troca o ladrilho pelo novo; falso se o pedaço do chão dele ainda não carregou.
func _build_tile(coords: Vector2i, is_near: bool) -> bool:
	var corner: Vector2 = Vector2(coords) * TILE_SIZE
	var chunk: WildsChunk = streamer.chunk_at(corner.x + 1.0, corner.y + 1.0)
	var samples: Dictionary
	var tile: MultiMeshInstance3D

	if _is_town_tile(corner):
		tile = MultiMeshInstance3D.new()
	elif chunk == null:
		return false
	else:
		samples = _tile_samples(chunk, corner)
		tile = _tile_node(coords, corner, samples, is_near)

	if _tiles.has(coords):
		_tiles[coords].queue_free()

	_tiles[coords] = tile
	_tile_is_near[coords] = is_near
	add_child(tile)

	return true


## Ladrilho inteiro no chão da vila: fica vazio (marcado como montado, mesmo sem pedaço carregado).
func _is_town_tile(corner: Vector2) -> bool:
	var area: Rect2 = Rect2(corner, Vector2.ONE * TILE_SIZE)

	return clearing != null and clearing.is_area_excluded(area, TOWN_MARGIN - clearing.blend_width)


func _is_town_ground(point: Vector2) -> bool:
	return (
		clearing != null
		and clearing.is_excluded(point.x, point.y, TOWN_MARGIN - clearing.blend_width)
	)


## Os vértices do pedaço que caem no ladrilho: altura, se aceita grama e a cor do bioma.
func _tile_samples(chunk: WildsChunk, corner: Vector2) -> Dictionary:
	var heights: PackedFloat32Array = PackedFloat32Array()
	var accepts: PackedByteArray = PackedByteArray()
	var colors: PackedColorArray = PackedColorArray()
	var first: Vector2i = Vector2i(
		((corner - Vector2(chunk.coords) * WildsChunk.SIZE) / WildsChunk.CELL).round()
	)
	var has_roads: bool = not chunk.roads.is_empty()

	for index in SAMPLES_PER_TILE * SAMPLES_PER_TILE:
		var sample: Vector2i = first + Vector2i(index % SAMPLES_PER_TILE, index / SAMPLES_PER_TILE)
		var vertex: int = sample.y * WildsChunk.SAMPLES_PER_SIDE + sample.x
		var color: Color = chunk.colors[vertex]
		var world: Vector2 = corner + Vector2(sample - first) * WildsChunk.CELL
		var is_road: bool = has_roads and chunk.roads[vertex] > 0
		var is_grassland: bool = (
			color.a < SHORE_LIMIT and chunk.normals[vertex].y > FLATNESS_LIMIT and not is_road
		)

		heights.append(chunk.heights[vertex])
		colors.append(WildsChunkBuilder.MEADOW_GRASS if is_road else color)
		accepts.append(int(is_grassland and not _is_town_ground(world)))

	return {"heights": heights, "accepts": accepts, "colors": colors}


func _tile_node(
	coords: Vector2i, corner: Vector2, samples: Dictionary, is_near: bool
) -> MultiMeshInstance3D:
	var heights: PackedFloat32Array = samples["heights"]
	var low: float = Array(heights).min()
	var high: float = Array(heights).max()
	var bounds: AABB = AABB(
		Vector3(0.0, low - CULL_MARGIN, 0.0),
		Vector3(TILE_SIZE, high - low + CULL_MARGIN * 2.0, TILE_SIZE)
	)
	var material: ShaderMaterial = _material_for(coords)
	var split: Array[PackedFloat32Array] = WildsGrassMesh.split_by_flower(
		_tuft_buffer(coords, corner, samples, is_near)
	)
	var tile: MultiMeshInstance3D = WildsGrassMesh.make_tile_mesh(
		_blades, split[0], material, bounds
	)
	var colors: PackedColorArray = samples["colors"]

	tile.position = Vector3(corner.x, 0.0, corner.y)
	WildsGrassMesh.tint_tile(tile, colors, SAMPLES_PER_TILE)

	if not split[1].is_empty():
		var flowers: MultiMeshInstance3D = WildsGrassMesh.make_tile_mesh(
			_tuft, split[1], material, bounds
		)

		flowers.name = FLOWERS_NODE
		WildsGrassMesh.tint_tile(flowers, colors, SAMPLES_PER_TILE)
		tile.add_child(flowers)

	return tile


## Um tufo por célula da grade, puxado ao acaso dentro dela, onde o chão aceita grama. A altura sai
## da mistura dos quatro vértices em volta (a mesma conta da malha do chão).
func _tuft_buffer(
	coords: Vector2i, corner: Vector2, samples: Dictionary, is_near: bool
) -> PackedFloat32Array:
	var spacing: float = NEAR_SPACING if is_near else FAR_SPACING
	var tuft_scale: float = NEAR_SCALE if is_near else FAR_SCALE
	var per_side: int = int(TILE_SIZE / spacing)
	var stride: int = GrassCover.FLOATS_PER_INSTANCE
	var buffer: PackedFloat32Array = PackedFloat32Array()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var heights: PackedFloat32Array = samples["heights"]
	var accepts: PackedByteArray = samples["accepts"]
	var written: int = 0

	buffer.resize(per_side * per_side * stride)
	random.seed = hash(Vector3i(coords.x, coords.y, world_seed))

	for index in per_side * per_side:
		@warning_ignore("integer_division")
		var cell: Vector2 = Vector2(index % per_side, index / per_side)
		var spot: Vector2 = (cell + Vector2(random.randf(), random.randf())) * spacing
		var grid: Vector2 = spot / WildsChunk.CELL
		var nearest: Vector2i = Vector2i(grid.round()).clampi(0, CELLS_PER_TILE)
		var draw: float = random.randf()
		var flower_roll: float = random.randf()
		var variety: Vector2 = WildsGrassMesh.pack_flower_variety(
			random.randf(), random.randf(), random.randf()
		)

		if accepts[nearest.y * SAMPLES_PER_TILE + nearest.x] == 0:
			continue

		var flower: float = flower_at(corner.x + spot.x, corner.y + spot.y, flower_roll)
		var offset: int = written * stride

		buffer[offset + 0] = tuft_scale
		buffer[offset + 3] = spot.x
		buffer[offset + 5] = tuft_scale
		buffer[offset + 7] = _height_in_tile(heights, grid)
		buffer[offset + 10] = tuft_scale
		buffer[offset + 11] = spot.y
		buffer[offset + 12] = variety.x
		buffer[offset + 13] = variety.y
		buffer[offset + 14] = draw
		buffer[offset + 15] = flower
		written += 1

	buffer.resize(written * stride)

	return buffer


func _height_in_tile(heights: PackedFloat32Array, grid: Vector2) -> float:
	var cell: Vector2i = Vector2i(grid.floor()).clampi(0, CELLS_PER_TILE - 1)
	var share: Vector2 = (grid - Vector2(cell)).clampf(0.0, 1.0)
	var first: int = cell.y * SAMPLES_PER_TILE + cell.x
	var near_row: float = lerpf(heights[first], heights[first + 1], share.x)
	var far_row: float = lerpf(
		heights[first + SAMPLES_PER_TILE], heights[first + SAMPLES_PER_TILE + 1], share.x
	)

	return lerpf(near_row, far_row, share.y)
