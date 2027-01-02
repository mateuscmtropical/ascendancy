class_name WildsFarGrass
extends Node3D
## Capim de longe de um pedaço do mundo gerado: continua o WildsGrass (que encolhe entre 45 e 65 m)
## até o fim dos pedaços carregados, em duas faixas cada vez mais simples. Cada lâmina é um
## triângulo só, virado para a câmera e mais largo quanto mais longe (far_grass.gdshader). A malha é
## a mesma para todos os pedaços; a altura e a cor do chão saem de duas texturas feitas dos vértices
## do pedaço, então montar um pedaço não percorre lâmina nenhuma. Mora dentro do WildsChunkView:
## carrega e some com ele.

enum Band { MIDDLE, HORIZON }

const GROUP: StringName = &"wilds_far_grass"
const MATERIAL: ShaderMaterial = preload("res://art/materials/far_grass.tres")
## O que o material de cada pedaço tem igual ao de todos; o resto é do pedaço ou o padrão do shader.
const SHARED_PARAMETERS: Array[StringName] = [&"detail_noise", &"built_rects", &"built_rect_count"]
## Lado do canteiro repetido pelo pedaço (cada repetição gira um quarto de volta ao acaso).
const PATCH_SIZE: float = 16.0
const PATCHES_PER_SIDE: int = int(WildsChunk.SIZE / PATCH_SIZE)
const BLADES_PER_SQUARE_METER: Dictionary[Band, float] = {Band.MIDDLE: 5.0, Band.HORIZON: 0.9}
## Distância da câmera em que a faixa nasce (x a y) e some (z a w). Cada uma já está cheia quando a
## anterior (antes da primeira, o WildsGrass) começa a encolher: sem faixa pelada no meio.
const SHOWN_FROM_TO: Dictionary[Band, Vector4] = {
	Band.MIDDLE: Vector4(26.0, 44.0, 140.0, 190.0),
	Band.HORIZON: Vector4(130.0, 180.0, 330.0, 385.0),
}
## Do meio do pedaço ao canto dele: folga do corte por distância do nó inteiro.
const CHUNK_REACH: float = WildsChunk.SIZE * 0.75
const CULL_MARGIN: float = 2.0
## growth_at já zera a vegetação a partir de alfa 0,30. A folga mantém conservadora
## a decisão da CPU mesmo com arredondamento na interpolação do sampler.
const CERTAINLY_BARE_ALPHA: float = 0.31
## Bem maior que o erro das transformações no limite de 5 km do mundo.
const PATCH_EDGE_MARGIN: float = 0.05
const SEED: int = 9043

## Amostras de flor por lado do pedaço (uma a cada 4 m).
const FIELD_SAMPLES: int = 17

static var _fields: WildsFlowerFields = WildsFlowerFields.new(0)
static var _built_rects: Array[Rect2] = []
static var _patch_by_band: Dictionary[Band, ArrayMesh] = {}
## As faixas que a grama perdeu agora (WildsGrass): o pedaço que carrega depois também as recebe.
static var _cut_lines: PackedVector4Array = PackedVector4Array()
static var _cut_axes: PackedVector4Array = PackedVector4Array()
static var _cut_half_widths: PackedFloat32Array = PackedFloat32Array()
static var _cut_count: int = 0

var _material: ShaderMaterial = _own_material()
var _area: Rect2
## Nenhum queimado toca o pedaço e o material já sabe (cut_count zero): nada a reenviar.
var _is_clear_of_cuts: bool = false


func _ready() -> void:
	add_to_group(GROUP)
	_apply_cuts()


## A grama de perto mudou as faixas cortadas e queimadas: a de longe só liga os queimados que
## tocam cada pedaço (cortes de lâmina nem aparecem na grama de longe).
static func show_cuts(
	tree: SceneTree,
	lines: PackedVector4Array,
	axes: PackedVector4Array,
	half_widths: PackedFloat32Array,
	count: int
) -> void:
	var masks: Dictionary[Vector2i, Vector2i] = WildsGrassCuts.masks_by_tile(
		lines, half_widths, count, WildsChunk.SIZE, true
	)

	_cut_lines = lines
	_cut_axes = axes
	_cut_half_widths = half_widths
	_cut_count = count

	for grass: WildsFarGrass in tree.get_nodes_in_group(GROUP):
		grass._show_mask(masks.get(grass._chunk_coords(), Vector2i.ZERO))


static func build(chunk: WildsChunk) -> WildsFarGrass:
	var grass: WildsFarGrass = WildsFarGrass.new()
	var low: float
	var high: float
	var bounds: AABB

	prepare(chunk)
	low = chunk.height_range.x - CULL_MARGIN
	high = chunk.height_range.y + CULL_MARGIN
	bounds = AABB(Vector3(0.0, low, 0.0), Vector3(WildsChunk.SIZE, high - low, WildsChunk.SIZE))
	grass.name = "FarGrass"
	grass._area = chunk.area()
	var kept: PackedInt32Array = grass._outside_town(chunk.grass_patches)

	if kept.is_empty():
		return grass

	grass._material.set_shader_parameter(
		&"chunk_relief", ImageTexture.create_from_image(chunk.grass_relief)
	)
	grass._material.set_shader_parameter(
		&"chunk_colors",
		ImageTexture.create_from_image(
			_sample_image(chunk.colors.to_byte_array(), Image.FORMAT_RGBAF)
		)
	)
	grass._material.set_shader_parameter(&"chunk_corner", chunk.area().position)
	grass._material.set_shader_parameter(
		&"flower_fields", ImageTexture.create_from_image(chunk.grass_flowers)
	)

	for band: Band in SHOWN_FROM_TO:
		grass.add_child(grass._band_node(band, bounds, hash(chunk.coords), kept))

	return grass


## Mesmos retângulos e mesmos pés que o shader testa em coordenadas do mundo.
## Na divisa fica com o desenho antigo; só omite o canteiro inteiro estritamente dentro.
func _outside_town(soil: PackedInt32Array) -> PackedInt32Array:
	var touching: Array[Rect2] = []

	for rect in _built_rects:
		if rect.intersects(_area.grow(PATCH_EDGE_MARGIN), true):
			touching.append(rect)

	if touching.is_empty():
		if not _built_rects.is_empty():
			_material.set_shader_parameter(&"built_rect_count", 0)

		return soil

	var kept: PackedInt32Array = PackedInt32Array()
	for index in soil:
		@warning_ignore("integer_division")
		var offset: Vector2 = Vector2(index % PATCHES_PER_SIDE, index / PATCHES_PER_SIDE)
		var patch := Rect2(_area.position + offset * PATCH_SIZE, Vector2.ONE * PATCH_SIZE)
		var guarded: Rect2 = patch.grow(PATCH_EDGE_MARGIN)

		if not touching.any(func(rect: Rect2) -> bool: return rect.encloses(guarded)):
			kept.append(index)

	return kept


## As contas do capim de chunk, uma vez só. Pode rodar na thread que monta o pedaço.
static func prepare(chunk: WildsChunk) -> void:
	var heights: Array

	if chunk.grass_relief != null:
		return

	heights = Array(chunk.heights)
	chunk.height_range = Vector2(heights.min(), heights.max())
	chunk.grass_flowers = _field_image(chunk.area())
	chunk.grass_relief = _relief_image(chunk)
	chunk.grass_patches = _drawable_patches(chunk.colors)


## As lâminas de um canteiro nunca saem do quadrado, qualquer que seja o quarto de
## volta. Só retiramos o canteiro se até o anel de texels vizinhos é todo nu. Logo
## a bilinear de relief.a dá crescimento zero em TODOS os pés: os três vértices
## coincidem já antes de vento, flores, crateras e cortes no shader.
static func _drawable_patches(colors: PackedColorArray) -> PackedInt32Array:
	var kept: PackedInt32Array = PackedInt32Array()
	var cells: int = int(PATCH_SIZE / WildsChunk.CELL)
	var last: int = WildsChunk.CELLS_PER_SIDE

	for row in PATCHES_PER_SIDE:
		for col in PATCHES_PER_SIDE:
			var first: Vector2i = (Vector2i(col, row) * cells - Vector2i.ONE).max(Vector2i.ZERO)
			var end: Vector2i = (Vector2i(col + 1, row + 1) * cells + Vector2i.ONE).mini(last)

			if _can_grow(colors, first, end):
				kept.append(row * PATCHES_PER_SIDE + col)

	return kept


static func _can_grow(colors: PackedColorArray, first: Vector2i, last: Vector2i) -> bool:
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			if not (colors[z * WildsChunk.SAMPLES_PER_SIDE + x].a >= CERTAINLY_BARE_ALPHA):
				return true

	return false


## Os pedaços montados daqui em diante têm as flores desta semente e nenhum capim no chão da vila.
static func open_world(world_seed: int, clearing: WildsClearing) -> void:
	var rects: Array[Rect2] = []
	var corners: PackedVector4Array = PackedVector4Array()

	_fields = WildsFlowerFields.new(world_seed)

	if clearing != null:
		rects = clearing.built_rects()

	for rect in rects:
		corners.append(Vector4(rect.position.x, rect.position.y, rect.end.x, rect.end.y))

	_built_rects = rects.slice(0, WildsTownEdge.SHADER_RECTS)
	corners.resize(WildsTownEdge.SHADER_RECTS)
	MATERIAL.set_shader_parameter(&"built_rects", corners)
	MATERIAL.set_shader_parameter(&"built_rect_count", rects.size())


## O capim afunda e queima com o chão de cratera de area; ground null = chão inteiro de novo.
# ponytail: um pedaço sobre dois chões de cratera só lê um deles; pôr um segundo par de texturas no
# shader se aparecer capim dentro de uma cratera vista de longe.
func lay_on_ground(area: Rect2, ground: BlastGround) -> void:
	_material.set_shader_parameter(&"has_crater", ground != null)

	if ground == null:
		return

	_material.set_shader_parameter(
		&"crater_rect", Vector3(area.position.x, area.position.y, area.size.x)
	)

	for parameter: StringName in [&"height_texture", &"mask_texture"]:
		_material.set_shader_parameter(
			parameter, ground.surface_material.get_shader_parameter(parameter)
		)


## MATERIAL.duplicate() pergunta os parâmetros do shader à thread de desenho e espera por ela: cada
## pedaço novo segurava o jogo por um quadro inteiro.
static func _own_material() -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()

	material.shader = MATERIAL.shader

	for parameter in SHARED_PARAMETERS:
		material.set_shader_parameter(parameter, MATERIAL.get_shader_parameter(parameter))

	return material


## Vermelho = tipo de campo (WildsFlowerFields.FieldKind), verde = que parte dos tufos tem flor.
static func _field_image(area: Rect2) -> Image:
	var bytes: PackedByteArray = PackedByteArray()
	var spacing: float = area.size.x / (FIELD_SAMPLES - 1)

	for index in FIELD_SAMPLES * FIELD_SAMPLES:
		@warning_ignore("integer_division")
		var cell: Vector2 = Vector2(index % FIELD_SAMPLES, index / FIELD_SAMPLES)
		var spot: Vector2 = area.position + cell * spacing

		bytes.append(_fields.field_kind_at(spot.x, spot.y))
		bytes.append(roundi(_fields.patch_share_at(spot.x, spot.y) * 255.0))

	return Image.create_from_data(FIELD_SAMPLES, FIELD_SAMPLES, false, Image.FORMAT_RG8, bytes)


## Por vértice: altura, quanto ela sobe do vizinho do oeste ao do leste e do norte ao do sul,
## e quanto o chão é areia de margem. Na borda a diferença atravessa a emenda: vem da normal
## do chão, calculada com uma fileira a mais em volta do pedaço.
static func _relief_image(chunk: WildsChunk) -> Image:
	var side: int = WildsChunk.SAMPLES_PER_SIDE
	var last: int = side - 1
	var heights: PackedFloat32Array = chunk.heights
	var relief: PackedFloat32Array = PackedFloat32Array()

	relief.resize(heights.size() * 4)

	for vertex in heights.size():
		var x: int = vertex % side
		@warning_ignore("integer_division")
		var z: int = vertex / side
		var row: int = z * side

		relief[vertex * 4] = heights[vertex]
		relief[vertex * 4 + 1] = heights[row + mini(x + 1, last)] - heights[row + maxi(x - 1, 0)]
		relief[vertex * 4 + 2] = (
			heights[mini(z + 1, last) * side + x] - heights[maxi(z - 1, 0) * side + x]
		)
		relief[vertex * 4 + 3] = chunk.colors[vertex].a

		# A diferença unilateral na borda deixava a ladeira mais plana de um lado da emenda.
		# Recupera a diferença central (a mesma nos dois pedaços) da normal que já foi calculada.
		if x == 0 or x == last or z == 0 or z == last:
			var normal: Vector3 = chunk.normals[vertex]
			var span: float = 2.0 * WildsChunk.CELL / normal.y

			relief[vertex * 4 + 1] = -normal.x * span
			relief[vertex * 4 + 2] = -normal.z * span

	return _sample_image(relief.to_byte_array(), Image.FORMAT_RGBAF)


static func _sample_image(bytes: PackedByteArray, format: Image.Format) -> Image:
	var side: int = WildsChunk.SAMPLES_PER_SIDE

	return Image.create_from_data(side, side, false, format, bytes)


func _apply_cuts() -> void:
	var mask: Vector2i = WildsGrassCuts.mask_for_area(
		_area, _cut_lines, _cut_half_widths, _cut_count, true
	)

	_show_mask(mask)


## Só os queimados de mask chegam ao material; sem nenhum (e já sabido) nada é reenviado.
func _show_mask(mask: Vector2i) -> void:
	if mask == Vector2i.ZERO and _is_clear_of_cuts:
		return

	_is_clear_of_cuts = mask == Vector2i.ZERO

	if _is_clear_of_cuts:
		_material.set_shader_parameter(&"cut_count", 0)
		_material.set_shader_parameter(&"cut_mask", Vector2i.ZERO)

		return

	WildsGrassCuts.apply_to_material(_material, _cut_lines, _cut_axes, _cut_half_widths, _cut_count)
	_material.set_shader_parameter(&"cut_mask", mask)


func _chunk_coords() -> Vector2i:
	return Vector2i((_area.position / WildsChunk.SIZE).round())


func _band_node(
	band: Band, bounds: AABB, turns: int, kept: PackedInt32Array
) -> MultiMeshInstance3D:
	var node: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var patches: MultiMesh = MultiMesh.new()
	var shown: Vector4 = SHOWN_FROM_TO[band]

	patches.transform_format = MultiMesh.TRANSFORM_3D
	patches.mesh = _patch_mesh(band)
	patches.instance_count = kept.size()

	for entry in kept.size():
		var index: int = kept[entry]
		@warning_ignore("integer_division")
		var cell: Vector3 = Vector3(index % PATCHES_PER_SIDE, 0.0, index / PATCHES_PER_SIDE)
		var quarter: float = float((turns >> (index * 2)) & 3) * PI / 2.0
		var middle: Vector3 = (cell + Vector3(0.5, 0.0, 0.5)) * PATCH_SIZE

		patches.set_instance_transform(entry, Transform3D(Basis(Vector3.UP, quarter), middle))

	node.name = Band.find_key(band)
	node.multimesh = patches
	node.material_override = _material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = bounds
	node.visibility_range_begin = maxf(shown.x - CHUNK_REACH, 0.0)
	node.visibility_range_end = shown.w + CHUNK_REACH
	node.set_instance_shader_parameter(&"shown_from_to", shown)

	return node


## Canteiro de lâminas espalhadas por igual, centrado no nó: três vértices no pé da lâmina; UV.x é o
## lado (0 e 1; 0,5 na ponta), UV.y vai do pé à ponta e COLOR.rg é o sorteio dela.
static func _patch_mesh(band: Band) -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var per_side: int = roundi(PATCH_SIZE * sqrt(BLADES_PER_SQUARE_METER[band]))
	var spacing: float = PATCH_SIZE / per_side

	if _patch_by_band.has(band):
		return _patch_by_band[band]

	random.seed = SEED + band
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in per_side * per_side:
		@warning_ignore("integer_division")
		var cell: Vector2 = Vector2(index % per_side, index / per_side)
		var jitter: Vector2 = Vector2(random.randf(), random.randf())
		var foot: Vector2 = (cell + jitter) * spacing - Vector2.ONE * PATCH_SIZE / 2.0

		surface.set_color(Color(random.randf(), random.randf(), 0.0))
		surface.set_uv(Vector2(0.0, 0.0))
		surface.add_vertex(Vector3(foot.x, 0.0, foot.y))
		surface.set_uv(Vector2(0.5, 1.0))
		surface.add_vertex(Vector3(foot.x, 0.0, foot.y))
		surface.set_uv(Vector2(1.0, 0.0))
		surface.add_vertex(Vector3(foot.x, 0.0, foot.y))

	_patch_by_band[band] = surface.commit()

	return _patch_by_band[band]
