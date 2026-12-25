class_name FireGrid
extends Node
## Fogo que anda pela grama de um BlastGround, numa grade de células: cada célula acesa queima por
## alguns segundos, tenta acender as vizinhas (com sorte e cada geração mais fraca, então o fogo
## morre sozinho) e deixa carvão na máscara do chão. Terra exposta e carvão não pegam fogo.
## Visual: brasa na máscara do chão em toda célula acesa e um número fixo de emissores de chama e
## fumaça; faltou emissor, a célula nova toma o da mais antiga (a frente do fogo fica com as
## chamas). As contas são do FireCells e correm numa thread só delas: cada quadro mostra o passo que
## acabou e pede o seguinte, sem esperar. advance() faz um passo na hora (teste, medida).
## As células de um tique queimam divididas pelos quadros dele: fogo grande não dá soluço.

signal fire_died
## Células que pegaram fogo neste passo (centro de cada uma no chão).
signal cells_ignited(world_points: PackedVector3Array)

## Quantas células uma área grande acende (ignite) por quadro de 60 por segundo
## (FrameJobs.share_of): a frente corre igual com qualquer fps.
const KINDLE_PER_STEP: int = 24
const TICK_SECONDS: float = 0.2
## Acima disto o chão já não é grama: não tem o que queimar.
const FUEL_BURN_LIMIT: float = 0.4
const LIGHT_COLOR: Color = Color(1.0, 0.48, 0.14)
const LIGHT_HEIGHT: float = 1.5
const LIGHT_RANGE_PER_CELL: float = 12.0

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
## ela, todo chão que ainda é grama queima. É chamada da thread do fogo: não pode tocar em nó.
var has_fuel_at: Callable
## Quanto do ponto do mundo é palha seca, de 0 a 1 (FireCells.TINDER): o trigal. Também da thread.
var tinder_at: Callable

var _cells: FireCells
var _thread: SteadyThread = SteadyThread.new()
## Tempo que passou enquanto a thread ainda fazia o passo de antes.
var _waiting_seconds: float = 0.0
## A máscara do chão em que o passo começou: a versão (mudou, as pinceladas são dadas de novo no
## chão de agora) e ela mesma (trocada por outra, a lista da frente não vale mais).
var _seen_version: int = 0
var _seen_mask: PackedByteArray
var _burning_count: int = 0
## A lista da frente grande de agora (null sem nenhuma).
var _plan: FireFrontPlan
var _light: OmniLight3D
var _emitters: FireEmitters
## Frentes pedidas sem bloquear a thread do fogo (x, y, z do mundo e raio em metros).
var _queued_ignites: Array[Vector4] = []


func _ready() -> void:
	add_to_group(Destruction.RESTORABLE_GROUP)
	_cells = FireCells.new(ground.size, cell_size, ground.vertices_per_meter)
	_cells.random.seed = random_seed

	if random_seed == 0:
		_cells.random.randomize()

	ground.healed.connect(_on_ground_healed)
	_emitters = FireEmitters.new(cell_size)
	add_child(_emitters)
	_emitters.prewarm(ground.global_position)
	_add_light()
	set_process(false)


func _exit_tree() -> void:
	_thread.stop()
	_drop_plan()
	_queued_ignites.clear()


func _process(delta: float) -> void:
	_waiting_seconds += delta

	if _thread.is_busy():
		return

	_finish_step()
	_drain_queued_ignites()

	if not is_processing():
		return

	_begin_step()
	_thread.start(_cells.advance.bind(_waiting_seconds))
	_waiting_seconds = 0.0


## Acende a grama a até radius do ponto (terra e carvão ficam de fora), do meio para fora:
## KINDLE_PER_STEP células agora e outro tanto a cada quadro, para área grande não engasgar.
func ignite(world_center: Vector3, radius: float) -> void:
	var center: Vector2 = _cell_position(world_center)
	var front: Vector3 = Vector3(center.x, center.y, radius / cell_size)

	_finish_step()
	_drain_queued_ignites()
	_cells.kindling.append(Vector4(front.x, front.y, front.z, 0.0))
	_drop_plan()
	_seen_mask = ground.mask()
	_plan = FireFrontPlan.listed(front, _cells.columns, ground, cell_size)
	_kindle()


## Põe a frente na fila sem parar a thread do fogo nem pintar na thread principal: o próximo
## passo de _process entrega a frente para a SteadyThread assim que ela acabar o passo atual.
func queue_ignite(world_center: Vector3, radius: float) -> void:
	_queued_ignites.append(Vector4(world_center.x, world_center.y, world_center.z, radius))
	set_process(true)


## Passa seconds de fogo agora, sem thread: queima, espalha e apaga em passos de TICK_SECONDS.
func advance(seconds: float) -> void:
	_finish_step()
	_drain_queued_ignites()
	_begin_step()
	_cells.advance(seconds)
	_show_step()


## Continua aqui o fogo de outra grade (o chão dela foi trocado por este, maior): cada célula acesa
## lá acende a deste mesmo lugar com o vigor e o tempo que tinha, aos poucos como em ignite. A outra
## fica apagada.
func adopt_fire(other: FireGrid) -> void:
	_finish_step()
	other._finish_step()

	for index in other._cells.burning:
		var cell: Vector2i = Vector2i(_cell_position(other._cells.center_of(index)).floor())

		_cells.adopt(cell, other._cells, index)

	for entry in other._queued_ignites:
		queue_ignite(Vector3(entry.x, entry.y, entry.z), entry.w)

	other.restore()
	_kindle()


## Vem aí um fogo grande (o de uma explosão): os emissores ficam prontos antes dele.
func expect_fire() -> void:
	_emitters.fill_ahead()


## Células acesas, mais um por fogo que ignite ainda está abrindo, no último passo mostrado.
func burning_cell_count() -> int:
	return _burning_count + _queued_ignites.size()


func is_burning_at(world_point: Vector3) -> bool:
	_finish_step()

	return _cells.is_burning_at(Vector2i(_cell_position(world_point).floor()))


## Apaga o fogo inteiro na hora e limpa o histórico das células queimadas.
func restore() -> void:
	_thread.wait()
	_emitters.release_all()
	_drop_plan()
	_queued_ignites.clear()
	_cells.clear()
	_die_out()


## Um lote de células agora, e o resto a cada quadro.
func _kindle() -> void:
	_burning_count = _cells.count()
	_begin_step()
	_cells.kindle()
	_show_step()


## Espera o passo que a thread ainda faz e mostra o que ele mudou.
func _finish_step() -> void:
	_thread.wait()
	_show_step()


## Mostra ao fogo o chão e quem proteger, como estão agora.
func _begin_step() -> void:
	var is_guarding: bool = is_instance_valid(keep_clear_of)
	var spot: Vector3 = keep_clear_of.global_position if is_guarding else Vector3.ZERO

	if not is_same(_seen_mask, ground.mask()):
		_drop_plan()

	_seen_mask = ground.mask()
	_seen_version = ground.mask_version
	ground.show_to(_cells)
	_cells.keep_away_from(spot, keep_clear_radius if is_guarding else 0.0)
	_cells.burn_seconds = burn_seconds
	_cells.spread_seconds = spread_seconds
	_cells.spread_fade = spread_fade
	_cells.has_fuel_at = has_fuel_at
	_cells.tinder_at = tinder_at
	_cells.plan = _plan if _plan != null and _plan.is_ready() else null


## O passo que acabou aparece: a máscara do chão, as chamas, a luz, e quem ouve o fogo fica sabendo.
func _show_step() -> void:
	var lit: PackedVector3Array = _cells.lit_centers

	_paint_ground()
	_move_emitters()

	if _cells.light != Vector4.ZERO:
		_light.visible = true
		_light.light_energy = _cells.light.w
		_light.global_position = (
			Vector3(_cells.light.x, _cells.light.y, _cells.light.z) + Vector3.UP * LIGHT_HEIGHT
		)

	_cells.forget_changes()

	if _cells.count() > 0 or not _queued_ignites.is_empty():
		_burning_count = _cells.count()
		set_process(true)
	else:
		_die_out()

	if not lit.is_empty():
		cells_ignited.emit(lit)


## Se alguém mais mexeu no chão enquanto a thread contava (cratera, bola de fogo, outro fogo), as
## pinceladas vão uma a uma por cima do chão de agora.
func _paint_ground() -> void:
	var reach: float = cell_size * FireCells.KINDLE_REACH

	if _cells.lit_cells.is_empty() and _cells.burnt_out.is_empty():
		return

	if ground.mask_version == _seen_version and is_same(_seen_mask, ground.mask()):
		ground.take_fire(_cells.mask)
		_seen_mask = ground.mask()

		return

	for center in _cells.lit_centers:
		ground.kindle(center, reach, FireCells.FRESH_SCORCH, 1.0)

	for index in _cells.burnt_out:
		var center: Vector3 = _cells.center_of(index)

		ground.scorch(center, cell_size * FireCells.CHARRED_REACH, FireCells.CHARRED_BURN)
		ground.heat(center, reach, -1.0)


## As chamas ficam com as últimas células que pegaram: só as que cabem nos emissores.
func _move_emitters() -> void:
	var lit: PackedInt32Array = _cells.lit_cells

	for index in _cells.burnt_out:
		_emitters.release(index)

	for position in range(maxi(lit.size() - FireEmitters.MAX_EMITTERS, 0), lit.size()):
		if _cells.states[lit[position]] == FireCells.CellState.BURNING:
			_emitters.serve(lit[position], _cells.lit_centers[position])


## Sem célula acesa nem fogo abrindo: apaga a luz, para e avisa.
func _die_out() -> void:
	var was_burning: bool = _burning_count > 0

	_burning_count = 0
	_waiting_seconds = 0.0
	_light.visible = false
	set_process(false)

	if was_burning:
		_thread.stop()
		fire_died.emit()


## Transfere as frentes enfileiradas para _cells.kindling quando a thread não está ocupada.
func _drain_queued_ignites() -> void:
	var last_front: Vector3 = Vector3.ZERO
	var center: Vector2
	var front: Vector3

	if _queued_ignites.is_empty():
		return

	for entry in _queued_ignites:
		center = _cell_position(Vector3(entry.x, entry.y, entry.z))
		front = Vector3(center.x, center.y, entry.w / cell_size)
		_cells.kindling.append(Vector4(front.x, front.y, front.z, 0.0))
		last_front = front

	_queued_ignites.clear()
	_burning_count = _cells.count()

	if _plan == null:
		_seen_mask = ground.mask()
		_plan = FireFrontPlan.listed(last_front, _cells.columns, ground, cell_size)


## Larga a lista da frente, depois da thread dela.
func _drop_plan() -> void:
	if _plan != null:
		_plan.finish()

	_plan = null


## Grama recuperada volta a poder pegar fogo, e a lista de antes não vale mais.
func _on_ground_healed() -> void:
	_finish_step()
	_cells.forget_burnt()
	_drop_plan()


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
