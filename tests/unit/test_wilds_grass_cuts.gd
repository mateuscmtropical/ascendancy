extends GutTest
## Máscara de cortes por ladrilho e pedaço (WildsGrassCuts, WildsGrass, WildsFarGrass): garante que
## ladrilhos e pedaços longe dos cortes pulam o laço do shader, far_grass ignora cortes de lâmina,
## o queimado da carga ocupa 1 faixa e cut_share mascarado bate exato com a varredura inteira.

const SEED: int = 1337
const FULL_MASK: Vector2i = Vector2i(65535, 65535)

var _stage: Node3D


func before_each() -> void:
	_stage = Node3D.new()
	add_child_autofree(_stage)


func after_each() -> void:
	WildsFarGrass.show_cuts(
		get_tree(), PackedVector4Array(), PackedVector4Array(), PackedFloat32Array(), 0
	)


## Sem cut_mask, todos os ladrilhos percorriam todos os cortes no vertex shader. Com cut_mask, os
## ladrilhos longe recebem (0, 0) e os tocados recebem só os bits dos cortes que os alcançam
## (tanto nos bits 0..15 quanto nos bits 16..31), inclusive nos nós filhos Flowers e nos ladrilhos
## que entram depois do corte.
func test_per_tile_cut_mask_is_zero_on_distant_tiles_and_sets_bits_on_touched_tiles() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var tile_zero: MultiMeshInstance3D = _tile_with_flowers()
	var tile_one: MultiMeshInstance3D = _tile_with_flowers()
	var tile_far: MultiMeshInstance3D = _tile_with_flowers()
	var tile_late: MultiMeshInstance3D = _tile_with_flowers()
	var mask_zero: Vector2i
	var mask_one: Vector2i

	grass.world_seed = SEED
	_stage.add_child(grass)
	grass._put_tile(Vector2i(0, 0), true, tile_zero)
	grass._put_tile(Vector2i(1, 0), true, tile_one)
	grass._put_tile(Vector2i(-4, -4), true, tile_far)

	# Corte 0 no ladrilho (0, 0).
	grass.cut_along(Vector3(2.0, 0.0, 4.0), Vector3(10.0, 0.0, 4.0), 1.5)

	# Cortes 1..16 no ladrilho (5, 5) para empurrar o queimado seguinte para o bit 17 (metade alta).
	for index in 16:
		grass.cut_along(Vector3(84.0, 0.0, 82.0 + index * 0.2), Vector3(90.0, 0.0, 82.0), 1.0)

	# Queimado 17 no ladrilho (1, 0).
	grass.burn_along(Vector3(20.0, 0.0, 8.0), Vector3(26.0, 0.0, 8.0), 1.5)

	mask_zero = tile_zero.get_instance_shader_parameter(&"cut_mask")
	mask_one = tile_one.get_instance_shader_parameter(&"cut_mask")

	assert_eq(mask_zero, Vector2i(1, 0), "ladrilho (0, 0) só liga o bit 0")
	assert_eq(
		tile_zero.get_node(NodePath(WildsGrass.FLOWERS_NODE)).get_instance_shader_parameter(
			&"cut_mask"
		),
		mask_zero,
		"Flowers acompanha o mesmo cut_mask do ladrilho"
	)
	assert_eq(mask_one, Vector2i(0, 1 << (17 - 16)), "ladrilho (1, 0) liga só o bit 17")
	assert_eq(
		tile_far.get_instance_shader_parameter(&"cut_mask"),
		Vector2i.ZERO,
		"ladrilho longe pula o laço inteiro"
	)
	assert_eq(
		tile_far.get_node(NodePath(WildsGrass.FLOWERS_NODE)).get_instance_shader_parameter(
			&"cut_mask"
		),
		Vector2i.ZERO
	)

	grass._put_tile(Vector2i(5, 5), true, tile_late)
	assert_ne(
		tile_late.get_instance_shader_parameter(&"cut_mask"),
		Vector2i.ZERO,
		"ladrilho novo já entra com o cut_mask dos cortes vivos"
	)

	grass.restore()
	assert_eq(tile_zero.get_instance_shader_parameter(&"cut_mask"), Vector2i.ZERO)
	assert_eq(tile_one.get_instance_shader_parameter(&"cut_mask"), Vector2i.ZERO)
	assert_eq(tile_late.get_instance_shader_parameter(&"cut_mask"), Vector2i.ZERO)


## Um zigue-zague de 10 lâminas chega em 50 trechos intercalados, mais que MAX_CUTS: cada lâmina
## vira uma faixa só, do começo ao fim, e nenhuma sai da relva antes da hora.
func test_a_zigzag_in_many_segments_keeps_every_blade_cut_from_end_to_end() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var step: Vector3 = Vector3(3.3, 0.0, 4.4)
	var blade_count: int = 10
	var segment_count: int = 5

	_stage.add_child(grass)

	for index in blade_count * segment_count:
		var blade_start: Vector3 = Vector3(4.0 * (index % blade_count), 0.0, 0.0)
		var at: Vector3 = blade_start + step * floori(float(index) / blade_count)

		grass.cut_along(at, at + step, 1.0)

	assert_eq(grass.cut_count(), blade_count, "uma faixa por lâmina")
	assert_almost_eq(grass._cut_lines[0], Vector4(0.0, 0.0, 16.5, 22.0), Vector4.ONE * 0.001)


func test_a_turn_another_width_or_a_burn_is_not_joined_to_the_cut() -> void:
	var line: Vector4 = Vector4(0.0, 0.0, 5.0, 0.0)
	var corner: Vector2 = Vector2(5.0, 0.0)
	var ahead: Vector2 = Vector2(10.0, 0.0)

	assert_true(WildsGrassCuts.continues_cut(line, 1.0, corner, ahead, 1.0), "reto: junta")
	assert_false(WildsGrassCuts.continues_cut(line, 1.0, corner, Vector2(9.0, 3.0), 1.0), "curva")
	assert_false(WildsGrassCuts.continues_cut(line, 1.0, corner, Vector2.ZERO, 1.0), "de volta")
	assert_false(WildsGrassCuts.continues_cut(line, 1.0, corner, ahead, 2.0), "mais larga")
	assert_false(WildsGrassCuts.continues_cut(line, -1.0, corner, ahead, 1.0), "queimado")
	assert_false(WildsGrassCuts.continues_cut(line, 1.0, corner, ahead, -1.0), "queimando")


## far_grass só usa o canal de queimado (.y): cortes de lâmina deixam cut_count = 0 em todos os
## pedaços, e queimados só ativam nos pedaços que eles tocam (mantendo o índice original da onda).
func test_far_grass_skips_blade_cuts_and_filters_burns_per_chunk() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var near_chunk: WildsChunk = _flat_chunk(Vector2i(0, 0))
	var far_chunk: WildsChunk = _flat_chunk(Vector2i(4, 4))
	var near_far: WildsFarGrass = WildsFarGrass.build(near_chunk)
	var distant_far: WildsFarGrass = WildsFarGrass.build(far_chunk)
	var late_near: WildsFarGrass

	grass.world_seed = SEED
	_stage.add_child(grass)
	_stage.add_child(near_far)
	_stage.add_child(distant_far)

	# Corte de lâmina (índice 0) dentro de near_chunk: far_grass ignora.
	grass.cut_along(Vector3(10.0, 0.0, 10.0), Vector3(30.0, 0.0, 10.0), 2.5)
	assert_eq(near_far._material.get_shader_parameter(&"cut_count"), 0, "lâmina não vai para longe")
	assert_eq(near_far._material.get_shader_parameter(&"cut_mask"), Vector2i.ZERO)
	assert_eq(distant_far._material.get_shader_parameter(&"cut_count"), 0)

	# Queimado (índice 1) dentro de near_chunk: só near_chunk liga o bit 1; far_chunk segue zerado.
	grass.burn_along(Vector3(10.0, 0.0, 20.0), Vector3(25.0, 0.0, 20.0), 3.0)
	assert_eq(near_far._material.get_shader_parameter(&"cut_count"), 2)
	assert_eq(
		near_far._material.get_shader_parameter(&"cut_mask"),
		Vector2i(1 << 1, 0),
		"só o bit 1 do queimado, preservando o índice para a onda"
	)
	assert_eq(
		distant_far._material.get_shader_parameter(&"cut_count"),
		0,
		"pedaço longe não recebe trabalho nenhum"
	)
	assert_eq(distant_far._material.get_shader_parameter(&"cut_mask"), Vector2i.ZERO)

	late_near = WildsFarGrass.build(near_chunk)
	_stage.add_child(late_near)
	assert_eq(late_near._material.get_shader_parameter(&"cut_mask"), Vector2i(1 << 1, 0))


## Paridade exata: para centenas de pontos (cantos, bordas e interior) em dezenas de ladrilhos,
## avaliar só os bits de mask_for_area dá exatamente o mesmo cut_share que varrer todos os cortes
## (tanto lâmina quanto queimado com onda, e o modo burns_only de far_grass).
func test_masked_cut_share_matches_full_scan_everywhere_for_cuts_and_burns() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var lines: PackedVector4Array = PackedVector4Array()
	var half_widths: PackedFloat32Array = PackedFloat32Array()
	var axes: PackedVector4Array
	var count: int = 24
	var cuts: Dictionary
	var skipped_tiles: int = 0
	var worst_error: float = 0.0
	var worst_burn_error: float = 0.0
	var start: Vector2
	var angle: float
	var length: float
	var end: Vector2
	var width: float
	var coords: Vector2i
	var area: Rect2
	var mask: Vector2i
	var burn_mask: Vector2i
	var errors: Vector2

	random.seed = SEED

	for index in count:
		start = Vector2(random.randf_range(-12.0, 68.0), random.randf_range(-12.0, 68.0))
		angle = random.randf() * TAU
		length = 0.02 if index % 5 == 0 else random.randf_range(3.0, 18.0)
		end = start + Vector2(cos(angle), sin(angle)) * length
		width = random.randf_range(0.6, 3.8)
		lines.append(Vector4(start.x, start.y, end.x, end.y))
		half_widths.append(-width if index % 2 == 1 else width)

	axes = WildsGrassCuts.axes_for(lines, count)
	cuts = {"lines": lines, "axes": axes, "widths": half_widths, "count": count}

	for tile_index in 64:
		@warning_ignore("integer_division")
		coords = Vector2i(tile_index % 8 - 2, tile_index / 8 - 2)
		area = Rect2(Vector2(coords) * WildsGrass.TILE_SIZE, Vector2.ONE * WildsGrass.TILE_SIZE)
		mask = WildsGrassCuts.mask_for_area(area, lines, half_widths, count)
		burn_mask = WildsGrassCuts.mask_for_area(area, lines, half_widths, count, true)
		errors = _worst_tile_error(area, cuts, mask, burn_mask)
		skipped_tiles += int(mask == Vector2i.ZERO)
		worst_error = maxf(worst_error, errors.x)
		worst_burn_error = maxf(worst_burn_error, errors.y)

	assert_lt(worst_error, 0.00001, "máscara por ladrilho nunca perde nenhum corte nem queimado")
	assert_lt(worst_burn_error, 0.00001, "máscara só de queimados bate exato no canal .y")
	assert_gt(skipped_tiles, 10, "ladrilhos fora dos cortes ficam com máscara zero")


## Os eixos pré-calculados batem com a conta original do shader, inclusive para segmento nulo.
func test_precomputed_cut_axes_match_shader_segment_math() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var lines: PackedVector4Array = PackedVector4Array(
		[Vector4(1.0, 2.0, 4.0, 6.0), Vector4(5.0, 5.0, 5.0, 5.0)]
	)
	var axes: PackedVector4Array = WildsGrassCuts.axes_for(lines, 2)
	var shader_axes: PackedVector4Array

	assert_almost_eq(axes[0].x, 0.6, 0.0001)
	assert_almost_eq(axes[0].y, 0.8, 0.0001)
	assert_almost_eq(axes[0].z, 5.0, 0.0001)
	assert_almost_eq(axes[1].z, 0.001, 0.00001, "comprimento mínimo evita divisão por zero")

	grass.world_seed = SEED
	_stage.add_child(grass)
	grass.cut_along(Vector3(1.0, 0.0, 2.0), Vector3(4.0, 0.0, 6.0), 1.5)
	shader_axes = grass._material.get_shader_parameter(&"cut_axes")
	assert_almost_eq(shader_axes[0].x, 0.6, 0.0001)
	assert_almost_eq(shader_axes[0].y, 0.8, 0.0001)
	assert_almost_eq(shader_axes[0].z, 5.0, 0.0001)


## Na carga da bola de fogo, a palma avança ~6,5 cm por passo enquanto a bola incha: antes isso
## falhava o limite de 5 cm e abria 8 faixas no mesmo lugar; agora fica em 1 faixa do raio final.
func test_growing_charge_burns_with_hand_drift_stay_in_one_slot() -> void:
	var grass: WildsGrass = WildsGrass.new()
	var across: Vector3 = Vector3.RIGHT * 0.01
	var charges: Array[float] = [0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]
	var center: Vector3
	var radius: float

	grass.world_seed = SEED
	_stage.add_child(grass)

	for step in charges.size():
		center = Vector3(0.0, 0.0, step * 0.065)
		radius = FireballChargeBurn.ground_radius_for(charges[step])
		grass.burn_along(center - across, center + across, radius)

	assert_eq(grass.cut_count(), 1, "os 8 passos da carga cabem em 1 faixa")
	assert_almost_eq(
		-grass._cut_half_widths[0],
		FireballChargeBurn.ground_radius_for(1.0),
		0.001,
		"mantém o raio final inteiro da carga"
	)


## Garante que os shaders compilam e expõem cut_axes e cut_mask.
func test_grass_shaders_expose_cut_axes_and_cut_mask() -> void:
	var blades_names: Array[StringName] = _uniform_names(WildsGrass.SHADER)
	var far_names: Array[StringName] = _uniform_names(WildsFarGrass.MATERIAL.shader)

	assert_has(blades_names, &"cut_axes")
	assert_true("instance uniform ivec2 cut_mask" in WildsGrass.SHADER.code)
	assert_has(far_names, &"cut_axes")
	assert_has(far_names, &"cut_mask")


func _worst_tile_error(
	area: Rect2, cuts: Dictionary, mask: Vector2i, burn_mask: Vector2i
) -> Vector2:
	var worst_all: float = 0.0
	var worst_burn: float = 0.0
	var lines: PackedVector4Array = cuts["lines"]
	var axes: PackedVector4Array = cuts["axes"]
	var half_widths: PackedFloat32Array = cuts["widths"]
	var count: int = cuts["count"]
	var fraction: Vector2
	var point: Vector2
	var expected: Vector2
	var actual: Vector2
	var burn_only: Vector2

	for sample_index in 25:
		@warning_ignore("integer_division")
		fraction = Vector2(float(sample_index % 5) / 4.0, float(sample_index / 5) / 4.0)
		point = area.position + area.size * fraction
		expected = _cpu_cut_share(point, lines, axes, half_widths, count, FULL_MASK)
		actual = _cpu_cut_share(point, lines, axes, half_widths, count, mask)
		burn_only = _cpu_cut_share(point, lines, axes, half_widths, count, burn_mask)
		worst_all = maxf(worst_all, actual.distance_to(expected))
		worst_burn = maxf(worst_burn, absf(burn_only.y - expected.y))

	return Vector2(worst_all, worst_burn)


func _uniform_names(shader: Shader) -> Array[StringName]:
	var names: Array[StringName] = []

	for uniform: Dictionary in shader.get_shader_uniform_list():
		names.append(uniform["name"])

	return names


func _tile_with_flowers() -> MultiMeshInstance3D:
	var tile: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var flowers: MultiMeshInstance3D = MultiMeshInstance3D.new()

	flowers.name = WildsGrass.FLOWERS_NODE
	tile.add_child(flowers)

	return tile


func _flat_chunk(coords: Vector2i) -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(coords)
	var count: int = WildsChunk.SAMPLES_PER_SIDE * WildsChunk.SAMPLES_PER_SIDE

	for _index in count:
		chunk.heights.append(0.0)
		chunk.normals.append(Vector3.UP)
		chunk.colors.append(Color(WildsChunkBuilder.MEADOW_GRASS, 0.0))

	return chunk


## Espelho exato na CPU de cut_share_masked em art/shaders/grass_cuts.gdshaderinc.
func _cpu_cut_share(
	point: Vector2,
	lines: PackedVector4Array,
	axes: PackedVector4Array,
	half_widths: PackedFloat32Array,
	count: int,
	mask: Vector2i
) -> Vector2:
	var share: Vector2 = Vector2.ZERO
	var total: int = mini(count, WildsGrass.MAX_CUTS)
	var bit: int
	var start: Vector2
	var heading: Vector2
	var reach: float
	var offset: Vector2
	var along: float
	var across: float
	var past_ends: float
	var is_burn: float
	var wave: float
	var half_width: float
	var capsule: float
	var distance_out: float
	var beside: float
	var ends: float
	var inside: float

	for index in total:
		bit = (
			(mask.x & (1 << index))
			if index < WildsGrassCuts.MASK_HALF_BITS
			else (mask.y & (1 << (index - WildsGrassCuts.MASK_HALF_BITS)))
		)

		if bit == 0:
			continue

		start = Vector2(lines[index].x, lines[index].y)
		heading = Vector2(axes[index].x, axes[index].y)
		reach = axes[index].z
		offset = point - start
		along = offset.dot(heading)
		across = absf(offset.dot(Vector2(-heading.y, heading.x)))
		past_ends = maxf(-along, along - reach)
		is_burn = 1.0 if half_widths[index] <= 0.0 else 0.0
		wave = 0.2 * sin(along * 0.8 + float(index)) + 0.1 * sin(along * 2.1 + 1.7)
		half_width = absf(half_widths[index]) * (1.0 + wave * is_burn)
		capsule = Vector2(maxf(past_ends, 0.0), across).length()
		distance_out = lerpf(across, capsule, is_burn)
		beside = smoothstep(half_width - WildsGrassCuts.CUT_EDGE, half_width, distance_out)
		ends = lerpf(1.0 - smoothstep(0.0, WildsGrassCuts.CUT_EDGE, past_ends), 1.0, is_burn)
		inside = (1.0 - beside) * ends
		share = Vector2(maxf(share.x, inside * (1.0 - is_burn)), maxf(share.y, inside * is_burn))

	return share
