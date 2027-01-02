class_name FireCells
extends RefCounted
## O fogo de um FireGrid em números: o estado de cada célula, quem queima, quem acende e a máscara
## do chão pintada. Trabalha em cópias do chão (see) e não toca em nó nenhum: o passo inteiro
## (advance) corre numa thread, e o FireGrid depois mostra o que mudou.

enum CellState { FRESH, BURNING, BURNT }

const KINDLE_TRIES: int = 400
const FRESH_SCORCH: float = 0.3
## O que a célula deixa ao apagar: carvão, com folga para o ruído do shader roer a borda.
const CHARRED_BURN: float = 0.9
const DEAD_VIGOR: float = 0.15
## Na palha seca (o trigo maduro) o fogo não cansa: a célula pega com vigor cheio e passa logo à
## vizinha. Para a grama em volta passa fraco, e a passagem entre dois talhões quase sempre o
## segura. Números do Claude.
const TINDER: float = 0.5
const TINDER_SECONDS: float = 0.55
const TINDER_LEAVES: float = 0.2
## Raio da brasa e do queimado de quem pega, e do carvão de quem apaga, em células.
const KINDLE_REACH: float = 0.9
const CHARRED_REACH: float = 1.2
const NEIGHBOR_OFFSETS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
	Vector2i(1, 1),
	Vector2i(-1, 1),
	Vector2i(1, -1),
	Vector2i(-1, -1),
]
const MAX_LIGHT_ENERGY: float = 3.0
const LIGHT_ENERGY_PER_CELL: float = 0.35

var burn_seconds: float
var spread_seconds: float
var spread_fade: float
## Diz se o ponto do mundo tem o que queimar; chamada da thread.
var has_fuel_at: Callable
## Quanto do que está no ponto é palha seca (0 a 1); chamada da thread. Sem ela, tudo é grama.
var tinder_at: Callable
var random: RandomNumberGenerator = RandomNumberGenerator.new()

var columns: int
var states: PackedByteArray
var seconds_left: PackedFloat32Array
var burning: Dictionary[int, bool] = {}
## Frentes que ainda abrem: centro (x, y, em células), raio (z, em células) e a próxima célula na
## ordem do meio para fora (w).
var kindling: Array[Vector4] = []
## Células que outra grade deixou acesas e esta ainda vai acender: vigor e segundos que restavam.
var adopted: Dictionary[Vector2i, Vector2] = {}
## A lista da frente grande de agora, já pronta (null sem nenhuma).
var plan: FireFrontPlan

## A máscara do chão com o que o fogo pintou desde see.
var mask: PackedByteArray
## O que mudou desde forget_changes: centro e índice de quem pegou, índice de quem apagou, e o meio
## do fogo (x, y, z) com a força da luz dele (w; 0 se a luz fica como está).
var lit_centers: PackedVector3Array = PackedVector3Array()
var lit_cells: PackedInt32Array = PackedInt32Array()
var burnt_out: PackedInt32Array = PackedInt32Array()
var light: Vector4 = Vector4.ZERO

var _cell_size: float
var _samples_per_meter: float
var _samples_per_side: int
var _half: float
var _vigor: PackedFloat32Array
var _is_tinder: PackedByteArray
## Centro de cada célula que já pegou fogo: milhares queimam ao mesmo tempo, a conta é uma vez só.
var _centers: PackedVector3Array
var _heights: PackedFloat32Array
var _relief: GroundRelief
var _to_world: Transform3D
## Folga do queimado em volta de quem conjura: centro e raio, em amostras (raio 0 sem ninguém).
var _clear: Vector3
## Quem o fogo não chega perto: x e z do mundo e a distância (0 sem ninguém).
var _protected: Vector3
var _brushes: Dictionary[Vector2, MaskBrush] = {}
var _seconds_since_tick: float = 0.0
## As células acesas no começo do tique de agora, quantas já queimaram e a soma dos centros delas.
var _tick_cells: Array[int] = []
var _tick_done: int = 0
var _tick_center: Vector3 = Vector3.ZERO


func _init(side: float, cell_size: float, samples_per_meter: float) -> void:
	columns = ceili(side / cell_size)
	_cell_size = cell_size
	_samples_per_meter = samples_per_meter
	_samples_per_side = roundi(side * samples_per_meter) + 1
	_half = side / 2.0
	states.resize(columns * columns)
	seconds_left.resize(columns * columns)
	_vigor.resize(columns * columns)
	_is_tinder.resize(columns * columns)
	_centers.resize(columns * columns)


## O chão de agora, em cópias só deste fogo. Na thread principal, antes de cada passo.
func see(
	heights: PackedFloat32Array,
	live_mask: PackedByteArray,
	relief: GroundRelief,
	to_world: Transform3D,
	clear: Vector3
) -> void:
	_heights = heights
	mask = live_mask
	_relief = relief
	_to_world = to_world
	_clear = clear


func keep_away_from(spot: Vector3, radius: float) -> void:
	_protected = Vector3(spot.x, spot.z, radius)


## Passa seconds de fogo: queima, espalha e apaga em passos de FireGrid.TICK_SECONDS.
func advance(seconds: float) -> void:
	_seconds_since_tick += seconds

	if is_kindling():
		kindle(seconds)

	# Um passo grande (teste, fogo adotado) também termina de acender: um lote por tique.
	while _seconds_since_tick >= FireGrid.TICK_SECONDS:
		_seconds_since_tick -= FireGrid.TICK_SECONDS

		if is_kindling():
			kindle()

		_burn_until(1.0)

	_burn_until(_seconds_since_tick / FireGrid.TICK_SECONDS)


## Acende das frentes até a parte de KINDLE_PER_STEP que cabe a seconds pegar (ou a de KINDLE_TRIES
## tentativas: as que não têm o que queimar só passam).
func kindle(seconds: float = FrameJobs.REFERENCE_SECONDS) -> void:
	var most_lit: int = FrameJobs.share_of(FireGrid.KINDLE_PER_STEP, seconds)
	var most_tries: int = FrameJobs.share_of(KINDLE_TRIES, seconds)
	var lit: int = 0
	var tries: int = 0

	while is_kindling() and lit < most_lit and tries < most_tries:
		tries += _skip_refused(most_tries - tries - 1) + 1
		lit += 1 if _kindle_next() else 0


func is_kindling() -> bool:
	return not kindling.is_empty() or not adopted.is_empty()


## Células acesas, mais uma por frente que ainda abre e por célula herdada que ainda vai acender.
func count() -> int:
	return burning.size() + kindling.size() + adopted.size()


## A célula herdada de outro fogo (index lá) que cai em cell aqui.
func adopt(cell: Vector2i, other: FireCells, index: int) -> void:
	adopted[cell] = Vector2(other._vigor[index], other.seconds_left[index])


func center_of(index: int) -> Vector3:
	return _centers[index]


func is_burning_at(cell: Vector2i) -> bool:
	return _has_cell(cell) and states[_cell_index(cell)] == CellState.BURNING


func forget_changes() -> void:
	lit_centers = PackedVector3Array()
	lit_cells = PackedInt32Array()
	burnt_out = PackedInt32Array()
	light = Vector4.ZERO


## Apaga o fogo inteiro e limpa o histórico das células queimadas.
func clear() -> void:
	burning.clear()
	kindling.clear()
	adopted.clear()
	states.fill(CellState.FRESH)
	seconds_left.fill(0.0)
	_vigor.fill(0.0)
	_seconds_since_tick = 0.0
	plan = null
	_begin_tick([])
	forget_changes()


## Grama recuperada volta a poder pegar fogo numa próxima explosão.
func forget_burnt() -> void:
	var cell_index: int = states.find(CellState.BURNT)

	while cell_index != -1:
		states[cell_index] = CellState.FRESH
		cell_index = states.find(CellState.BURNT, cell_index)


## Queima as células do tique até a fração share delas; inteiro (1), acerta a luz e fecha o tique.
func _burn_until(share: float) -> void:
	var due: int

	if _tick_cells.is_empty():
		_begin_tick(burning.keys())

	due = ceili(_tick_cells.size() * share)

	for position in range(_tick_done, due):
		_tick_center += _burn_cell(_tick_cells[position])

	_tick_done = maxi(_tick_done, due)

	if share >= 1.0:
		_end_tick()


func _begin_tick(cells: Array) -> void:
	_tick_cells.assign(cells)
	_tick_done = 0
	_tick_center = Vector3.ZERO


func _end_tick() -> void:
	var middle: Vector3 = _tick_center / maxi(_tick_cells.size(), 1)
	var energy: float = minf(burning.size() * LIGHT_ENERGY_PER_CELL, MAX_LIGHT_ENERGY)

	_begin_tick([])

	if not burning.is_empty():
		light = Vector4(middle.x, middle.y, middle.z, energy * random.randf_range(0.8, 1.0))


## Um passo de uma célula acesa; devolve o centro dela (para a luz ficar no meio do fogo).
func _burn_cell(cell_index: int) -> Vector3:
	var is_tinder: bool = _is_tinder[cell_index] == 1
	var pace: float = minf(TINDER_SECONDS, spread_seconds) if is_tinder else spread_seconds
	var spread_chance: float = FireGrid.TICK_SECONDS / pace * _vigor[cell_index]
	# Sorteia na mesma ordem mesmo quando o fogo não se espalha.
	var direction: int = random.randi() % NEIGHBOR_OFFSETS.size()

	seconds_left[cell_index] -= FireGrid.TICK_SECONDS

	if random.randf() < spread_chance:
		var neighbor: Vector2i = _cell_from_index(cell_index) + NEIGHBOR_OFFSETS[direction]
		var passed: float = TINDER_LEAVES if is_tinder else _vigor[cell_index] * spread_fade
		light_cell(neighbor, passed)

	if seconds_left[cell_index] <= 0.0:
		_burn_out(cell_index)

	return _centers[cell_index]


func _kindle_next() -> bool:
	return _kindle_adopted() if kindling.is_empty() else _kindle_front()


## Acende a próxima célula herdada; devolve se pegou.
func _kindle_adopted() -> bool:
	# Uma transferência pode carregar milhares de células. A iteração do
	# dicionário tem a mesma ordem de inserção de keys(), sem copiar o resto.
	var cell: Vector2i
	for first: Vector2i in adopted:
		cell = first
		break
	var left: Vector2 = adopted[cell]
	var is_lit: bool

	adopted.erase(cell)
	is_lit = light_cell(cell, left.x)

	if is_lit:
		seconds_left[_cell_index(cell)] = left.y

	return is_lit


## Passa por até most posições da primeira frente que a lista dá como recusadas (fora da grade ou
## do raio, chão sem grama); devolve quantas. Cada uma conta como tentativa, como se fosse feita.
func _skip_refused(most: int) -> int:
	var front: Vector4
	var skipped: int

	if plan == null or kindling.is_empty() or not plan.holds_for(kindling[0]):
		return 0

	front = kindling[0]
	skipped = plan.refused_from(int(front.w), most)
	front.w += skipped
	kindling[0] = front

	return skipped


## Tenta a próxima célula da primeira frente, na ordem de FireFrontPlan (w conta as posições);
## devolve se pegou.
func _kindle_front() -> bool:
	var front: Vector4 = kindling[0]
	var order: int = int(front.w)
	var center: Vector2 = Vector2(front.x, front.y)
	var cell: Vector2i = FireFrontPlan.cell_at(center, order)

	front.w += 1.0
	kindling[0] = front

	if FireFrontPlan.ring_of(order) > ceili(front.z) + 1:
		kindling.pop_front()

		return false

	if (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(center) > front.z:
		return false

	return light_cell(cell, 1.0)


## Acende a célula; devolve se pegou. Quase toda tentativa é recusada (no estouro cheio, as milhares
## de células do meio já queimado), e recusar só olha o chão de cima: a altura fica para a que pega.
func light_cell(cell: Vector2i, vigor: float) -> bool:
	var cell_index: int = _cell_index(cell)
	var flat: Vector2
	var sample: Vector2
	var center: Vector3

	if not _has_cell(cell) or states[cell_index] != CellState.FRESH or vigor < DEAD_VIGOR:
		return false

	flat = (Vector2(cell) + Vector2(0.5, 0.5)) * _cell_size
	sample = flat * _samples_per_meter

	if _burn_at(sample) > FireGrid.FUEL_BURN_LIMIT:
		return false

	center = _to_world * Vector3(flat.x - _half, 0.0, flat.y - _half)

	if _is_near_protected(center) or (has_fuel_at.is_valid() and not has_fuel_at.call(center)):
		return false

	center.y = _to_world.origin.y + _height_at(sample)
	states[cell_index] = CellState.BURNING
	seconds_left[cell_index] = burn_seconds * random.randf_range(0.7, 1.3)
	_is_tinder[cell_index] = int(tinder_at.is_valid() and tinder_at.call(center) > TINDER)
	_vigor[cell_index] = 1.0 if _is_tinder[cell_index] == 1 else vigor
	_centers[cell_index] = center
	burning[cell_index] = true
	lit_centers.append(center)
	lit_cells.append(cell_index)
	_kindle_ground(sample)

	return true


func _burn_out(cell_index: int) -> void:
	var middle: Vector2 = Vector2(_cell_from_index(cell_index)) + Vector2(0.5, 0.5)
	var sample: Vector2 = middle * _cell_size * _samples_per_meter

	states[cell_index] = CellState.BURNT
	burning.erase(cell_index)
	burnt_out.append(cell_index)
	_paint(sample, CHARRED_REACH, BlastGround.BURN_CHANNEL, CHARRED_BURN)
	_paint(sample, KINDLE_REACH, BlastGround.HEAT_CHANNEL, -1.0)


## O chão de quem pega: chamuscado e em brasa, numa pincelada só quando ela cabe inteira.
func _kindle_ground(sample: Vector2) -> void:
	var reach: float = KINDLE_REACH * _cell_size * _samples_per_meter
	var middle: int = MaskBrush.byte_of(sample, _samples_per_side, BlastGround.BURN_CHANNEL)

	if not MaskBrush.fits(sample, reach, _samples_per_side, _clear):
		_paint(sample, KINDLE_REACH, BlastGround.BURN_CHANNEL, FRESH_SCORCH)
		_paint(sample, KINDLE_REACH, BlastGround.HEAT_CHANNEL, 1.0)

		return

	_brush_of(reach, FRESH_SCORCH).stamp_with_heat(mask, middle, _brush_of(reach, 1.0))


## Uma pincelada de cells células de raio: o queimado só sobe e respeita quem conjura, a brasa soma.
func _paint(sample: Vector2, cells: float, channel: int, amount: float) -> void:
	var reach: float = cells * _cell_size * _samples_per_meter
	var is_burn: bool = channel == BlastGround.BURN_CHANNEL
	var clear: Vector3 = _clear if is_burn else Vector3.ZERO
	var middle: int = MaskBrush.byte_of(sample, _samples_per_side, channel)
	var area: Rect2i

	if MaskBrush.fits(sample, reach, _samples_per_side, clear):
		_brush_of(reach, amount).stamp(mask, middle, not is_burn)

		return

	area = MaskBrush.area_of(sample, reach, _samples_per_side)
	MaskBrush.paint_loose(mask, _samples_per_side, area, sample, reach, channel, amount, clear)


func _brush_of(reach: float, amount: float) -> MaskBrush:
	var row_bytes: int = _samples_per_side * BlastGround.MASK_CHANNELS

	return MaskBrush.cached(_brushes, reach, amount, row_bytes)


func _burn_at(sample: Vector2) -> float:
	var nearest: Vector2i = Vector2i(sample.round())

	if not Rect2i(0, 0, _samples_per_side, _samples_per_side).has_point(nearest):
		return 0.0

	return mask[MaskBrush.byte_of(sample, _samples_per_side, BlastGround.BURN_CHANNEL)] / 255.0


func _height_at(sample: Vector2) -> float:
	return GroundRelief.height_over(_relief, _heights, sample, _samples_per_meter)


func _is_near_protected(center: Vector3) -> bool:
	var spot: Vector2 = Vector2(_protected.x, _protected.y)

	return Vector2(center.x, center.z).distance_to(spot) < _protected.z


func _has_cell(cell: Vector2i) -> bool:
	return Rect2i(0, 0, columns, columns).has_point(cell)


func _cell_index(cell: Vector2i) -> int:
	return cell.y * columns + cell.x


@warning_ignore("integer_division")
func _cell_from_index(cell_index: int) -> Vector2i:
	return Vector2i(cell_index % columns, cell_index / columns)
