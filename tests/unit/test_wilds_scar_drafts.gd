extends GutTest
## O chão da explosão que vem vindo (features/wilds/wilds_scar_draft.gd, wilds_scar_drafts.gd): fica
## pronto fora da cena sem mudar nada no mundo, e a explosão sai igual à que não foi prevista, no
## chão inteiro, em cima de uma cratera antiga e com um raio caindo no meio da carga.

const WORLD_SEED: int = 4242
const FIREBALL: float = 20.0
const BOLT: float = 3.0
## As contas fora da cena partem do canto do chão, e não do meio: sobra o arredondamento.
const TOLERANCE: float = 0.001

var _streamer: WildsStreamer
var _scars: WildsScars
var _spawn: Vector3
var _caster: ExplosionSpell


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_scars = WildsScars.new()
	_scars.streamer = _streamer
	add_child_autoqfree(_scars)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_caster = add_child_autoqfree(ExplosionSpell.new())
	_caster.global_position = _spawn + Vector3(0.0, 0.0, 18.0)


## As threads que contam as plantas leem os grupos dos pedaços, que o teste solta antes do chão de
## cratera (no jogo, sair da cena espera as threads antes de soltar os nós): fecha os chões antes.
func after_each() -> void:
	_scars.restore()
	_scars.flush_jobs()


func test_a_foreseen_blast_digs_the_same_ground() -> void:
	var foreseen: Array = _ground_after(_foresee, Callable())
	var plain: Array = _ground_after(Callable(), Callable())

	assert_true(foreseen[0], "usou o chão pronto")
	assert_false(plain[0])
	_assert_same_ground(foreseen, plain)


func test_the_foreseen_crater_shows_at_the_blast_without_waiting_for_the_queue() -> void:
	_small_blast(Vector3(14.0, 0.0, 6.0))
	_foresee()
	_scars.prepare_blast(_spawn, FIREBALL)
	# Só a primeira tarefa: o chão entra na cena, e as plantas dele ainda estão na fila.
	_scars._jobs._release()
	_scars._jobs.run(0)
	_scars.keep_clear_of = _caster
	_scars.keep_clear_radius = ExplosionSpell.CASTER_SAFE_RADIUS
	_scars.dig_crater(
		_spawn, FIREBALL * ExplosionSpell.CRATER_SHARE, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE
	)

	assert_false(_scars._jobs.is_empty())
	assert_lt(_scars.height_at(_spawn), _streamer.height_at(_spawn.x, _spawn.z) - 1.0)


func test_the_foreseen_blast_joins_an_older_crater() -> void:
	var older: Callable = _small_blast.bind(Vector3(14.0, 0.0, 6.0))
	var foreseen: Array = _ground_after(_call_both.bind(older, _foresee), Callable())
	var plain: Array = _ground_after(older, Callable())

	assert_true(foreseen[0], "usou o chão pronto")
	_assert_same_ground(foreseen, plain)


func test_a_bolt_that_lands_during_the_charge_is_not_lost() -> void:
	var bolt: Callable = _small_blast.bind(Vector3(-16.0, 0.0, 9.0))
	var foreseen: Array = _ground_after(_foresee, bolt)
	var plain: Array = _ground_after(Callable(), bolt)

	assert_true(foreseen[0], "a previsão é refeita com o buraco do raio")
	_assert_same_ground(foreseen, plain)


func test_a_bolt_between_the_release_and_the_blast_is_not_lost() -> void:
	var bolt: Callable = _small_blast.bind(Vector3(-16.0, 0.0, 9.0))
	var plain: Array

	_foresee()
	_scars.prepare_blast(_spawn, FIREBALL)
	bolt.call()
	_blast()

	var foreseen: Array = _damage_at_spawn()

	_scars.restore()
	_scars.prepare_blast(_spawn, FIREBALL)
	bolt.call()
	_blast()
	plain = _damage_at_spawn()
	_assert_same_ground([true] + foreseen, [false] + plain)


## Achar as plantas e acertar uma a uma com a cratera custava 5 ms por quadro por 6 s depois do
## estouro: uma thread conta antes onde cada uma fica, e o estouro só troca os grupos prontos.
func test_the_plants_of_a_foreseen_blast_are_settled_before_it() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var scar: WildsScar
	var flora: WildsScarFlora

	_foresee()
	_scars.prepare_blast(_spawn, FIREBALL)
	_scars.flush_jobs()
	scar = _scars._scar_at(_spawn)
	flora = scar.flora_of(coords)

	assert_true(flora.foresaw(scar.draft.ground_after()), "contadas para o chão que vem")
	assert_gt(flora._seen_after_by_key.size(), 0, "com os grupos que mudam já prontos")
	assert_eq(Array(flora._hidden).count(1), 0, "e nada mexido antes do estouro")

	_blast()
	assert_gt(Array(flora._hidden).count(1), 0)
	assert_false(flora.foresaw(scar.shown), "o previsto entra uma vez só")


## O grupo em que alguém mexeu entre a conta e o estouro (um golpe, o fogo) não pode ser trocado
## inteiro: ali vai planta por planta, e o resultado é o mesmo.
func test_a_group_changed_after_the_count_is_settled_plant_by_plant() -> void:
	var foreseen: Array = _ground_after(_foresee, Callable(), _nudge_every_group)
	var plain: Array = _ground_after(Callable(), Callable(), _nudge_every_group)

	assert_true(foreseen[0], "usou o chão pronto")
	_assert_same_ground(foreseen, plain)


## A colisão afunda um pedaço por quadro, e as plantas de cada um só eram entregues depois de todos:
## o estouro, 0,4 s depois de soltar, pegava pedaços ainda sem conta, que iam planta por planta.
func test_the_plants_are_handed_over_before_the_collision_sinks() -> void:
	var chunk: WildsChunk = _streamer.chunk_at(_spawn.x, _spawn.z)
	var before: PackedFloat32Array = chunk.collision_heights.duplicate()
	var scar: WildsScar
	var under: Array[Vector2i]

	_foresee()
	_scars.prepare_blast(_spawn, FIREBALL)
	scar = _scars._scars[0]
	under = _scars._chunks_under(scar.rect)
	_scars._jobs._release()

	# O chão entra na cena e, logo atrás, as plantas de cada pedaço.
	for job in under.size() + 1:
		_scars._jobs.run(0)

	assert_gt(under.size(), 1)
	assert_eq(under.map(scar.flora_of).count(null), 0, "todas as plantas já estão com a thread")
	assert_eq(chunk.collision_heights, before, "e a colisão ainda espera a vez")
	_scars.flush_jobs()


## A colisão do chão novo por cima do estrago do antigo é uma conta por célula (32 mil no chão
## largo), feita no quadro em que ele entra: agora vem pronta de uma thread.
func test_the_collision_over_an_older_crater_comes_counted_from_a_thread() -> void:
	var ground: WildsScarGround = _ground_placed_over_an_older_crater(Callable())

	assert_gt(ground._ahead_cells.size(), 0)
	assert_true(ground._ahead_heights == ground._heights, "o antigo não mudou: a conta vale")
	assert_true(ground._body.shape.map_data == ground._ahead_cells, "e é ela a colisão")
	assert_true(ground._body.shape.map_data == _cells_of(ground), "igual à contada na hora")
	_scars.flush_jobs()


## O chão antigo que muda entre a cópia e a entrada do novo (um raio, a cura) não fica com a
## colisão de antes.
func test_an_older_crater_that_changes_meanwhile_is_counted_when_the_ground_enters() -> void:
	var ground: WildsScarGround = _ground_placed_over_an_older_crater(_dig_the_older_crater)

	assert_false(ground._ahead_heights == ground._heights, "a conta da thread já não vale")
	assert_true(ground._body.shape.map_data == _cells_of(ground))
	_scars.flush_jobs()


## Sem ninguém mexer nos grupos entre a conta e o estouro, nada fica para pôr planta por planta.
func test_untouched_groups_are_swapped_whole() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var scar: WildsScar = _scar_with_the_crater_shown(Callable())

	assert_true(scar.has_foreseen_flora(coords))
	assert_eq(scar.settle_foreseen_flora(coords), 0, "todos os grupos trocados inteiros")
	assert_gt(Array(scar.flora_of(coords)._hidden).count(1), 0, "e a relva do meio já sumiu")
	assert_false(scar.has_foreseen_flora(coords), "o previsto entra uma vez só")
	_scars.flush_jobs()


## Pôr um pedaço inteiro planta por planta numa tarefa só segurava o quadro do estouro: o que não
## deu para trocar vai em partes, como o acerto comum.
func test_the_plant_by_plant_fallback_goes_in_parts() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var scar: WildsScar = _scar_with_the_crater_shown(_nudge_every_group)
	var flora: WildsScarFlora = scar.flora_of(coords)
	var queued: int = _scars._jobs._jobs.size()
	var plants: int = WildsScarPlants.PLANTS_PER_JOB * 2 + 1

	_scars._plants._push_parts(scar.settle_chunk_flora, coords, plants)
	assert_eq(_scars._jobs._jobs.size() - queued, 3, "300 plantas por tarefa")

	assert_gt(scar.settle_foreseen_flora(coords), 0, "os grupos mexidos não foram trocados")
	scar.settle_chunk_flora(coords, Vector2i(0, 2))
	assert_not_null(flora._seen, "a primeira parte não fecha o acerto")
	assert_false(scar.has_foreseen_flora(coords), "e ele não entra de novo no meio das partes")
	scar.settle_chunk_flora(coords, Vector2i(1, 2))
	assert_null(flora._seen)
	_scars.flush_jobs()


## No estouro a varredura mexe em algum grupo de quase todo pedaço: só as plantas dos grupos que não
## deram para trocar vão uma a uma, e o resultado é o mesmo.
func test_only_the_plants_of_a_changed_group_go_one_by_one() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var scar: WildsScar = _scar_with_the_crater_shown(_nudge_one_group)
	var flora: WildsScarFlora = scar.flora_of(coords)
	var left: int = scar.settle_foreseen_flora(coords)
	var foreseen: Array
	var plain: Array

	assert_gt(left, 0, "o grupo mexido não foi trocado")
	assert_lt(left * 4, flora.plant_count(), "e só as plantas dele ficam para pôr uma a uma")
	scar.settle_chunk_flora(coords, Vector2i(0, 1))
	_scars.restore()
	_scars.flush_jobs()

	foreseen = _ground_after(_foresee, Callable(), _nudge_one_group)
	plain = _ground_after(Callable(), Callable(), _nudge_one_group)
	assert_true(foreseen[0], "usou o chão pronto")
	_assert_same_ground(foreseen, plain)


## O fogo que alcança as plantas antes de o previsto entrar não mexe nelas (o grupo não poderia mais
## ser trocado inteiro): a caixa espera e é vista na leva seguinte à entrada dele.
func test_fire_before_the_settle_waits_for_it() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var scar: WildsScar = _scar_with_the_crater_shown(Callable())
	var flora: WildsScarFlora = scar.flora_of(coords)
	var spared: int = _first_grass_the_blast_spares(flora)

	scar.ground.scorch(flora.spot_of(spared), 3.0, 1.0)
	scar._burn_flora(PackedVector3Array([flora.spot_of(spared)]))
	_pass_batch(scar)

	assert_false(flora.is_hidden(spared), "espera o previsto")
	assert_eq(scar.settle_foreseen_flora(coords), 0, "que ainda entra grupo por grupo")
	_pass_batch(scar)
	assert_true(flora.is_hidden(spared), "e some com ele")
	_scars.flush_jobs()


## A bola de fogo cava direto no chão de cratera, sem passar por WildsScars: as plantas de um pedaço
## que chega depois já não podem entrar como a explosão as deixou.
func test_a_hole_dug_straight_into_the_ground_drops_the_foreseen_plants() -> void:
	var coords: Vector2i = WildsChunk.coords_of(_spawn.x, _spawn.z)
	var scar: WildsScar = _scar_with_the_crater_shown(Callable())

	assert_not_null(scar._ground_to_foresee())
	scar.ground.dig_crater(_spawn + Vector3(6.0, 0.0, 0.0), 2.0, 1.0)

	assert_false(scar.has_foreseen_flora(coords))
	assert_null(scar._ground_to_foresee())
	_scars.flush_jobs()


func test_foreseeing_changes_nothing_in_the_world() -> void:
	var chunk: WildsChunk = _streamer.chunk_at(_spawn.x, _spawn.z)
	var before: PackedFloat32Array = chunk.collision_heights.duplicate()

	_foresee()

	assert_eq(_scars.scars().size(), 0)
	assert_eq(_scars.cutouts().size(), 0)
	assert_eq(_scars.height_at(_spawn), _streamer.height_at(_spawn.x, _spawn.z))
	assert_eq(chunk.collision_heights, before)
	_scars.restore()
	_scars.flush_jobs()
	assert_eq(_scars._drafts._drafts.size(), 0)


func test_only_the_blasts_of_now_and_of_the_next_circle_are_kept() -> void:
	for energy_step in 4:
		_scars.foresee_blast(_spawn, FIREBALL + energy_step, _caster)

	_scars.flush_jobs()
	assert_eq(_scars._drafts._drafts.size(), WildsScarDrafts.MAX_DRAFTS)
	_scars.prepare_blast(_spawn, FIREBALL + 3.0)
	assert_eq(_scars._drafts._drafts.size(), 0, "a outra sai junto")


## Se a explosão usou o chão pronto, e como ficou o chão dela.
func _ground_after(before: Callable, during: Callable, prepared: Callable = Callable()) -> Array:
	var uses_draft: bool = false

	if before.is_valid():
		before.call()

	if during.is_valid():
		during.call()

	_scars.prepare_blast(_spawn, FIREBALL)
	uses_draft = _scars._scar_at(_spawn).draft != null

	if prepared.is_valid():
		_scars.flush_jobs()
		prepared.call()

	_blast()

	var damage: Array = _damage_at_spawn()

	_scars.restore()
	_scars.flush_jobs()

	return [uses_draft] + damage


func _foresee() -> void:
	_scars.foresee_blast(_spawn, FIREBALL, _caster)
	_scars.flush_jobs()


## O chão com a cratera prevista já à mostra e as plantas ainda por acertar (na fila); prepared
## roda entre a conta das plantas e o estouro.
func _scar_with_the_crater_shown(prepared: Callable) -> WildsScar:
	_foresee()
	_scars.prepare_blast(_spawn, FIREBALL)
	_scars.flush_jobs()

	if prepared.is_valid():
		prepared.call()

	# A thread acaba de contar as plantas do pedaço do meio antes do estouro, como na carga longa.
	_scars._scar_at(_spawn).flora_of(WildsChunk.coords_of(_spawn.x, _spawn.z)).finish()
	_scars.dig_crater(
		_spawn, FIREBALL * ExplosionSpell.CRATER_SHARE, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	_scars.scorch(_spawn, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)

	return _scars._scar_at(_spawn)


## O chão da explosão prevista, já na cena por cima de uma cratera antiga; meanwhile roda entre a
## abertura dele (soltar a magia) e a entrada na cena.
func _ground_placed_over_an_older_crater(meanwhile: Callable) -> WildsScarGround:
	var scar: WildsScar

	_small_blast(Vector3(14.0, 0.0, 6.0))
	_foresee()

	# A conta da explosão prevista acaba antes de soltar, como na carga longa.
	for draft: WildsScarDraft in _scars._drafts._drafts:
		OwnThreads.wait_for(draft.task)

	_scars.prepare_blast(_spawn, FIREBALL)
	scar = _scars._scars[-1]

	if meanwhile.is_valid():
		meanwhile.call()

	_scars._jobs._release()
	_scars._jobs.run(0)

	return scar.ground


func _dig_the_older_crater() -> void:
	_scars._scars[0].ground.dig_crater(_spawn + Vector3(14.0, 0.0, 6.0), 2.0, 3.0)


func _cells_of(ground: WildsScarGround) -> PackedFloat32Array:
	return BlastGroundBody.cells_over(ground.relief, ground._heights, ground.vertices_per_meter)


## Um quadro entrega à thread o que o fogo alcançou e o seguinte, com ela pronta, o aplica.
func _pass_batch(scar: WildsScar) -> void:
	scar._process(0.0)

	while scar._burn_thread.is_busy():
		OS.delay_msec(1)

	scar._process(0.0)


## Uma planta que queima e que a explosão prevista deixa em pé.
func _first_grass_the_blast_spares(flora: WildsScarFlora) -> int:
	for entry in flora.plant_count():
		if flora.burns(entry) and flora._seen_hidden[entry] == 0 and not flora.is_hidden(entry):
			return entry

	return -1


## Desenha a primeira planta de cada grupo do pedaço do meio um pouco fora do lugar.
func _nudge_every_group() -> void:
	var view: WildsChunkView = _streamer.views_in(Rect2(_spawn.x, _spawn.z, 1.0, 1.0))[0]
	var content: WildsChunkContent = view.content()

	for group: MultiMeshInstance3D in content.flora_groups():
		content.place(group, 0, content.placed_transform(group, 0).translated(Vector3.UP))


## Desenha a primeira planta do primeiro grupo de relva com planta perto do meio da explosão (que a
## explosão sempre mexe) um pouco fora do lugar.
func _nudge_one_group() -> void:
	var view: WildsChunkView = _streamer.views_in(Rect2(_spawn.x, _spawn.z, 1.0, 1.0))[0]
	var content: WildsChunkContent = view.content()
	var groups: Dictionary[MultiMeshInstance3D, bool] = content.flora_groups()
	var near: Array = groups.keys().filter(_burns_near_the_middle.bind(content, groups))
	var grass: MultiMeshInstance3D = near[0]

	content.place(grass, 0, content.placed_transform(grass, 0).translated(Vector3.UP))


func _burns_near_the_middle(
	group: MultiMeshInstance3D,
	content: WildsChunkContent,
	groups: Dictionary[MultiMeshInstance3D, bool]
) -> bool:
	var plants: PackedFloat32Array = content.chunk().flora[content.key_of(group)]
	var middle: Vector3 = _spawn - content.chunk().origin()

	if not groups[group]:
		return false

	for offset in range(0, plants.size(), WildsChunk.TRANSFORM_FLOATS):
		if Vector2(plants[offset + 3] - middle.x, plants[offset + 11] - middle.z).length() < 6.0:
			return true

	return false


func _call_both(first: Callable, second: Callable) -> void:
	first.call()
	second.call()


func _small_blast(offset: Vector3) -> void:
	var spot: Vector3 = _spawn + offset

	_scars.keep_clear_of = null
	_scars.prepare_blast(spot, BOLT)
	_scars.dig_crater(spot, BOLT * ExplosionSpell.CRATER_SHARE, 1.0)
	_scars.scorch(spot, BOLT * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()


func _blast() -> void:
	_scars.keep_clear_of = _caster
	_scars.keep_clear_radius = ExplosionSpell.CASTER_SAFE_RADIUS
	_scars.dig_crater(
		_spawn, FIREBALL * ExplosionSpell.CRATER_SHARE, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	_scars.scorch(_spawn, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()


func _damage_at_spawn() -> Array:
	var scar: WildsScar = _scars._scar_at(_spawn)
	var plants: PackedFloat32Array = PackedFloat32Array()
	var hidden: PackedByteArray = PackedByteArray()
	var flora: WildsScarFlora = scar.flora_of(WildsChunk.coords_of(_spawn.x, _spawn.z))

	for entry in flora.plant_count():
		plants.append(flora.height_of(entry))
		hidden.append(int(flora.is_hidden(entry)))

	return [
		scar.rect,
		scar.ground._heights.duplicate(),
		scar.ground._mask.duplicate(),
		scar.ground._body.shape.map_data,
		plants,
		hidden,
	]


func _assert_same_ground(foreseen: Array, plain: Array) -> void:
	assert_eq(foreseen[1], plain[1], "o mesmo quadrado")
	assert_lt(Array(plain[2]).min(), -1.0, "cavou")
	assert_lt(_largest_gap(foreseen[2], plain[2]), TOLERANCE, "as mesmas alturas")
	assert_true(foreseen[3] == plain[3], "o mesmo queimado")
	assert_lt(_largest_gap(foreseen[4], plain[4]), TOLERANCE, "a mesma colisão")
	assert_lt(_largest_gap(foreseen[5], plain[5]), TOLERANCE, "as plantas na mesma altura")
	assert_gt(Array(plain[6]).count(1), 0, "a relva do meio queimou")
	assert_true(foreseen[6] == plain[6], "as mesmas plantas somem")


func _largest_gap(some: PackedFloat32Array, others: PackedFloat32Array) -> float:
	var largest: float = 0.0 if some.size() == others.size() else INF

	for index in mini(some.size(), others.size()):
		largest = maxf(largest, absf(some[index] - others[index]))

	return largest
