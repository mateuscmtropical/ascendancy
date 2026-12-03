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
func _ground_after(before: Callable, during: Callable) -> Array:
	var uses_draft: bool = false

	if before.is_valid():
		before.call()

	if during.is_valid():
		during.call()

	_scars.prepare_blast(_spawn, FIREBALL)
	uses_draft = _scars._scar_at(_spawn).draft != null
	_blast()

	var damage: Array = _damage_at_spawn()

	_scars.restore()
	_scars.flush_jobs()

	return [uses_draft] + damage


func _foresee() -> void:
	_scars.foresee_blast(_spawn, FIREBALL, _caster)
	_scars.flush_jobs()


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
	var flora: WildsScarFlora = scar.flora_of(WildsChunk.coords_of(_spawn.x, _spawn.z))

	for entry in flora.plant_count():
		plants.append(flora.height_of(entry))

	return [
		scar.rect,
		scar.ground._heights.duplicate(),
		scar.ground._mask.duplicate(),
		scar.ground._body.shape.map_data,
		plants,
	]


func _assert_same_ground(foreseen: Array, plain: Array) -> void:
	assert_eq(foreseen[1], plain[1], "o mesmo quadrado")
	assert_lt(Array(plain[2]).min(), -1.0, "cavou")
	assert_lt(_largest_gap(foreseen[2], plain[2]), TOLERANCE, "as mesmas alturas")
	assert_true(foreseen[3] == plain[3], "o mesmo queimado")
	assert_lt(_largest_gap(foreseen[4], plain[4]), TOLERANCE, "a mesma colisão")
	assert_lt(_largest_gap(foreseen[5], plain[5]), TOLERANCE, "as plantas na mesma altura")


func _largest_gap(some: PackedFloat32Array, others: PackedFloat32Array) -> float:
	var largest: float = 0.0 if some.size() == others.size() else INF

	for index in mini(some.size(), others.size()):
		largest = maxf(largest, absf(some[index] - others[index]))

	return largest
