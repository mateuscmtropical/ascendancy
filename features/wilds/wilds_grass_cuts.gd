class_name WildsGrassCuts
extends RefCounted
## Contas das faixas cortadas e queimadas na grama (WildsGrass e WildsFarGrass): direção e
## comprimento pré-calculados para o shader, máscara de bits por ladrilho ou pedaço (para os 95%
## longe dos cortes pularem o laço inteiro na GPU) e fusão de queimados parados que crescem.

## Deve bater com CUT_EDGE em art/shaders/grass_cuts.gdshaderinc.
const CUT_EDGE: float = 0.35
## Pior amplitude da onda na beira do queimado: 1 + 0,2 + 0,1 (grass_cuts.gdshaderinc).
const BURN_WAVE_MAX: float = 1.3
## Comprimento máximo (m) de um queimado parado (FireballChargeBurn usa 0,02 m).
const POINT_BURN_MAX_LENGTH: float = 0.5
## Quantos bits cabem em cada metade do ivec2 enviado ao shader (16 + 16 = 32 = MAX_CUTS).
const MASK_HALF_BITS: int = 16
## Um trecho de lâmina continua um corte guardado quando começa a até isto (m) da ponta dele, com
## largura parecida (m) e no mesmo rumo (cosseno, ~0,8°). Números do Claude, dono não escolheu.
const JOIN_GAP: float = 0.5
const JOIN_WIDTH_GAP: float = 0.25
const JOIN_COSINE: float = 0.9999


## Eixo normalizado (x, y) e comprimento (z) de cada faixa, prontos para o shader sem sqrt/divisão.
static func axes_for(lines: PackedVector4Array, count: int) -> PackedVector4Array:
	var axes: PackedVector4Array = PackedVector4Array()
	var total: int = mini(count, lines.size())
	var cut: Vector4
	var segment: Vector2
	var reach: float
	var heading: Vector2

	axes.resize(lines.size())

	for index in total:
		cut = lines[index]
		segment = Vector2(cut.z - cut.x, cut.w - cut.y)
		reach = maxf(segment.length(), 0.001)
		heading = segment / reach
		axes[index] = Vector4(heading.x, heading.y, reach, 0.0)

	return axes


## Máscara de 32 bits em dois inteiros de 16 bits (evita sinal no bit 31) com os cortes que podem
## tocar area. Com is_burns_only, só entra queimado (half_width <= 0, o único usado em far_grass).
static func mask_for_area(
	area: Rect2,
	lines: PackedVector4Array,
	half_widths: PackedFloat32Array,
	count: int,
	is_burns_only: bool = false
) -> Vector2i:
	var low: int = 0
	var high: int = 0
	var total: int = mini(count, mini(lines.size(), half_widths.size()))
	var half_width: float

	for index in total:
		half_width = half_widths[index]

		if is_burns_only and half_width > 0.0:
			continue

		if not cut_reaches_area(area, lines[index], half_width):
			continue

		if index < MASK_HALF_BITS:
			low |= 1 << index
		else:
			high |= 1 << (index - MASK_HALF_BITS)

	return Vector2i(low, high)


## Máscara de cada ladrilho de tile_size metros que algum corte alcança (ladrilho que não aparece
## fica com zero): olha só os ladrilhos embaixo de cada corte, não todos contra todos os cortes.
## Com is_burns_only, só entra queimado (como em mask_for_area).
static func masks_by_tile(
	lines: PackedVector4Array,
	half_widths: PackedFloat32Array,
	count: int,
	tile_size: float,
	is_burns_only: bool = false
) -> Dictionary[Vector2i, Vector2i]:
	var masks: Dictionary[Vector2i, Vector2i] = {}
	var total: int = mini(count, mini(lines.size(), half_widths.size()))

	for index in total:
		if is_burns_only and half_widths[index] > 0.0:
			continue

		_mark_tiles_reached(masks, index, lines[index], half_widths[index], tile_size)

	return masks


## Põe cut_mask (de masks_by_tile ou mask_for_area) no ladrilho e nas flores dele.
static func show_tile_mask(tile: MultiMeshInstance3D, mask: Vector2i) -> void:
	var flowers: MultiMeshInstance3D = tile.get_node_or_null(NodePath(WildsGrass.FLOWERS_NODE))

	tile.set_instance_shader_parameter(&"cut_mask", mask)

	if flowers != null:
		flowers.set_instance_shader_parameter(&"cut_mask", mask)


## Retângulo fora do qual o corte não mexe em nada (cut_share zero).
static func cut_bounds(cut: Vector4, half_width: float) -> Rect2:
	var start: Vector2 = Vector2(cut.x, cut.y)
	var end: Vector2 = Vector2(cut.z, cut.w)

	return Rect2(start, Vector2.ZERO).expand(end).grow(_bounds_margin(half_width))


## Teste conservador (SAT nos eixos do retângulo e do segmento): nunca devolve falso se algum ponto
## dentro de area puder ter cut_share > 0 no shader.
static func cut_reaches_area(area: Rect2, cut: Vector4, half_width: float) -> bool:
	var start: Vector2 = Vector2(cut.x, cut.y)
	var end: Vector2 = Vector2(cut.z, cut.w)
	var is_burn: bool = half_width <= 0.0
	var width_radius: float = absf(half_width)
	var reach_width: float = width_radius * BURN_WAVE_MAX if is_burn else width_radius
	var end_margin: float = reach_width if is_burn else CUT_EDGE
	var side_margin: float = reach_width + CUT_EDGE
	var bounds: Rect2 = cut_bounds(cut, half_width)
	var line: Vector2
	var length: float
	var heading: Vector2
	var normal: Vector2
	var half_extents: Vector2
	var offset: Vector2
	var along: float
	var along_extent: float
	var across_extent: float

	if not bounds.intersects(area):
		return false

	line = end - start
	length = maxf(line.length(), 0.001)
	heading = line / length
	normal = Vector2(-heading.y, heading.x)
	half_extents = area.size * 0.5
	offset = area.get_center() - start
	across_extent = absf(normal.x) * half_extents.x + absf(normal.y) * half_extents.y

	if absf(offset.dot(normal)) > side_margin + across_extent:
		return false

	along = offset.dot(heading)
	along_extent = absf(heading.x) * half_extents.x + absf(heading.y) * half_extents.y

	return along + along_extent >= -end_margin and along - along_extent <= length + end_margin


## Devolve [nova_linha, nova_meia_largura] se o queimado funde no trecho anterior (parado que
## cresce ou rastro contínuo), ou vazio se precisa abrir faixa nova.
static func merged_burn(
	line: Vector4,
	old_half_width: float,
	start: Vector3,
	end: Vector3,
	half_width: float,
	merge_length: float
) -> Array:
	var flat_start: Vector2 = Vector2(start.x, start.z)
	var flat_end: Vector2 = Vector2(end.x, end.z)

	if is_covered_burn(line, old_half_width, flat_start, flat_end, half_width):
		return [Vector4(start.x, start.z, end.x, end.z), -half_width]

	if continues_burn(line, old_half_width, flat_start, flat_end, merge_length):
		return [Vector4(line.x, line.y, end.x, end.z), -maxf(-old_half_width, half_width)]

	return []


## Estica, em lines e half_widths, o corte que o trecho start-end continua em linha reta; false se
## não há nenhum. As lâminas de um risco chegam intercaladas, em trechos de 5,5 m: sem isto um
## zigue-zague passa de WildsGrass.MAX_CUTS e a relva do começo dele volta na hora.
static func extend_cut(
	lines: PackedVector4Array,
	half_widths: PackedFloat32Array,
	start: Vector3,
	end: Vector3,
	half_width: float
) -> bool:
	var flat_start: Vector2 = Vector2(start.x, start.z)
	var flat_end: Vector2 = Vector2(end.x, end.z)

	for index in range(lines.size() - 1, -1, -1):
		if continues_cut(lines[index], half_widths[index], flat_start, flat_end, half_width):
			lines[index] = Vector4(lines[index].x, lines[index].y, end.x, end.z)
			half_widths[index] = maxf(half_widths[index], half_width)

			return true

	return false


## Diz se o trecho de lâmina start-end segue reto o corte line (queimados não contam).
static func continues_cut(
	line: Vector4, old_half_width: float, start: Vector2, end: Vector2, half_width: float
) -> bool:
	var line_start: Vector2 = Vector2(line.x, line.y)
	var line_end: Vector2 = Vector2(line.z, line.w)
	var heading: Vector2 = line_start.direction_to(line_end)

	return (
		minf(old_half_width, half_width) > 0.0
		and absf(old_half_width - half_width) <= JOIN_WIDTH_GAP
		and line_end.distance_to(start) <= JOIN_GAP
		and heading.dot(start.direction_to(end)) >= JOIN_COSINE
		and heading.dot(line_start.direction_to(end)) >= JOIN_COSINE
	)


## Diz se o novo queimado continua o trecho anterior (rastro em voo até merge_length).
static func continues_burn(
	line: Vector4, old_half_width: float, start: Vector2, end: Vector2, merge_length: float
) -> bool:
	var line_start: Vector2 = Vector2(line.x, line.y)
	var line_end: Vector2 = Vector2(line.z, line.w)

	return (
		old_half_width < 0.0
		and line_end.distance_to(start) < 0.05
		and line_start.distance_to(end) <= merge_length
	)


## Um queimado parado que cresce (FireballChargeBurn) engloba o passo anterior mesmo com a bola na
## mão avançando alguns centímetros enquanto incha: evita gastar 8 faixas no mesmo lugar.
static func is_covered_burn(
	line: Vector4, old_half_width: float, start: Vector2, end: Vector2, half_width: float
) -> bool:
	var old_start: Vector2 = Vector2(line.x, line.y)
	var old_end: Vector2 = Vector2(line.z, line.w)
	var old_center: Vector2 = (old_start + old_end) * 0.5
	var new_center: Vector2 = (start + end) * 0.5

	return (
		old_half_width < 0.0
		and old_start.distance_to(old_end) <= POINT_BURN_MAX_LENGTH
		and start.distance_to(end) <= POINT_BURN_MAX_LENGTH
		and old_center.distance_to(new_center) + (-old_half_width) <= half_width + 0.05
	)


static func apply_to_material(
	material: ShaderMaterial,
	lines: PackedVector4Array,
	axes: PackedVector4Array,
	half_widths: PackedFloat32Array,
	count: int
) -> void:
	material.set_shader_parameter(&"cut_lines", lines)
	material.set_shader_parameter(&"cut_axes", axes)
	material.set_shader_parameter(&"cut_half_widths", half_widths)
	material.set_shader_parameter(&"cut_count", count)


## Folga do retângulo do corte: a beira em ondas do queimado ou a borda macia da lâmina.
static func _bounds_margin(half_width: float) -> float:
	var is_burn: bool = half_width <= 0.0
	var width_radius: float = absf(half_width)
	var reach_width: float = width_radius * BURN_WAVE_MAX if is_burn else width_radius
	var end_margin: float = reach_width if is_burn else CUT_EDGE

	return maxf(reach_width + CUT_EDGE, end_margin)


## Liga o bit do corte index nos ladrilhos que ele alcança, só dentro do retângulo dele.
static func _mark_tiles_reached(
	masks: Dictionary[Vector2i, Vector2i],
	index: int,
	cut: Vector4,
	half_width: float,
	tile_size: float
) -> void:
	var bounds: Rect2 = cut_bounds(cut, half_width)
	var first: Vector2i = Vector2i((bounds.position / tile_size).floor())
	var last: Vector2i = Vector2i((bounds.end / tile_size).floor())
	var span: Vector2i = last - first + Vector2i.ONE
	var bit: Vector2i = _bit_of(index)

	for tile_index in span.x * span.y:
		@warning_ignore("integer_division")
		var coords: Vector2i = first + Vector2i(tile_index % span.x, tile_index / span.x)
		var area: Rect2 = Rect2(Vector2(coords) * tile_size, Vector2.ONE * tile_size)
		var mask: Vector2i = masks.get(coords, Vector2i.ZERO)

		if cut_reaches_area(area, cut, half_width):
			masks[coords] = Vector2i(mask.x | bit.x, mask.y | bit.y)


## O bit do corte index na máscara de duas metades de 16 bits.
static func _bit_of(index: int) -> Vector2i:
	if index < MASK_HALF_BITS:
		return Vector2i(1 << index, 0)

	return Vector2i(0, 1 << (index - MASK_HALF_BITS))
