extends GutTest

const FRAMES_PER_TICK: int = 10
const FIRE_RADIUS: float = 12.0
const BIG_RADIUS: float = 20.0
const BURNT_MIDDLE: float = 3.0

var _ground: BlastGround
var _fire: FireGrid


class CountedCells:
	extends FireCells

	var heights_asked: int = 0
	var burns_asked: int = 0

	func _burn_at(sample: Vector2) -> float:
		burns_asked += 1

		return super(sample)

	func _height_at(sample: Vector2) -> float:
		heights_asked += 1

		return super(sample)


class PaintCountingGround:
	extends BlastGround

	var paints: int = 0

	func _record_damage(area: Rect2i) -> void:
		paints += 1
		super(area)


func before_each() -> void:
	_ground = BlastGround.new()
	_ground.size = 48.0
	_ground.vertices_per_meter = 2
	_ground.has_grass = false
	_fire = FireGrid.new()
	_fire.ground = _ground
	_fire.random_seed = 7
	add_child_autofree(_ground)
	add_child_autofree(_fire)
	_fire.ignite(Vector3.ZERO, FIRE_RADIUS)

	while not _fire._cells.kindling.is_empty():
		_fire._kindle()


## Um fogo de explosão tem milhares de células: todas no mesmo quadro davam um soluço a cada tique.
func test_a_big_fire_burns_a_share_of_its_cells_each_frame() -> void:
	var lit: int = _fire.burning_cell_count()
	var share: int = ceili(lit / float(FRAMES_PER_TICK)) + 1
	var most_in_a_frame: int = 0

	for frame in FRAMES_PER_TICK - 1:
		var before: PackedFloat32Array = _fire._cells.seconds_left.duplicate()

		_fire.advance(FireGrid.TICK_SECONDS / FRAMES_PER_TICK)
		most_in_a_frame = maxi(most_in_a_frame, _burnt_since(before))

	assert_gt(lit, 300, "fogo grande")
	assert_between(most_in_a_frame, 1, share)


func test_frames_or_one_step_burn_every_cell_once_per_tick() -> void:
	var before: PackedFloat32Array = _fire._cells.seconds_left.duplicate()
	var cells: Array = _fire._cells.burning.keys()

	for frame in FRAMES_PER_TICK + 1:
		_fire.advance(FireGrid.TICK_SECONDS / FRAMES_PER_TICK)

	for cell_index: int in cells:
		assert_between(
			before[cell_index] - _fire._cells.seconds_left[cell_index],
			FireGrid.TICK_SECONDS * 0.9,
			FireGrid.TICK_SECONDS * 2.1
		)

	_fire.advance(120.0)

	assert_eq(_fire.burning_cell_count(), 0, "o fogo morre sozinho")


func test_restoring_in_the_middle_of_a_tick_forgets_its_cells() -> void:
	_fire.advance(FireGrid.TICK_SECONDS * 0.5)
	_fire.restore()
	_fire.advance(FireGrid.TICK_SECONDS)

	assert_eq(_fire.burning_cell_count(), 0)
	assert_eq(
		Array(_fire._cells.seconds_left).min(), 0.0, "nenhuma célula apagada continua queimando"
	)


## O fogo do estouro cheio tenta 400 células por quadro e quase todas já estão queimadas pela
## explosão: a altura do chão (a conta cara) é só de quem acende.
func test_a_cell_that_does_not_light_never_asks_the_height() -> void:
	var fire: FireGrid = _fire_on(_plain_ground())
	var lit: int

	fire.ground.scorch(Vector3.ZERO, FIRE_RADIUS * 0.8, 1.0)
	fire.ignite(Vector3.ZERO, FIRE_RADIUS)

	while not fire._cells.kindling.is_empty():
		fire._kindle()

	lit = fire.burning_cell_count()
	assert_between(lit, 50, 400, "só a borda ainda verde acende")
	assert_eq((fire._cells as CountedCells).heights_asked, lit)


## No estouro cheio a frente passa 14 quadros só recusando as milhares de células do meio já
## queimado: com a lista feita na thread, ela conta essas sem perguntar ao chão, e o fogo sai igual,
## célula por célula e quadro por quadro.
func test_a_big_front_asks_the_ground_only_where_it_can_light() -> void:
	var plain: FireGrid = _big_fire(false)
	var listed: FireGrid = _big_fire(true)

	while not plain._cells.kindling.is_empty():
		plain._kindle()
		listed._kindle()
		assert_eq(listed._cells.kindling, plain._cells.kindling)

	assert_eq(listed._cells.states, plain._cells.states)
	assert_eq(listed._cells.seconds_left, plain._cells.seconds_left)
	assert_gt(plain.burning_cell_count(), 100)
	assert_not_null(listed._plan, "o fogo que queima o chão não desfaz a lista")
	assert_gt(
		(plain._cells as CountedCells).burns_asked - (listed._cells as CountedCells).burns_asked,
		200,
		"as do meio queimado a frente só conta"
	)


## O chão que sara troca de máscara e volta a ter grama: a lista de antes não vale mais.
func test_the_list_is_dropped_when_the_ground_heals() -> void:
	var plain: FireGrid = _big_fire(false)
	var listed: FireGrid = _big_fire(true)

	plain.ground.restore()
	listed.ground.restore()

	while not plain._cells.kindling.is_empty():
		plain._kindle()
		listed._kindle()

	assert_null(listed._plan)
	assert_eq(listed._cells.states, plain._cells.states)


## Um fogo grande num chão com o meio queimado, com a primeira leva já acesa; com is_listed a
## lista das posições que podem acender já está pronta, sem ela o fogo fica sem lista.
func _big_fire(is_listed: bool) -> FireGrid:
	var fire: FireGrid = _fire_on(_plain_ground())

	# Queimado cheio até perto da borda da pincelada, como o meio de uma explosão.
	fire.ground.scorch(Vector3.ZERO, BIG_RADIUS * 0.8, BURNT_MIDDLE)
	fire.ignite(Vector3.ZERO, BIG_RADIUS)
	fire._plan.finish()
	# A primeira leva sai antes ou depois da lista ficar pronta, conforme a thread: só conta daqui.
	(fire._cells as CountedCells).burns_asked = 0

	if not is_listed:
		fire._drop_plan()

	return fire


## Em jogo o passo do fogo corre numa thread e o quadro só mostra o que ela acabou: com a mesma
## semente, o fogo tem de sair igual ao do passo feito na hora (na thread principal ele gastava
## 2,6 ms por quadro no pico do estouro).
func test_the_fire_made_in_its_thread_is_the_one_made_in_the_frame() -> void:
	var in_frame: FireGrid = _fire_on(_plain_ground())
	var in_thread: FireGrid = _fire_on(_plain_ground())
	var lit: Dictionary[FireGrid, PackedVector3Array] = {}

	for fire: FireGrid in [in_frame, in_thread]:
		lit[fire] = PackedVector3Array()
		fire.cells_ignited.connect(
			func(points: PackedVector3Array) -> void: lit[fire].append_array(points)
		)
		fire.set_process(false)
		fire.ignite(Vector3.ZERO, FIRE_RADIUS)
		fire._drop_plan()

	for _frame in 400:
		in_frame.advance(1.0 / 60.0)
		in_thread._process(1.0 / 60.0)
		in_thread._thread.wait()

	in_thread._finish_step()
	assert_gt(lit[in_thread].size(), 300)
	assert_eq(lit[in_thread], lit[in_frame], "as mesmas células, na mesma ordem")
	assert_eq(in_thread._cells.states, in_frame._cells.states)
	assert_true(in_thread.ground.mask() == in_frame.ground.mask(), "o chão pintado igual")


## Uma cratera aberta enquanto a thread conta não pode sumir quando a máscara do fogo chega.
func test_the_ground_dug_while_the_thread_counts_keeps_both_marks() -> void:
	var fire: FireGrid = _fire_on(_plain_ground())
	var crater: Vector3 = Vector3(-18.0, 0.0, -18.0)
	var burning: Vector3

	fire.ignite(Vector3.ZERO, FIRE_RADIUS)
	fire._process(1.0 / 60.0)
	fire.ground.scorch(crater, 3.0, 1.0)
	fire.cells_ignited.connect(
		func(points: PackedVector3Array) -> void: burning = points[-1], CONNECT_ONE_SHOT
	)
	fire._finish_step()

	assert_almost_eq(fire.ground.burn_at(crater), 1.0, 0.01, "a cratera fica")
	assert_gt(fire.ground.burn_at(burning), 0.0, "e a célula que pegou também")


func test_a_fire_that_leaves_the_scene_ends_its_thread() -> void:
	var fire: FireGrid = _fire_on(_plain_ground())

	fire.ignite(Vector3.ZERO, FIRE_RADIUS)
	fire._process(1.0 / 60.0)
	assert_true(fire._thread._thread.is_started())
	remove_child(fire)
	assert_false(fire._thread._thread.is_started())


## O fogo de explosão acende 24 células no primeiro quadro: fazer ali os 24 emissores (três nós de
## partículas cada) era um soluço. Avisado antes, o fogo faz uns poucos por quadro na espera.
func test_a_fire_told_ahead_has_its_emitters_made_before_it_lights() -> void:
	var ground: BlastGround = BlastGround.new()
	var fire: FireGrid = FireGrid.new()
	var emitters: FireEmitters
	var made: int

	ground.size = 48.0
	ground.vertices_per_meter = 2
	ground.has_grass = false
	fire.ground = ground
	fire.random_seed = 7
	add_child_autofree(ground)
	add_child_autofree(fire)
	emitters = fire._emitters
	assert_false(emitters.is_processing(), "sem aviso, nenhum emissor é feito antes da hora")
	fire.expect_fire()
	emitters._process(0.0)
	assert_eq(emitters._free.size(), FireEmitters.FILLED_PER_FRAME, "uns poucos por quadro")

	for _frame in FireEmitters.MAX_EMITTERS:
		emitters._process(0.0)

	made = emitters.get_child_count()
	assert_eq(emitters._free.size(), FireEmitters.MAX_EMITTERS)
	assert_false(emitters.is_processing(), "feitos todos, para")
	fire.ignite(Vector3.ZERO, FIRE_RADIUS)
	assert_gt(fire.burning_cell_count(), 0)
	assert_eq(emitters.get_child_count(), made, "o primeiro quadro do fogo não faz emissor")


## Com todos os emissores em uso, a célula nova leva o da mais antiga, que nem chega a apagar.
func test_with_every_emitter_in_use_a_new_cell_takes_the_oldest_still_lit() -> void:
	var emitters: FireEmitters = FireEmitters.new(1.0)
	var new_cell: int = FireEmitters.MAX_EMITTERS
	var spot: Vector3 = Vector3(3.0, 1.0, -2.0)
	var oldest: Node3D

	add_child_autofree(emitters)

	for cell in FireEmitters.MAX_EMITTERS:
		emitters.serve(cell, Vector3.ZERO)

	oldest = emitters._by_cell[0]
	emitters.serve(new_cell, spot)

	assert_eq(emitters.get_child_count(), FireEmitters.MAX_EMITTERS, "nenhum emissor a mais")
	assert_false(emitters._by_cell.has(0), "a célula mais antiga fica sem")
	assert_same(emitters._by_cell[new_cell], oldest)
	assert_eq(oldest.global_position, spot)
	assert_true(
		oldest.get_children().all(
			func(particles: GPUParticles3D) -> bool: return particles.emitting
		)
	)

	emitters.release(new_cell)
	emitters.serve(new_cell + 1, Vector3.ZERO)
	assert_same(emitters._by_cell[new_cell + 1], oldest, "o que apagou volta a servir")
	assert_true((oldest.get_child(0) as GPUParticles3D).emitting, "e acende de novo")


## O passo de fogo pinta o chão numa cópia, e o chão recebe tudo de uma vez.
func test_a_step_paints_the_ground_once() -> void:
	var ground: PaintCountingGround = PaintCountingGround.new()
	var fire: FireGrid

	add_child_autofree(_sized(ground))
	fire = _fire_on(ground)
	ground.paints = 0
	fire.ignite(Vector3.ZERO, FIRE_RADIUS)

	assert_eq(fire._cells.burning.size(), FireGrid.KINDLE_PER_STEP)
	assert_eq(ground.paints, 1)


func test_kindle_paints_the_same_bytes_as_scorch_then_heat() -> void:
	var kindled: BlastGround = _plain_ground()
	var painted: BlastGround = _plain_ground()
	var spots: Array[Vector3] = [
		Vector3(3.0, 0.0, -5.0), Vector3(3.3, 0.0, 1.7), Vector3(23.6, 0.0, 0.0), Vector3.ZERO
	]
	var caster: Node3D = add_child_autofree(Node3D.new())

	caster.position = Vector3(1.0, 0.0, 1.0)

	for ground in [kindled, painted]:
		ground.keep_clear_of = caster
		ground.keep_clear_radius = 2.0
		ground.scorch(Vector3(3.0, 0.0, -5.0), 1.0, 0.6)

	for spot in spots:
		kindled.kindle(spot, 0.9, FireCells.FRESH_SCORCH, 1.0)
		painted.scorch(spot, 0.9, FireCells.FRESH_SCORCH)
		painted.heat(spot, 0.9, 1.0)

	assert_gt(Array(kindled._mask).max(), 0)
	assert_true(
		kindled._mask == painted._mask, "os mesmos bytes, dentro, na borda e perto de quem conjura"
	)
	assert_eq(kindled.is_damaged(), painted.is_damaged())


## A frente acendia um lote por quadro: a 120 fps o fogo da explosão abria em metade do tempo e
## cada quadro pagava o lote inteiro.
func test_the_front_opens_at_the_same_pace_with_any_fps() -> void:
	var lit_by_fps: Dictionary[int, int] = {}

	for fps in [60, 120]:
		var fire: FireGrid = FireGrid.new()

		fire.ground = _plain_ground()
		add_child_autofree(fire)
		fire.ignite(Vector3.ZERO, BIG_RADIUS)
		# Menos que um TICK_SECONDS: nada se espalha, só a frente anda.
		range(fps / 6).map(func(_frame: int) -> void: fire.advance(1.0 / fps))
		lit_by_fps[fps] = fire._cells.burning.size()

	assert_eq(lit_by_fps[60], FireGrid.KINDLE_PER_STEP * 11, "um lote ao acender e um por quadro")
	assert_eq(lit_by_fps[120], lit_by_fps[60])


## queue_ignite não trava esperando a SteadyThread ocupada nem pinta na thread principal, e acende
## as mesmas células que ignite síncrono quando a thread fica livre.
func test_queued_ignite_does_not_block_a_busy_thread_and_lights_the_same_cells() -> void:
	var immediate_ground: BlastGround = _plain_ground()
	var immediate_fire: FireGrid = _fire_on(immediate_ground)
	var queued_ground: PaintCountingGround = PaintCountingGround.new()
	var queued_fire: FireGrid
	var started: Semaphore = Semaphore.new()

	add_child_autofree(_sized(queued_ground))
	queued_fire = _fire_on(queued_ground)
	immediate_fire.spread_fade = 0.0
	queued_fire.spread_fade = 0.0
	queued_fire.set_process(false)
	queued_ground.paints = 0
	queued_fire._thread.start(
		func() -> void:
			started.post()
			OS.delay_msec(150)
	)
	started.wait()

	queued_fire.queue_ignite(Vector3.ZERO, 4.0)

	assert_true(queued_fire._thread.is_busy(), "não esperou a thread do fogo")
	assert_eq(queued_ground.paints, 0, "não pintou na thread principal")
	assert_eq(queued_fire.burning_cell_count(), 1, "conta como fogo pendente")
	queued_fire._thread.wait()

	immediate_fire.ignite(Vector3.ZERO, 4.0)

	while not immediate_fire._cells.kindling.is_empty():
		immediate_fire._kindle()

	for _frame in 4:
		queued_fire._process(1.0 / 60.0)
		queued_fire._thread.wait()

	queued_fire._finish_step()
	assert_gt(queued_fire._cells.burning.size(), 30)
	assert_eq(queued_fire._cells.states, immediate_fire._cells.states, "mesmas células acesas")
	assert_true(queued_ground.mask() == immediate_ground.mask(), "chão pintado igual")


func _plain_ground() -> BlastGround:
	return add_child_autofree(_sized(BlastGround.new()))


func _sized(ground: BlastGround) -> BlastGround:
	ground.size = 48.0
	ground.vertices_per_meter = 2
	ground.has_grass = false

	return ground


## Um fogo com contas que se contam, sempre o mesmo.
func _fire_on(ground: BlastGround) -> FireGrid:
	var fire: FireGrid = FireGrid.new()

	fire.ground = ground
	add_child_autofree(fire)
	fire._cells = CountedCells.new(ground.size, fire.cell_size, ground.vertices_per_meter)
	fire._cells.random.seed = 7

	return fire


## Células que queimaram neste passo (as que já estavam acesas e perderam tempo).
func _burnt_since(before: PackedFloat32Array) -> int:
	var burnt: int = 0

	for cell_index in before.size():
		burnt += 1 if _fire._cells.seconds_left[cell_index] < before[cell_index] else 0

	return burnt
