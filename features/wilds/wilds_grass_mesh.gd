class_name WildsGrassMesh
extends RefCounted
## Malha procedural dos tufos de grama e flores silvestres do mundo gerado (WildsGrass).
## Mantém o mesmo tamanho base do GrassCover, mas acrescenta:
## - índice da lâmina em COLOR.a (variação de cor e folhas secas amareladas dentro da moita);
## - caule fino visível sob a flor (COLOR.b = 1);
## - cabeça de flor levemente em taça com 20 segmentos de borda para o shader esculpir 5 pétalas
##   (papoula/margarida/violeta) ou 10 pétalas (centáurea) e botões fechados sem recorte alfa.

const BLADES_PER_TUFT: int = 6
const SEGMENTS_PER_BLADE: int = 3
const VERTICES_PER_BLADE: int = SEGMENTS_PER_BLADE * 2 + 1
## Dobras que a lâmina perde com a distância: os níveis dela (do pé para a ponta) que ficam em cada
## degrau e quanto ela pode sair do lugar (m) para o motor trocar; em 1080p, a uns 16 e 40 m.
const ALL_LEVELS: PackedInt32Array = [0, 1, 2]
const LEVELS_BY_ERROR: Dictionary[float, PackedInt32Array] = {0.017: [0, 2], 0.043: [0]}
const BLADE_WIDTH: float = 0.055
## Barriga de pincel em três folhas, alternadas com fitas finas. Só muda a
## primeira dobra, descartada no primeiro LOD; o perfil de longe fica idêntico.
## As áreas da malha completa continuam dentro do orçamento antigo.
const BLADE_MIDDLE_WIDTH: PackedFloat32Array = [1.05, 0.44, 0.99, 0.43, 0.96, 0.35]
const BLADE_HEIGHT: float = 0.5
const TUFT_SPREAD: float = 0.13
const BLADE_LEAN: float = 0.12
const HEAD_HEIGHT: float = BLADE_HEIGHT * 1.04
const HEAD_RADIUS: float = 0.088
const CUP_RIM_LIFT: float = 0.024
const CUP_CENTER_DROP: float = 0.008
## 20 segmentos: divisível por 5 (papoula/margarida com ombros arredondados) e por 10 (centáurea).
const HEAD_SEGMENTS: int = 20
const STEM_HALF_WIDTH: float = 0.008
const SEED: int = 7331
## Limites de variedade determinística por flor (tamanho, inclinação e chance de botão fechado).
const SIZE_RANGE: Vector2 = Vector2(0.76, 1.32)
const TILT_RANGE: Vector2 = Vector2(0.12, 0.62)
const BUD_CHANCE: float = 0.14
const BUD_SIZE_RANGE: Vector2 = Vector2(0.46, 0.62)


## Empacota variedade da flor para INSTANCE_CUSTOM.xy:
## x = escala positiva (flor aberta) ou negativa (botão fechado); y = inclinação em radianos.
static func pack_flower_variety(size_roll: float, tilt_roll: float, bud_roll: float) -> Vector2:
	var tilt: float = lerpf(TILT_RANGE.x, TILT_RANGE.y, clampf(tilt_roll, 0.0, 1.0))
	var scale: float

	if bud_roll < BUD_CHANCE:
		scale = -lerpf(BUD_SIZE_RANGE.x, BUD_SIZE_RANGE.y, clampf(size_roll, 0.0, 1.0))
	else:
		scale = lerpf(SIZE_RANGE.x, SIZE_RANGE.y, clampf(size_roll, 0.0, 1.0))

	return Vector2(scale, tilt)


static func is_bud_code(packed_size: float) -> bool:
	return packed_size < -0.01


## Separa o buffer de tufos em [sem flor, com flor, trigo] (16 floats por instância; código da flor
## no 15, negativo no trigo).
static func split_by_flower(buffer: PackedFloat32Array) -> Array[PackedFloat32Array]:
	var stride: int = GrassCover.FLOATS_PER_INSTANCE
	@warning_ignore("integer_division")
	var count: int = buffer.size() / stride
	var plain: PackedFloat32Array = PackedFloat32Array()
	var flowered: PackedFloat32Array = PackedFloat32Array()
	var wheat: PackedFloat32Array = PackedFloat32Array()

	for index in count:
		var start: int = index * stride
		var entry: PackedFloat32Array = buffer.slice(start, start + stride)

		if buffer[start + stride - 1] > 0.0:
			flowered.append_array(entry)
		elif buffer[start + stride - 1] < 0.0:
			wheat.append_array(entry)
		else:
			plain.append_array(entry)

	return [plain, flowered, wheat]


## Monta um MultiMeshInstance3D de tufos com o buffer dado, sem sombra e com a caixa de corte.
static func make_tile_mesh(
	mesh: ArrayMesh, buffer: PackedFloat32Array, material: ShaderMaterial, bounds: AABB
) -> MultiMeshInstance3D:
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var tufts: MultiMesh = MultiMesh.new()

	tufts.transform_format = MultiMesh.TRANSFORM_3D
	tufts.use_custom_data = true
	tufts.mesh = mesh
	@warning_ignore("integer_division")
	tufts.instance_count = buffer.size() / GrassCover.FLOATS_PER_INSTANCE
	tufts.buffer = buffer
	instance.multimesh = tufts
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = bounds

	return instance


## A cor do bioma nos quatro cantos do ladrilho, relativa à relva de referência da grama.
static func tint_tile(
	tile: MultiMeshInstance3D, colors: PackedColorArray, samples_per_tile: int
) -> void:
	var last: int = samples_per_tile - 1
	var reference: Color = WildsChunkBuilder.MEADOW_GRASS.srgb_to_linear()
	var corners: Dictionary[StringName, int] = {
		&"tint_low_x_low_z": 0,
		&"tint_high_x_low_z": last,
		&"tint_low_x_high_z": last * samples_per_tile,
		&"tint_high_x_high_z": last * samples_per_tile + last,
	}

	for parameter in corners:
		var color: Color = colors[corners[parameter]].srgb_to_linear()
		var tint: Vector3 = Vector3(
			color.r / reference.r, color.g / reference.g, color.b / reference.b
		)

		tile.set_instance_shader_parameter(parameter, tint)


## Constrói a malha só de lâminas (tufos sem flor: 30 triângulos em vez de 52).
static func blades_mesh() -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()

	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blades(surface)

	return _with_lods(surface)


## Constrói a malha única do tufo (lâminas + caule + cabeça em taça).
static func tuft_mesh() -> ArrayMesh:
	var surface: SurfaceTool = SurfaceTool.new()
	var stem_first: int = BLADES_PER_TUFT * VERTICES_PER_BLADE
	var head_first: int = stem_first + 4

	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_blades(surface)
	_add_flower_stem(surface, stem_first)
	_add_cupped_flower_head(surface, head_first)

	return _with_lods(surface)


## A malha de surface com as lâminas mais simples para longe (caule e flor vão sempre inteiros).
static func _with_lods(surface: SurfaceTool) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var lods: Dictionary = {}
	var arrays: Array
	var rest: PackedInt32Array

	surface.generate_normals()
	arrays = surface.commit_to_arrays()
	rest = arrays[Mesh.ARRAY_INDEX].slice(_blade_indices(ALL_LEVELS).size())

	for error in LEVELS_BY_ERROR:
		lods[error] = _blade_indices(LEVELS_BY_ERROR[error]) + rest

	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)

	return mesh


static func _add_blades(surface: SurfaceTool) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var blade_vertices: int = BLADES_PER_TUFT * VERTICES_PER_BLADE
	var bases: Array[Vector3] = []
	var leans: Array[Vector3] = []
	var heights: PackedFloat32Array = PackedFloat32Array()

	random.seed = SEED

	for _blade in BLADES_PER_TUFT:
		var around: float = random.randf() * TAU

		bases.append(Vector3(cos(around), 0.0, sin(around)) * random.randf() * TUFT_SPREAD)
		leans.append(
			Vector3(cos(around), 0.0, sin(around)) * BLADE_LEAN * random.randf_range(0.4, 1.0)
		)
		heights.append(BLADE_HEIGHT * random.randf_range(0.62, 1.0))

	for index in blade_vertices:
		_add_blade_vertex(surface, index, bases, leans, heights)

	for index in _blade_indices(ALL_LEVELS):
		surface.add_index(index)


static func _add_blade_vertex(
	surface: SurfaceTool,
	index: int,
	bases: Array[Vector3],
	leans: Array[Vector3],
	heights: PackedFloat32Array
) -> void:
	@warning_ignore("integer_division")
	var blade: int = index / VERTICES_PER_BLADE
	var step: int = index % VERTICES_PER_BLADE
	@warning_ignore("integer_division")
	var segment: int = step / 2
	var level: float = minf(float(segment) / float(SEGMENTS_PER_BLADE), 1.0)
	var side: float = 0.0 if step == VERTICES_PER_BLADE - 1 else float(step % 2) * 2.0 - 1.0
	var facing: Vector3 = leans[blade].normalized().cross(Vector3.UP)
	var width: float = BLADE_WIDTH * (1.0 - level * 0.85) * 0.5
	var bend: Vector3 = leans[blade] * level * level

	if segment == 1:
		# Só a primeira dobra recebe a silhueta de pincel; vértices retidos
		# por ambos os LODs usam exatamente a conta original.
		width = BLADE_WIDTH * BLADE_MIDDLE_WIDTH[blade] * 0.5
		bend *= 0.8

	var point: Vector3 = (
		bases[blade] + Vector3.UP * heights[blade] * level + bend + facing * side * width
	)
	var blade_id: float = float(blade) / float(maxi(BLADES_PER_TUFT - 1, 1))

	surface.set_color(Color(0.0, 0.0, 0.0, blade_id))
	surface.set_uv(Vector2(side * 0.5 + 0.5, level))
	surface.add_vertex(point)


## Triângulos de todas as lâminas usando só os vértices de levels e a ponta.
static func _blade_indices(levels: PackedInt32Array) -> PackedInt32Array:
	var indices: PackedInt32Array = PackedInt32Array()

	for segment in BLADES_PER_TUFT * levels.size():
		@warning_ignore("integer_division")
		var blade_first: int = segment / levels.size() * VERTICES_PER_BLADE
		var step: int = segment % levels.size()
		var low: int = blade_first + levels[step] * 2
		var high: int

		if step == levels.size() - 1:
			indices.append_array([low, low + 1, blade_first + VERTICES_PER_BLADE - 1])
			continue

		high = blade_first + levels[step + 1] * 2
		indices.append_array([low, low + 1, high, low + 1, high + 1, high])

	return indices


## Caule fino da base até a cabeça da flor (COLOR.b = 1); some nos tufos sem flor.
static func _add_flower_stem(surface: SurfaceTool, first: int) -> void:
	var stem_color: Color = Color(0.0, 0.0, 1.0, 1.0)
	var top_y: float = HEAD_HEIGHT - CUP_CENTER_DROP

	surface.set_color(stem_color)
	surface.set_uv(Vector2(0.0, 0.0))
	surface.add_vertex(Vector3(-STEM_HALF_WIDTH, 0.0, 0.0))
	surface.set_color(stem_color)
	surface.set_uv(Vector2(1.0, 0.0))
	surface.add_vertex(Vector3(STEM_HALF_WIDTH, 0.0, 0.0))
	surface.set_color(stem_color)
	surface.set_uv(Vector2(0.0, 1.0))
	surface.add_vertex(Vector3(-STEM_HALF_WIDTH * 0.75, top_y, 0.0))
	surface.set_color(stem_color)
	surface.set_uv(Vector2(1.0, 1.0))
	surface.add_vertex(Vector3(STEM_HALF_WIDTH * 0.75, top_y, 0.0))
	surface.add_index(first)
	surface.add_index(first + 1)
	surface.add_index(first + 2)
	surface.add_index(first + 1)
	surface.add_index(first + 3)
	surface.add_index(first + 2)


## Cabeça em taça (centro afundado e borda levantada). UV mapeia o disco polar [0..1]x[0..1]
## centrado em (0.5, 0.5); COLOR.r = 1 marca a cabeça e COLOR.g = 1 o centro.
static func _add_cupped_flower_head(surface: SurfaceTool, first: int) -> void:
	surface.set_color(Color(1.0, 1.0, 0.0, 1.0))
	surface.set_uv(Vector2(0.5, 0.5))
	surface.add_vertex(Vector3(0.0, HEAD_HEIGHT - CUP_CENTER_DROP, 0.0))

	for step in HEAD_SEGMENTS:
		var around: float = TAU * float(step) / float(HEAD_SEGMENTS)
		var dir_x: float = cos(around)
		var dir_z: float = sin(around)

		surface.set_color(Color(1.0, 0.0, 0.0, 1.0))
		surface.set_uv(Vector2(dir_x * 0.5 + 0.5, dir_z * 0.5 + 0.5))
		surface.add_vertex(
			Vector3(dir_x * HEAD_RADIUS, HEAD_HEIGHT + CUP_RIM_LIFT, dir_z * HEAD_RADIUS)
		)

	for step in HEAD_SEGMENTS:
		surface.add_index(first)
		surface.add_index(first + 1 + step)
		surface.add_index(first + 1 + (step + 1) % HEAD_SEGMENTS)


## Altura do chão num ponto do ladrilho, da mistura dos quatro vértices em volta.
static func height_in_tile(heights: PackedFloat32Array, grid: Vector2) -> float:
	var cell: Vector2i = Vector2i(grid.floor()).clampi(0, WildsGrass.CELLS_PER_TILE - 1)
	var share: Vector2 = (grid - Vector2(cell)).clampf(0.0, 1.0)
	var first: int = cell.y * WildsGrass.SAMPLES_PER_TILE + cell.x
	var near_row: float = lerpf(heights[first], heights[first + 1], share.x)
	var far_row: float = lerpf(
		heights[first + WildsGrass.SAMPLES_PER_TILE],
		heights[first + WildsGrass.SAMPLES_PER_TILE + 1],
		share.x
	)

	return lerpf(near_row, far_row, share.y)
