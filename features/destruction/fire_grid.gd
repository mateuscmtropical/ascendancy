class_name FireGrid
extends Node
## Fogo que anda pela grama de um BlastGround, numa grade de células: cada célula acesa queima por
## alguns segundos, tenta acender as vizinhas (com sorte e cada geração mais fraca, então o fogo
## morre sozinho) e deixa carvão na máscara do chão. Terra exposta e carvão não pegam fogo.
## Visual: brasa na máscara do chão em toda célula acesa e um número fixo de emissores de chama e
## fumaça; faltou emissor, a célula nova toma o da mais antiga (a frente do fogo fica com as
## chamas). advance() move o fogo; o _process só o chama, então teste pode passar o tempo na mão.
## As células de um tique queimam divididas pelos quadros dele: fogo grande não dá soluço.

signal fire_died
## Uma célula pegou fogo (centro dela no chão).
signal cell_ignited(world_point: Vector3)

enum CellState { FRESH, BURNING, BURNT }

## Quantas células uma área grande acende (ignite) e tenta por quadro de 60 por segundo
## (FrameJobs.share_of): a frente corre igual com qualquer fps.
const KINDLE_PER_STEP: int = 24
const KINDLE_TRIES: int = 400
const TICK_SECONDS: float = 0.2
## Acima disto o chão já não é grama: não tem o que queimar.
const FUEL_BURN_LIMIT: float = 0.4
const FRESH_SCORCH: float = 0.3
## O que a célula deixa ao apagar: carvão, com folga para o ruído do shader roer a borda.
const CHARRED_BURN: float = 0.9
const DEAD_VIGOR: float = 0.15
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
const LIGHT_COLOR: Color = Color(1.0, 0.48, 0.14)
const LIGHT_HEIGHT: float = 1.5
const LIGHT_RANGE_PER_CELL: float = 12.0
const LIGHT_ENERGY_PER_CELL: float = 0.35
const MAX_LIGHT_ENERGY: float = 3.0

@export var ground: BlastGround
@export var cell_size: float = 1.0
## Quanto uma célula queima, em média.
@export var burn_seconds: float = 6.0
## Tempo médio para uma célula acesa de vigor cheio acender uma vizinha.
@export var spread_seconds: float = 1.5
## Vigor que passa para a célula acesa por contágio; abaixo de 1 o fogo morre sozinho.
@export var spread_fade: float = 0.8
## 0 sorteia; outro valor repete o mesmo fogo (teste e rede).
@export var random_seed: int = 0

## Quem o fogo não chega perto (a conjuradora) e a folga em volta dela, em metros.
var keep_clear_of: Node3D
var keep_clear_radius: float = 0.0
## Diz se o ponto do mundo tem o que queimar (o mundo gerado tira água e areia de margem); sem
## ela, todo chão que ainda é grama queima.
var has_fuel_at: Callable

var _columns: int
var _states: PackedByteArray
var _seconds_left: PackedFloat32Array
var _vigor: PackedFloat32Array
## Centro de cada célula que já pegou fogo: milhares queimam ao mesmo tempo, a conta é uma vez só.
var _centers: PackedVector3Array
var _burning: Dictionary[int, bool] = {}
## Fogos que ignite ainda está abrindo: centro (x, y, em células), raio (z, em células) e a
## próxima célula na ordem do meio para fora (w).
var _kindling: Array[Vector4] = []
## Células que outra grade deixou acesas (adopt_fire) e esta ainda vai acender: vigor e segundos
## que restavam em cada uma.
var _adopted: Dictionary[Vector2i, Vector2] = {}
## A lista da frente grande de agora (null sem nenhuma).
var _plan: FireFrontPlan
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _seconds_since_tick: float = 0.0
## As células acesas no começo do tique de agora, quantas já queimaram e a soma dos centros delas.
var _tick_cells: Array[int] = []
var _tick_done: int = 0
var _tick_center: Vector3 = Vector3.ZERO
var _light: OmniLight3D
var _emitters: FireEmitters


func _ready() -> void:
	add_to_group(Destruction.RESTORABLE_GROUP)
	_columns = ceili(ground.size / cell_size)
	_states.resize(_columns * _columns)
	_seconds_left.resize(_columns * _columns)
	_vigor.resize(_columns * _columns)
	_centers.resize(_columns * _columns)
	_random.seed = random_seed

	if random_seed == 0:
		_random.randomize()

	ground.healed.connect(_reset_burnt_cells)
	ground.healed.connect(_drop_plan)
	_emitters = FireEmitters.new(cell_size)
	add_child(_emitters)
	_emitters.prewarm(ground.global_position)
	_add_light()
	set_process(false)


func _exit_tree() -> void:
	_drop_plan()


func _process(delta: float) -> void:
	advance(delta)


## Acende a grama a até radius do ponto (terra e carvão ficam de fora), do meio para fora:
## KINDLE_PER_STEP células agora e outro tanto a cada quadro, para área grande não engasgar.
func ignite(world_center: Vector3, radius: float) -> void:
	var center: Vector2 = _cell_position(world_center)

	_kindling.append(Vector4(center.x, center.y, radius / cell_size, 0.0))
	_drop_plan()
	_plan = FireFrontPlan.listed(
		Vector3(center.x, center.y, radius / cell_size), _columns, ground, cell_size
	)
	_kindle()


## Passa seconds de fogo: queima, espalha e apaga em passos de TICK_SECONDS.
func advance(seconds: float) -> void:
	_seconds_since_tick += seconds

	if _is_kindling():
		_kindle(seconds)

	# Um passo grande (teste, fogo adotado) também termina de acender: um lote por tique.
	while _seconds_since_tick >= TICK_SECONDS:
		_seconds_since_tick -= TICK_SECONDS

		if _is_kindling():
			_kindle()

		_burn_until(1.0)

	_burn_until(_seconds_since_tick / TICK_SECONDS)


## Continua aqui o fogo de outra grade (o chão dela foi trocado por este, maior): cada célula acesa
## lá acende a deste mesmo lugar com o vigor e o tempo que tinha, aos poucos como em ignite. A outra
## fica apagada.
func adopt_fire(other: FireGrid) -> void:
	for cell_index in other._burning:
		var center: Vector3 = other._cell_center(other._cell_from_index(cell_index))
		var cell: Vector2i = Vector2i(_cell_position(center).floor())

		_adopted[cell] = Vector2(other._vigor[cell_index], other._seconds_left[cell_index])

	other.restore()
	_kindle()


## Vem aí um fogo grande (o de uma explosão): os emissores ficam prontos antes dele.
func expect_fire() -> void:
	_emitters.fill_ahead()


## Células acesas, mais um por fogo que ignite ainda está abrindo.
func burning_cell_count() -> int:
	return _burning.size() + _kindling.size() + _adopted.size()


func is_burning_at(world_point: Vector3) -> bool:
	var cell: Vector2i = Vector2i(_cell_position(world_point).floor())

	return _has_cell(cell) and _states[_cell_index(cell)] == CellState.BURNING


## Apaga o fogo inteiro na hora e limpa o histórico das células queimadas.
func restore() -> void:
	var was_burning: bool = burning_cell_count() > 0

	_emitters.release_all()
	_drop_plan()
	_burning.clear()
	_kindling.clear()
	_adopted.clear()
	_states.fill(CellState.FRESH)
	_seconds_left.fill(0.0)
	_vigor.fill(0.0)
	_seconds_since_tick = 0.0
	_begin_tick([])
	_light.visible = false
	set_process(false)

	if was_burning:
		fire_died.emit()


## Queima as células do tique até a fração share delas; inteiro (1), acerta a luz e fecha o tique.
func _burn_until(share: float) -> void:
	var due: int

	if _tick_cells.is_empty():
		_begin_tick(_burning.keys())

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
	var centroid: Vector3 = _tick_center / maxi(_tick_cells.size(), 1)

	_begin_tick([])

	if _burning.is_empty():
		_die_out_if_done()

		return

	_light.visible = true
	_light.light_energy = (
		minf(_burning.size() * LIGHT_ENERGY_PER_CELL, MAX_LIGHT_ENERGY)
		* _random.randf_range(0.8, 1.0)
	)
	_light.global_position = centroid + Vector3.UP * LIGHT_HEIGHT


## Um passo de uma célula acesa; devolve o centro dela (para a luz ficar no meio do fogo).
func _burn_cell(cell_index: int) -> Vector3:
	var cell: Vector2i = _cell_from_index(cell_index)
	var spread_chance: float = TICK_SECONDS / spread_seconds * _vigor[cell_index]
	var neighbor: Vector2i = cell + NEIGHBOR_OFFSETS[_random.randi() % NEIGHBOR_OFFSETS.size()]

	_seconds_left[cell_index] -= TICK_SECONDS

	if _random.randf() < spread_chance:
		_light_cell(neighbor, _vigor[cell_index] * spread_fade)

	if _seconds_left[cell_index] <= 0.0:
		_burn_out(cell_index)

	return _centers[cell_index]


## Acende das frentes até a parte de KINDLE_PER_STEP que cabe a seconds pegar (ou a de KINDLE_TRIES
## tentativas: as que não têm o que queimar só passam).
func _kindle(seconds: float = FrameJobs.REFERENCE_SECONDS) -> void:
	var most_lit: int = FrameJobs.share_of(KINDLE_PER_STEP, seconds)
	var most_tries: int = FrameJobs.share_of(KINDLE_TRIES, seconds)
	var lit: int = 0
	var tries: int = 0

	while _is_kindling() and lit < most_lit and tries < most_tries:
		tries += _skip_refused(most_tries - tries - 1) + 1
		lit += 1 if _kindle_next() else 0

	if _is_kindling():
		set_process(true)


func _is_kindling() -> bool:
	return not _kindling.is_empty() or not _adopted.is_empty()


## Sem célula acesa nem fogo abrindo: apaga a luz, para e avisa.
func _die_out_if_done() -> void:
	if not _burning.is_empty() or _is_kindling():
		return

	_light.visible = false
	set_process(false)
	fire_died.emit()


func _kindle_next() -> bool:
	return _kindle_adopted() if _kindling.is_empty() else _kindle_front()


## Acende a próxima célula herdada; devolve se pegou.
func _kindle_adopted() -> bool:
	var cell: Vector2i = _adopted.keys()[0]
	var left: Vector2 = _adopted[cell]
	var is_lit: bool

	_adopted.erase(cell)
	is_lit = _light_cell(cell, left.x)

	if is_lit:
		_seconds_left[_cell_index(cell)] = left.y

	_die_out_if_done()

	return is_lit


## Larga a lista da frente, depois da thread dela.
func _drop_plan() -> void:
	if _plan != null:
		_plan.finish()

	_plan = null


## Passa por até most posições da primeira frente que a lista dá como recusadas (fora da grade ou
## do raio, chão sem grama); devolve quantas. Cada uma conta como tentativa, como se fosse feita.
func _skip_refused(most: int) -> int:
	var front: Vector4
	var skipped: int

	if _plan == null or _kindling.is_empty() or not _plan.holds_for(_kindling[0], ground):
		return 0

	front = _kindling[0]
	skipped = _plan.refused_from(int(front.w), most)
	front.w += skipped
	_kindling[0] = front

	return skipped


## Tenta a próxima célula da primeira frente, na ordem de FireFrontPlan (w conta as posições);
## devolve se pegou.
func _kindle_front() -> bool:
	var front: Vector4 = _kindling[0]
	var order: int = int(front.w)
	var center: Vector2 = Vector2(front.x, front.y)
	var cell: Vector2i = FireFrontPlan.cell_at(center, order)

	front.w += 1.0
	_kindling[0] = front

	if FireFrontPlan.ring_of(order) > ceili(front.z) + 1:
		_kindling.pop_front()
		_die_out_if_done()

		return false

	if (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(center) > front.z:
		return false

	return _light_cell(cell, 1.0)


## Acende a célula; devolve se pegou. Quase toda tentativa é recusada (no estouro cheio, as milhares
## de células do meio já queimado), e recusar só olha o chão de cima: a altura fica para a que pega.
func _light_cell(cell: Vector2i, vigor: float) -> bool:
	var cell_index: int = _cell_index(cell)
	var center: Vector3

	if not _has_cell(cell) or _states[cell_index] != CellState.FRESH or vigor < DEAD_VIGOR:
		return false

	center = _cell_spot(cell)

	if ground.burn_at(center) > FUEL_BURN_LIMIT or _is_near_protected(center):
		return false

	if has_fuel_at.is_valid() and not has_fuel_at.call(center):
		return false

	center.y = ground.height_at(center)
	_states[cell_index] = CellState.BURNING
	_seconds_left[cell_index] = burn_seconds * _random.randf_range(0.7, 1.3)
	_vigor[cell_index] = vigor
	_centers[cell_index] = center
	_burning[cell_index] = true
	ground.kindle(center, cell_size * 0.9, FRESH_SCORCH, 1.0)
	_emitters.serve(cell_index, center)
	set_process(true)
	cell_ignited.emit(center)

	return true


func _is_near_protected(world_point: Vector3) -> bool:
	var offset: Vector3

	if not is_instance_valid(keep_clear_of):
		return false

	offset = world_point - keep_clear_of.global_position

	return Vector2(offset.x, offset.z).length() < keep_clear_radius


func _burn_out(cell_index: int) -> void:
	var center: Vector3 = _centers[cell_index]

	_states[cell_index] = CellState.BURNT
	_burning.erase(cell_index)
	ground.scorch(center, cell_size * 1.2, CHARRED_BURN)
	ground.heat(center, cell_size * 0.9, -1.0)
	_emitters.release(cell_index)


func _add_light() -> void:
	_light = OmniLight3D.new()
	_light.light_color = LIGHT_COLOR
	_light.omni_range = LIGHT_RANGE_PER_CELL * cell_size
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)


## Posição do ponto do mundo na grade (fração de célula, pode cair fora).
func _cell_position(world_point: Vector3) -> Vector2:
	var local: Vector3 = ground.to_local(world_point)

	return (Vector2(local.x, local.z) + Vector2(ground.size, ground.size) / 2.0) / cell_size


## Centro da célula no mundo, na altura do chão.
func _cell_center(cell: Vector2i) -> Vector3:
	var center: Vector3 = _cell_spot(cell)

	center.y = ground.height_at(center)

	return center


## O mesmo ponto visto de cima, sem a conta da altura (y é o do nó do chão).
func _cell_spot(cell: Vector2i) -> Vector3:
	var flat: Vector2 = (
		(Vector2(cell) + Vector2(0.5, 0.5)) * cell_size - Vector2(ground.size, ground.size) / 2.0
	)

	return ground.to_global(Vector3(flat.x, 0.0, flat.y))


func _has_cell(cell: Vector2i) -> bool:
	return Rect2i(0, 0, _columns, _columns).has_point(cell)


func _cell_index(cell: Vector2i) -> int:
	return cell.y * _columns + cell.x


@warning_ignore("integer_division")
func _cell_from_index(cell_index: int) -> Vector2i:
	return Vector2i(cell_index % _columns, cell_index / _columns)


@warning_ignore("integer_division")
func _cell_in_area(area: Rect2i, offset: int) -> Vector2i:
	return area.position + Vector2i(offset % area.size.x, offset / area.size.x)


## Grama recuperada volta a poder pegar fogo numa próxima explosão.
func _reset_burnt_cells() -> void:
	for cell_index in _states.size():
		if _states[cell_index] == CellState.BURNT:
			_states[cell_index] = CellState.FRESH
