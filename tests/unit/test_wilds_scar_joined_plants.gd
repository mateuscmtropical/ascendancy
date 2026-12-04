extends GutTest
## As plantas de uma explosão prevista que junta crateras antigas (as dos raios da tempestade que a
## carga chama) também vêm contadas para ela (WildsScarFlora.settle_as_foreseen), e ficam iguais às
## da explosão que não foi prevista, mesmo com o queimado das antigas mudando no meio da carga.

const WORLD_SEED: int = 4242
const FIREBALL: float = 20.0
const BOLT: float = 3.0
## A cratera antiga fica do lado de fora do quadrado que a explosão reescreve (alcance de 24 m).
const OLDER_OFFSET: Vector3 = Vector3(30.0, 0.0, 0.0)
const OLDER_SCORCH: float = 4.0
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
	_caster.global_position = _spawn - OLDER_OFFSET


## As threads que contam as plantas leem os grupos dos pedaços, que o teste solta antes do chão de
## cratera (no jogo, sair da cena espera as threads antes de soltar os nós): fecha os chões antes.
func after_each() -> void:
	_scars.restore()
	_scars.flush_jobs()


func test_the_plants_of_a_blast_over_an_older_crater_come_counted_for_it() -> void:
	var scar: WildsScar = _prepare(true)

	assert_eq(scar.draft._replaced.size(), 1, "junta a cratera antiga")
	assert_gt(_flora_of(scar).size(), 1)

	for flora in _flora_of(scar):
		assert_true(flora.foresaw(scar.draft.ground_after()), "contadas para o chão que vem")

	_blast()
	_scars.restore()
	_scars.flush_jobs()


## O fogo da cratera antiga queima mais depois de a conta do chão começar: fora do que a explosão
## reescreve vale o queimado de quando cada pedaço é contado, como no chão de verdade.
func test_plants_over_an_older_crater_end_as_without_the_forecast() -> void:
	var foreseen: Array = _plants_after(true)
	var plain: Array = _plants_after(false)

	assert_true(foreseen[0], "contadas para o chão que vem")
	assert_false(plain[0])
	assert_eq(foreseen[1].size(), plain[1].size(), "as mesmas plantas")
	assert_lt(_largest_gap(foreseen[1], plain[1]), TOLERANCE, "na mesma altura")
	assert_gt(Array(plain[2]).count(1), 0, "a relva queimou")
	assert_true(foreseen[2] == plain[2], "as mesmas plantas somem")
	assert_true(foreseen[3] == plain[3], "inclusive na cratera antiga, que queimou depois")


## Se as plantas vieram contadas, e a altura e o sumiço de cada uma (e os das que ficam perto da
## cratera antiga) depois da explosão.
func _plants_after(is_foreseen: bool) -> Array:
	var scar: WildsScar = _prepare(is_foreseen)
	var counted: bool = _flora_of(scar).all(
		func(flora: WildsScarFlora) -> bool: return flora.foresaw(scar._ground_to_foresee())
	)
	var heights: PackedFloat32Array = PackedFloat32Array()
	var hidden: PackedByteArray = PackedByteArray()
	var near_older: PackedByteArray = PackedByteArray()

	_blast()

	for flora in _flora_of(scar):
		_read_plants(flora, heights, hidden, near_older)

	_scars.restore()
	_scars.flush_jobs()

	return [counted, heights, hidden, near_older]


## A cratera antiga, a explosão prevista (ou não) e, depois da conta dela, mais queimado na antiga;
## devolve o chão novo já na cena, com as plantas contadas, antes do estouro.
func _prepare(is_foreseen: bool) -> WildsScar:
	var older: Vector3 = _spawn + OLDER_OFFSET
	var scar: WildsScar

	_scars.keep_clear_of = null
	_scars.prepare_blast(older, BOLT)
	_scars.dig_crater(older, BOLT * ExplosionSpell.CRATER_SHARE, 1.0)
	_scars.scorch(older, BOLT * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()

	if is_foreseen:
		_scars.foresee_blast(_spawn, FIREBALL, _caster)
		_scars.flush_jobs()

	# O fogo da antiga anda sem passar por WildsScars: a conta do chão novo não fica sabendo.
	_scars._scars[0].ground.scorch(older + Vector3(4.0, 0.0, 0.0), OLDER_SCORCH, 1.0)
	_scars.prepare_blast(_spawn, FIREBALL)
	_scars.flush_jobs()
	scar = _scars._scar_at(_spawn)

	for flora in _flora_of(scar):
		flora.finish()

	return scar


func _blast() -> void:
	_scars.keep_clear_of = _caster
	_scars.keep_clear_radius = ExplosionSpell.CASTER_SAFE_RADIUS
	_scars.dig_crater(
		_spawn, FIREBALL * ExplosionSpell.CRATER_SHARE, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	_scars.scorch(_spawn, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
	_scars.flush_jobs()


## As plantas de cada pedaço debaixo do chão, na ordem dos pedaços.
func _flora_of(scar: WildsScar) -> Array[WildsScarFlora]:
	var floras: Array[WildsScarFlora] = []
	var chunks: Array = scar._flora_by_chunk.keys()

	chunks.sort()

	for coords: Vector2i in chunks:
		floras.append(scar.flora_of(coords))

	return floras


func _read_plants(
	flora: WildsScarFlora,
	heights: PackedFloat32Array,
	hidden: PackedByteArray,
	near_older: PackedByteArray
) -> void:
	var older: Vector3 = _spawn + OLDER_OFFSET

	for entry in flora.plant_count():
		var spot: Vector3 = flora.spot_of(entry)

		heights.append(flora.height_of(entry))
		hidden.append(int(flora.is_hidden(entry)))

		if Vector2(spot.x - older.x, spot.z - older.z).length() < OLDER_SCORCH * 2.0:
			near_older.append(int(flora.is_hidden(entry)))


func _largest_gap(some: PackedFloat32Array, others: PackedFloat32Array) -> float:
	var largest: float = 0.0 if some.size() == others.size() else INF

	for index in mini(some.size(), others.size()):
		largest = maxf(largest, absf(some[index] - others[index]))

	return largest
