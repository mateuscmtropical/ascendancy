class_name WildsGrass
extends Node3D
## Grama alta e flores sobre o mundo gerado, perto do foco do WildsStreamer (a meta são os campos
## densos do jogo de referência). Ladrilhos de TILE_SIZE metros com os tufos do GrassCover num raio
## REACH em volta do foco: perto denso, longe mais ralo e com tufos maiores; depois de
## GrassCover.FADE_TO metros sobra o chão pintado. Altura, cor e normal vêm dos vértices dos pedaços
## já carregados, então o ladrilho espera o pedaço dele; nada nasce na água, na areia da margem nem
## na rocha das ladeiras. Flores em manchas de uma cor só (azul, roxa ou vermelha) e margaridas
## soltas. Ladrilho sobre um chão de cratera (lay_on_ground) afunda e queima com ele.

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
const TILES_PER_FRAME: int = 1
const CULL_MARGIN: float = 2.0
## Faixas cortadas guardadas (as mais velhas saem) e quanto tempo a relva leva para voltar.
const MAX_CUTS: int = 32
## Grupo para quem queima a grama sem ter o mundo na mão (FireballTrail).
const GROUP: StringName = &"wilds_grass"
## Um trecho queimado que continua o anterior estica ele até este comprimento (metros) em vez de
## gastar outra faixa: o rastro inteiro de uma bola cabe em poucas.
const BURN_MERGE_LENGTH: float = 16.0
const CUT_REGROW_SECONDS: float = 90.0
const FLOWERS_NODE: StringName = &"Flowers"
const WHEAT_NODE: StringName = &"Wheat"
## Distância ao quadrado (0,5 m) que o foco precisa andar para refazer a varredura de ladrilhos.
const REPLAN_DISTANCE_SQ: float = 0.25

var streamer: WildsStreamer
## Chão da vila no primeiro andar: sem grama na pegada (o hub tem o próprio chão, plantações e
## muros); null no modo só mundo gerado.
var clearing: WildsClearing
var world_seed: int = 0
var treads: WildsGrassTreads = WildsGrassTreads.new()
## Onde cada flor nasce (feito no _ready com a semente).
var fields: WildsFlowerFields

var _tiles: Dictionary[Vector2i, MultiMeshInstance3D] = {}
var _tile_is_near: Dictionary[Vector2i, bool] = {}
var _cut_masks: WildsTileCutMasks = WildsTileCutMasks.new()
var _material: ShaderMaterial = _make_material()
## Material de cada chão de cratera vivo (pela área dele), lendo o estrago daquele chão.
var _ground_materials: Dictionary[Rect2, ShaderMaterial] = {}
var _tuft: ArrayMesh
var _blades: ArrayMesh
var _wheat: ArrayMesh
var _cuts: WildsCutStrips = WildsCutStrips.new()
var _last_center: Vector2 = Vector2.INF
var _has_pending: bool = true
## O ladrilho que uma thread está enchendo de tufos (_start_tile) e a tarefa dela (-1 sem nenhuma).
var _growing: Dictionary = {}
var _task: int = -1


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(Destruction.RESTORABLE_GROUP)
	_tuft = WildsGrassMesh.tuft_mesh()
	_blades = WildsGrassMesh.blades_mesh()
	_wheat = WheatTufts.mesh()
	fields = WildsFlowerFields.new(world_seed)
	treads.changed.connect(_grow_again)


func _process(_delta: float) -> void:
	var center: Vector2

	if streamer == null or streamer.focus == null or not _is_task_done():
		return

	_plant_grown_tile()
	center = Vector2(streamer.focus.global_position.x, streamer.focus.global_position.z)

	if not _has_pending and center.distance_squared_to(_last_center) < REPLAN_DISTANCE_SQ:
		return

	_last_center = center
	_drop_far_tiles(center)
	_build_missing_tiles(center)


## Saindo da cena não dá para pendurar o ladrilho que a thread enchia: espera a conta e o descarta
## (volta a ser montado se a grama entrar de novo).
func _exit_tree() -> void:
	if _task < 0:
		return

	OwnThreads.wait_for(_task)
	_task = -1
	_growing = {}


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
	return GrassCover.flower_code(WildsFlowerFields.POPPY_KIND)


func tile_count() -> int:
	return _tiles.size()


## Os tufos dentro de area leem o estrago de ground (BlastGround que cobre area exatamente): afundam
## com a cratera, secam e somem no queimado e voltam quando ele sara.
func lay_on_ground(area: Rect2, ground: BlastGround) -> void:
	var material: ShaderMaterial = _make_material()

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
## CUT_REGROW_SECONDS; passando de MAX_CUTS a faixa mais velha sai antes). Os trechos da mesma blade
## (a lâmina inteira, Impact.whole) que seguem reto são uma faixa só.
func cut_along(start: Vector3, end: Vector3, half_width: float, blade: Impact = null) -> void:
	_cuts.add(start, end, half_width, MAX_CUTS, CUT_REGROW_SECONDS, blade)
	_show_cuts()


## A bola de fogo passou de start a end queimando half_width de cada lado: a grama some e o toco que
## sobra na beira fica carvão, em faixa de pontas redondas (volta em CUT_REGROW_SECONDS). Trecho que
## começa onde o último queimado acabou estica ele (até BURN_MERGE_LENGTH).
func burn_along(start: Vector3, end: Vector3, half_width: float) -> void:
	if _cuts.merge_burn(start, end, half_width, BURN_MERGE_LENGTH):
		_show_cuts()

		return

	cut_along(start, end, -half_width)


func restore() -> void:
	_cuts.clear()
	_show_cuts()


func cut_count() -> int:
	return _cuts.count()


func material_of(coords: Vector2i) -> ShaderMaterial:
	return _tiles[coords].material_override


## Feito do zero: duplicate() lê a lista de parâmetros do shader, e isso espera a thread de desenho
## acabar o quadro (a cratera da explosão abre um material destes).
static func _make_material() -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = SHADER
	material.set_shader_parameter(&"ground_from_textures", false)
	material.set_shader_parameter(&"detailed_flowers", true)
	material.set_shader_parameter(&"head_height", WildsGrassMesh.HEAD_HEIGHT)
	material.set_shader_parameter(&"tile_size", TILE_SIZE)
	material.set_shader_parameter(&"fade_from", GrassCover.FADE_FROM)
	material.set_shader_parameter(&"fade_to", GrassCover.FADE_TO)

	return material


func _show_cuts() -> void:
	var lines: PackedVector4Array = _cuts.lines.duplicate()
	var half_widths: PackedFloat32Array = _cuts.half_widths.duplicate()
	var count: int = _cuts.count()
	var axes: PackedVector4Array

	lines.resize(MAX_CUTS)
	half_widths.resize(MAX_CUTS)
	axes = WildsGrassCuts.axes_for(lines, count, _cuts.widenings)

	for material: ShaderMaterial in [_material] + _ground_materials.values():
		WildsGrassCuts.apply_to_material(material, lines, axes, half_widths, count)

	_cut_masks.show_all(_tiles, _cuts.lines, _cuts.widest(), count, TILE_SIZE)

	WildsFarGrass.show_cuts(get_tree(), lines, axes, half_widths, count)


func _refresh_materials() -> void:
	for coords in _tiles:
		var material: ShaderMaterial = _material_for(coords)
		var tile: MultiMeshInstance3D = _tiles[coords]

		for part: MultiMeshInstance3D in [tile] + tile.get_children():
			part.material_override = material


## Os ladrilhos que o chão pisado toca são refeitos (o velho fica até o novo entrar).
func _grow_again(patch: Vector3) -> void:
	_plant_grown_tile()
	_has_pending = true

	for coords: Vector2i in _tile_is_near.keys():
		if WildsGrassTreads.touches(patch, coords):
			_tile_is_near.erase(coords)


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
			_cut_masks.forget(coords)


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

		built += int(_start_tile(coords, tile_distance(coords, center) <= NEAR_REACH))

	_has_pending = built < wanted.size()


## Começa a trocar o ladrilho pelo novo: os tufos (~15 ms de conta) saem de uma thread e entram na
## cena num quadro seguinte. Falso se o pedaço do chão dele ainda não carregou.
func _start_tile(coords: Vector2i, is_near: bool) -> bool:
	var corner: Vector2 = Vector2(coords) * TILE_SIZE
	var chunk: WildsChunk = streamer.chunk_at(corner.x + 1.0, corner.y + 1.0)

	if _is_town_tile(corner):
		_put_tile(coords, is_near, MultiMeshInstance3D.new())

		return true

	if chunk == null:
		return false

	_growing = {"coords": coords, "is_near": is_near, "samples": _tile_samples(chunk, corner)}
	_task = OwnThreads.start(_grow_tufts.bind(_growing))

	return true


func _grow_tufts(tile: Dictionary) -> void:
	tile["tufts"] = WildsGrassMesh.split_by_flower(
		_tuft_buffer(
			tile["coords"], Vector2(tile["coords"]) * TILE_SIZE, tile["samples"], tile["is_near"]
		)
	)


func _is_task_done() -> bool:
	return _task < 0 or OwnThreads.is_done(_task)


## Põe na cena o ladrilho que a thread encheu (espera por ela se ainda não acabou).
func _plant_grown_tile() -> void:
	if _task < 0:
		return

	OwnThreads.wait_for(_task)
	_task = -1
	_put_tile(_growing["coords"], _growing["is_near"], _tile_node(_growing))
	_growing = {}


func _put_tile(coords: Vector2i, is_near: bool, tile: MultiMeshInstance3D) -> void:
	if _tiles.has(coords):
		_tiles[coords].queue_free()

	_tiles[coords] = tile
	_tile_is_near[coords] = is_near
	_cut_masks.show_new(coords, tile, _cuts.lines, _cuts.widest(), _cuts.count(), TILE_SIZE)
	add_child(tile)


## Ladrilho inteiro no chão da vila: fica vazio (marcado como montado, mesmo sem pedaço carregado).
func _is_town_tile(corner: Vector2) -> bool:
	var area: Rect2 = Rect2(corner, Vector2.ONE * TILE_SIZE)

	return clearing != null and clearing.is_area_built(area)


func _is_town_ground(point: Vector2) -> bool:
	return clearing != null and clearing.is_built(point.x, point.y)


## Sobre a terra batida de um lugar a cor do chão não é de relva: a lâmina que nasce na beira dela
## sairia avermelhada.
func _is_bare_earth(point: Vector2) -> bool:
	return clearing != null and clearing.pads.earth_share(point.x, point.y) > 0.0


## Os vértices do pedaço que caem no ladrilho: altura, se aceita grama e a cor do bioma.
func _tile_samples(chunk: WildsChunk, corner: Vector2) -> Dictionary:
	var heights: PackedFloat32Array = PackedFloat32Array()
	var accepts: PackedByteArray = PackedByteArray()
	var colors: PackedColorArray = PackedColorArray()
	var floor_index: int = 0 if streamer == null else streamer.terrain.floor_index
	var first: Vector2i = Vector2i(
		((corner - Vector2(chunk.coords) * WildsChunk.SIZE) / WildsChunk.CELL).round()
	)

	for index in SAMPLES_PER_TILE * SAMPLES_PER_TILE:
		var sample: Vector2i = first + Vector2i(index % SAMPLES_PER_TILE, index / SAMPLES_PER_TILE)
		var vertex: int = sample.y * WildsChunk.SAMPLES_PER_SIDE + sample.x
		var color: Color = chunk.colors[vertex]
		var world: Vector2 = corner + Vector2(sample - first) * WildsChunk.CELL
		var is_grassland: bool = color.a < SHORE_LIMIT and chunk.normals[vertex].y > FLATNESS_LIMIT

		heights.append(chunk.heights[vertex])
		colors.append(WildsChunkBuilder.MEADOW_GRASS if _is_bare_earth(world) else color)
		accepts.append(int(is_grassland and not _is_town_ground(world)))

	return {
		"heights": heights,
		"accepts": accepts,
		"colors": colors,
		"trodden": treads.on_tile(tile_of(corner.x, corner.y)),
		"wheat": WheatTufts.samples_in(corner, clearing, floor_index),
	}


func _tile_node(grown: Dictionary) -> MultiMeshInstance3D:
	var corner: Vector2 = Vector2(grown["coords"]) * TILE_SIZE
	var heights: PackedFloat32Array = grown["samples"]["heights"]
	var low: float = Array(heights).min()
	var high: float = Array(heights).max()
	var bounds: AABB = AABB(
		Vector3(0.0, low - CULL_MARGIN, 0.0),
		Vector3(TILE_SIZE, high - low + CULL_MARGIN * 2.0, TILE_SIZE)
	)
	var material: ShaderMaterial = _material_for(grown["coords"])
	var split: Array[PackedFloat32Array] = grown["tufts"]
	var tile: MultiMeshInstance3D = WildsGrassMesh.make_tile_mesh(
		_blades, split[0], material, bounds
	)
	var colors: PackedColorArray = grown["samples"]["colors"]

	tile.position = Vector3(corner.x, 0.0, corner.y)
	WildsGrassMesh.tint_tile(tile, colors, SAMPLES_PER_TILE)

	for part: Array in [[FLOWERS_NODE, _tuft, split[1]], [WHEAT_NODE, _wheat, split[2]]]:
		if part[2].is_empty():
			continue

		var tufts: MultiMeshInstance3D = WildsGrassMesh.make_tile_mesh(
			part[1], part[2], material, bounds
		)

		tufts.name = part[0]
		WildsGrassMesh.tint_tile(tufts, colors, SAMPLES_PER_TILE)
		tile.add_child(tufts)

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
	var road_map: WildsRoadMap = WildsRoadside.map_near(clearing, corner)
	var lawn: Rect2 = WildsRoadside.lawn_near(clearing, corner)
	var trodden: PackedVector3Array = samples["trodden"]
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

		var flower: float = fields.flower_at(corner.x + spot.x, corner.y + spot.y, flower_roll)
		var offset: int = written * stride
		var height: float = tuft_scale

		if road_map != null:
			var road_spot: Vector3 = road_map.spot_at(corner.x + spot.x, corner.y + spot.y)

			height *= WildsRoadside.tuft_height(road_spot, draw)

		height *= WildsRoadside.LAWN_HEIGHT if lawn.has_point(corner + spot) else 1.0
		height *= WildsGrassTreads.height_at(trodden, corner + spot, draw)

		var wheat: Vector2 = WheatTufts.at(samples["wheat"], grid, height / tuft_scale)

		if height <= 0.0 or (wheat.x > 0.0 and is_near and draw > WheatTufts.NEAR_SHARE):
			continue

		if wheat.x > 0.0:
			height = wheat.x
			variety.y = wheat.y
			flower = WheatTufts.CODE

		buffer[offset + 0] = tuft_scale
		buffer[offset + 3] = spot.x
		buffer[offset + 5] = height
		buffer[offset + 7] = WildsGrassMesh.height_in_tile(heights, grid)
		buffer[offset + 10] = tuft_scale
		buffer[offset + 11] = spot.y
		buffer[offset + 12] = variety.x
		buffer[offset + 13] = variety.y
		buffer[offset + 14] = draw
		buffer[offset + 15] = flower
		written += 1

	buffer.resize(written * stride)

	return buffer
