class_name WildsScarGround
extends BlastGround
## O chão de cratera do mundo gerado (WildsScar): o BlastGround mais o talho que o corte abre na
## encosta (CutTrench) e o estrago dos chões que ele junta (adopt_damage). Sara e volta com o resto
## (restore, cura do BlastGround). Antes de entrar na cena já pode ser cavado numa thread
## (foresee_blast), e a explosão só troca o chão liso pelo pronto (show_blast).

## Terra revolvida no fundo e nas paredes do talho (as paredes íngremes mostram a rocha no shader).
const TRENCH_BURN: float = BlastGround.SOIL_BURN
## O fundo do talho para isto acima da água (rio ou lago) que passa ali: a fita de água dos rios é
## mais larga que o espelho e corre debaixo da margem, e o talho que descia abaixo dela mostrava um
## pedaço de água de beiradas retas no fundo do buraco.
const WATER_CLEARANCE: float = 0.25

## O sulco tem pelo menos isto de amostras para cada lado.
const GROOVE_SAMPLES: float = 1.25

## Canto do quadrado no mundo (x, z), para as contas de antes de entrar na cena.
var world_corner: Vector2
## Nível da água no ponto do mundo (x, z -> y; WildsRivers.NO_WATER sem rio nem lago), que o
## talho não ultrapassa. Quem dá é o WildsScars (o terreno do mundo).
var water_level: Callable = _no_water

## O que foresee_blast lê da cena, copiado antes: o estrago dos chões que este vai juntar e o lugar
## de quem conjura.
var _copies: Array[Callable] = []
var _caster_spot: Vector3
## As alturas que os chãos substituídos davam a este quando ele foi aberto, e a colisão delas, já
## contadas numa thread (adopt_ahead): valem se, ao entrar na cena, o estrago ainda for esse.
var _ahead_heights: PackedFloat32Array
var _ahead_cells: PackedFloat32Array
## Algum trecho mudou o chão desde a última subida para a GPU e a colisão.
var _is_trench_dirty: bool = false
## O sulco da bola de fogo cavou desde a última subida (settle_groove).
var _is_groove_dirty: bool = false


## Abre o talho do trecho impact do corte whole: dentro da faixa da lâmina, o chão que sobe acima
## do fio e de onde o corte saiu desce até o fundo do talho (CutTrench). slice como em dig_crater.
func cut_trench(impact: Impact, whole: Impact, slice: Vector2i = WHOLE) -> void:
	var area: Rect2i = _slice_of(trench_area(impact), slice)
	var blade: TrenchBlade = TrenchBlade.new(impact, whole)
	var corner: Vector2 = Vector2(global_position.x, global_position.z) - Vector2.ONE * size / 2.0

	for offset in area.size.x * area.size.y:
		var sample: Vector2i = _sample_in_area(area, offset)
		var index: int = _sample_index(sample)
		var meters: Vector2 = Vector2(sample) / vertices_per_meter
		var base: float = global_position.y + relief.height_at(meters)
		var ground_height: float = base + _heights[index]
		var rough: float = CraterProfile.roughness(sample, vertices_per_meter)
		var dug: float = CutTrench.dug_by(blade, corner + meters, ground_height, rough)

		if dug >= ground_height:
			continue

		dug = maxf(dug, _water_floor(corner + meters))

		if dug >= ground_height:
			continue

		_heights[index] = dug - base
		_bounds.include(_heights[index])
		_burn_sample(index, TRENCH_BURN)
		_is_trench_dirty = true

	if not _is_trench_dirty or slice.x != slice.y - 1:
		return

	_is_trench_dirty = false
	_mark_mask_dirty()
	_record_damage(area)
	_bounds.upload(_height_texture, _height_image())
	_body.follow(_heights)


## As amostras que cut_trench varre para o trecho impact: as que ficam debaixo da pegada dele
## (CutTrench.footprint, com uma amostra de folga de cada lado). Fora da pegada a lâmina não passa
## por cima do chão nem o plano dela o atravessa, e o talho não muda nada; o quadrado em volta da
## diagonal da pegada, varrido antes, tinha de duas a cinco vezes mais amostras para o mesmo chão.
func trench_area(impact: Impact) -> Rect2i:
	var footprint: Rect2 = CutTrench.footprint(impact)
	var center: Vector2 = _sample_position(_level_point(footprint.get_center()))
	var around: Rect2i = _sample_area(center, footprint.size.length() / 2.0)
	var first: Vector2 = _sample_position(_level_point(footprint.position))
	var last: Vector2 = _sample_position(_level_point(footprint.end))
	var begin: Vector2i = Vector2i(first.min(last).floor()) - Vector2i.ONE
	var end: Vector2i = Vector2i(first.max(last).ceil()) + Vector2i.ONE

	return around.intersection(Rect2i(begin, end - begin + Vector2i.ONE))


## O sulco em U que a bola de fogo pesada deixa de from a to (pedido do dono): fundo
## -depth * (1 - (d / half_width)²)² no meio, zero na beira, queimado até o carvão. Só baixa o chão
## (trechos encavalados não cavam duas vezes). Não sobe para a GPU: settle_groove faz isso.
func dig_groove(
	from: Vector3, to: Vector3, half_width: float, depth: float, slice: Vector2i = WHOLE
) -> void:
	# No chão largo o sulco fino passava entre duas amostras sem cavar nada.
	half_width = maxf(half_width, GROOVE_SAMPLES / vertices_per_meter)

	var middle: Vector2 = _sample_position((from + to) * 0.5)
	var reach: float = from.distance_to(to) * 0.5 + half_width
	var area: Rect2i = _slice_of(_sample_area(middle, reach), slice)
	var corner: Vector2 = Vector2(global_position.x, global_position.z) - Vector2.ONE * size / 2.0
	var start: Vector2 = Vector2(from.x, from.z)
	var end: Vector2 = Vector2(to.x, to.z)

	for offset in area.size.x * area.size.y:
		var sample: Vector2i = _sample_in_area(area, offset)
		var index: int = _sample_index(sample)
		var point: Vector2 = corner + Vector2(sample) / vertices_per_meter
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(point, start, end)
		var share: float = point.distance_to(nearest) / half_width
		var dug: float = -depth * pow(1.0 - share * share, 2.0)

		if share >= 1.0 or dug >= _heights[index]:
			continue

		_heights[index] = dug
		_bounds.include(_heights[index])
		# Chamuscado só: carvão de uma vez deixava o fogo vivo do rastro sem o que queimar.
		_burn_sample(index, FireCells.FRESH_SCORCH)
		_is_groove_dirty = true

	if _is_groove_dirty:
		_record_damage(area)


## Sobe o sulco cavado para a GPU e a colisão (umas vezes por segundo, não a cada trecho).
func settle_groove() -> void:
	if not _is_groove_dirty:
		return

	_is_groove_dirty = false
	_mark_mask_dirty()
	_bounds.upload(_height_texture, _height_image())
	_body.follow(_heights)


## Até onde o talho desce em point (x, z do mundo): um tico acima da água que passa ali.
func _water_floor(point: Vector2) -> float:
	return water_level.call(point.x, point.y) + WATER_CLEARANCE


static func _no_water(_x: float, _z: float) -> float:
	return WildsRivers.NO_WATER


## Copia o estrago (cratera, queimado, brasa) de outro chão (cantos na mesma grade, de amostras
## iguais ou mais juntas) na parte que os dois cobrem.
func adopt_damage(other: BlastGround) -> void:
	_adopt([other])


## adopt_damage do chão de cada um de replaced, com a colisão acertada uma vez só.
func adopt_damage_of(replaced: Array[WildsScar]) -> void:
	_adopt(replaced.map(func(old: WildsScar) -> BlastGround: return old.ground))


## Antes de entrar na cena, na thread principal: copia as alturas dos chãos de replaced como estão
## agora e põe uma thread a contar a colisão deste com elas (uma conta por célula, que no quadro em
## que ele entra era um soluço). Devolve a tarefa (OwnThreads) ou -1: sem nada para juntar, ou com
## a thread prepared, a das contas deste chão, ainda no meio (aí a colisão é contada ao entrar).
func adopt_ahead(replaced: Array[WildsScar], prepared: int) -> int:
	if replaced.is_empty() or not OwnThreads.is_done(prepared):
		return -1

	return OwnThreads.start(_count_ahead.bind(replaced.map(_height_copy_of)))


## Guarda o que foresee_blast precisa da cena. Na thread principal, antes dela.
func copy_before_entering(replaced: Array[WildsScar]) -> void:
	for old in replaced:
		_copies.append(_damage_copy_of(old.ground))

	_caster_spot = keep_clear_of.global_position


## Cava e queima neste chão a explosão de draft, guarda nele o resultado e volta a ser liso. Roda
## numa thread, antes de entrar na cena.
func foresee_blast(draft: WildsScarDraft) -> void:
	var reach: float = maxf(draft.crater.x * RIM_REACH, draft.scorch_radius())
	var base_mask: PackedByteArray

	prepare()

	for copy in _copies:
		copy.call()

	_copies.clear()
	base_mask = _mask.duplicate()
	dig_crater(draft.center, draft.crater.x, draft.crater.y)
	scorch(draft.center, draft.scorch_radius(), 1.0)
	draft.heights = _heights
	draft.damage_span = _bounds.damage
	_bounds.damage = Vector2.ZERO
	draft.cells = BlastGroundBody.cells_over(relief, _heights, vertices_per_meter)
	draft.mask = _mask_image()
	draft.base_mask = base_mask
	draft.mask_area = _sample_area(_sample_position(draft.center), reach)
	_heights = PackedFloat32Array()
	_heights.resize(draft.heights.size())
	_mask.fill(0)
	_heal_state = HealState.CLEAN
	_is_mask_dirty = false


## O chão como draft o deixa, em números que uma thread pode ler (com o chão já na cena e a conta
## de draft acabada). As alturas vão copiadas: show_blast passa as de draft a valer para o chão, que
## depois cava nelas.
func foreseen(draft: WildsScarDraft) -> WildsForeseenGround:
	return WildsForeseenGround.new(
		draft.heights.duplicate(),
		draft.mask.get_data(),
		draft.mask_area,
		relief,
		Vector3(world_corner.x, global_position.y, world_corner.y),
		vertices_per_meter
	)


## O chão ainda está cavado como seen o previu?
func is_dug_as(seen: WildsForeseenGround) -> bool:
	return seen.is_dug_as(_heights)


## Troca o chão pelo que foresee_blast cavou. O fogo que andou desde então fica: nas fileiras em
## que ele não mexeu entra a máscara do rascunho inteira; nas que ele mexeu, o queimado é o maior
## dos dois (a explosão só o sobe) e a brasa é a de agora (a explosão não mexe nela).
func show_blast(draft: WildsScarDraft) -> void:
	_mask = _mask_with(draft)
	_heights = draft.heights
	_bounds.damage = draft.damage_span
	mask_version += 1
	_bounds.upload(_height_texture, _height_image())
	_body.settle(draft.cells)
	_mark_mask_dirty()
	_record_damage(draft.mask_area)


## A máscara de agora com a do rascunho no quadrado dele: fileira por fileira, o que está entre uma
## fileira e a seguinte fica como está.
func _mask_with(draft: WildsScarDraft) -> PackedByteArray:
	var area: Rect2i = draft.mask_area
	var stride: int = _samples_per_side * MASK_CHANNELS
	var drafted: PackedByteArray = draft.mask.get_data()
	var merged: PackedByteArray = _mask.slice(0, _byte_at(area.position))

	for row in range(area.position.y, area.end.y):
		var from: int = _byte_at(Vector2i(area.position.x, row))
		var to: int = _byte_at(Vector2i(area.end.x, row))
		var next: int = from + stride if row < area.end.y - 1 else _mask.size()

		merged.append_array(_row_with(draft.base_mask, drafted, from, to))
		merged.append_array(_mask.slice(to, next))

	return merged


## Os bytes de from a to da máscara de agora com os do rascunho (drafted). base é a máscara de
## quando o rascunho começou: igual a ela, o fogo não mexeu ali.
func _row_with(
	base: PackedByteArray, drafted: PackedByteArray, from: int, to: int
) -> PackedByteArray:
	var live: PackedByteArray = _mask.slice(from, to)
	var row: PackedByteArray = drafted.slice(from, to)

	if live == base.slice(from, to):
		return row

	for byte_index in range(BURN_CHANNEL, live.size(), MASK_CHANNELS):
		live[byte_index] = maxi(live[byte_index], row[byte_index])

	return live


func _byte_at(sample: Vector2i) -> int:
	return (sample.y * _samples_per_side + sample.x) * MASK_CHANNELS


func _damage_copy_of(other: BlastGround) -> Callable:
	var corner: Vector3 = other.to_global(Vector3(-other.size, 0.0, -other.size) / 2.0)

	return _lay_damage.bind(
		other._height_image(),
		other._mask_image(),
		corner,
		other.vertices_per_meter,
		other._bounds.damage
	)


func _adopt(grounds: Array) -> void:
	for other: BlastGround in grounds:
		_damage_copy_of(other).call()

	if grounds.is_empty():
		return

	_bounds.upload(_height_texture, _height_image())
	_body.settle(
		(
			_ahead_cells
			if _ahead_heights == _heights
			else BlastGroundBody.cells_over(relief, _heights, vertices_per_meter)
		)
	)


## O que _lay_heights precisa do chão do outro, copiado agora.
func _height_copy_of(old: WildsScar) -> Callable:
	var other: BlastGround = old.ground
	var corner: Vector3 = other.to_global(Vector3(-other.size, 0.0, -other.size) / 2.0)

	return _lay_heights.bind(other._height_image(), corner, other.vertices_per_meter)


## Roda numa thread, com o chão ainda liso e fora da cena.
func _count_ahead(copies: Array) -> void:
	var heights: Image = _height_image()

	for copy: Callable in copies:
		copy.call(heights)

	_ahead_heights = heights.get_data().to_float32_array()
	_ahead_cells = BlastGroundBody.cells_over(relief, _ahead_heights, vertices_per_meter)


## Põe em heights (a imagem das alturas deste chão) as de outro (imagem, canto no mundo e amostras
## por metro).
func _lay_heights(heights: Image, old_heights: Image, corner: Vector3, density: float) -> void:
	var thin: Image = _thinned(old_heights, roundi(density / vertices_per_meter))
	var offset: Vector2i = Vector2i(_sample_position(corner).round())

	heights.blit_rect(thin, Rect2i(Vector2i.ZERO, thin.get_size()), offset)


## Põe o estrago de outro chão (alturas, máscara, canto no mundo e amostras por metro) neste.
func _lay_damage(
	old_heights: Image, old_mask: Image, corner: Vector3, density: float, old_span: Vector2
) -> void:
	var offset: Vector2i = Vector2i(_sample_position(corner).round())
	var thin_mask: Image = _thinned(old_mask, roundi(density / vertices_per_meter))
	var source: Rect2i = Rect2i(Vector2i.ZERO, thin_mask.get_size())
	var everywhere: Rect2i = Rect2i(Vector2i.ZERO, Vector2i.ONE * _samples_per_side)
	var heights: Image = _height_image()
	var mask: Image = _mask_image()

	if everywhere.intersects(Rect2i(offset, source.size)):
		_bounds.include(old_span.x)
		_bounds.include(old_span.y)
	_lay_heights(heights, old_heights, corner, density)
	mask.blit_rect(thin_mask, source, offset)
	_heights = heights.get_data().to_float32_array()
	_mask = mask.get_data()
	mask_version += 1
	_mark_mask_dirty()
	_record_damage(Rect2i(offset, source.size).intersection(everywhere))


## A imagem com uma amostra a cada step (a da quina fica): o resize do motor lê o meio de cada
## bloco, então ela entra deslocada de meio bloco.
@warning_ignore("integer_division")
static func _thinned(image: Image, step: int) -> Image:
	var side: int = (image.get_width() - 1) / step + 1
	var blocks: Image

	if step == 1:
		return image

	blocks = Image.create(side * step, side * step, false, image.get_format())
	blocks.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ONE * (step / 2))
	blocks.resize(side, side, Image.INTERPOLATE_NEAREST)

	return blocks


func _sample_position(world_point: Vector3) -> Vector2:
	if is_inside_tree():
		return super(world_point)

	return (Vector2(world_point.x, world_point.z) - world_corner) * vertices_per_meter


func _clear_circle() -> Vector3:
	var center: Vector2

	if is_inside_tree():
		return super()

	center = _sample_position(_caster_spot)

	return Vector3(center.x, center.y, keep_clear_radius * vertices_per_meter)


## O ponto (x, z do mundo) na altura zero: só para achar a amostra dele, e vale antes de o chão
## entrar na cena (quem pede as faixas do talho ainda não o pôs lá).
static func _level_point(point: Vector2) -> Vector3:
	return Vector3(point.x, 0.0, point.y)


func _world_point(point: Vector2) -> Vector3:
	return Vector3(point.x, global_position.y, point.y)
