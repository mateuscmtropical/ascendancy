extends GutTest
## A conta de quem um golpe alcança nas plantas do mundo gerado (WildsFloraSweep), feita em thread
## e, para a magia que carrega, antes de ela sair.

const WORLD_SEED: int = 20260716
const STRONG: float = 3000.0
## A carga cheia não fecha sempre na mesma energia até a última casa.
const ALMOST_STRONG: float = STRONG - 1.0e-8

var _spawn: Vector3
var _streamer: WildsStreamer
var _breakables: WildsBreakables
var _spell: ExplosionSpell


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.open_world(WORLD_SEED)
	_spawn = Wilds.find_spawn(_streamer.terrain)
	_streamer.load_around(_spawn)
	_breakables = _streamer.breakables
	_spell = add_child_autoqfree(ExplosionSpell.new())


func test_a_foreseen_blast_does_exactly_what_an_unforeseen_one_does() -> void:
	var impact: Impact = _blast_at(Vector3(8.0, 0.0, 8.0))
	var untouched: Dictionary = _world()
	var unforeseen: Dictionary

	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()
	unforeseen = _world()
	assert_ne(unforeseen, untouched, "o estouro quebrou coisa")

	Destruction.restore_world(get_tree())
	await wait_process_frames(2)
	assert_eq(_world(), untouched)

	_breakables.foresee_world_impact(impact, _spell)
	assert_eq(_world(), untouched, "prever não mexe em nada")
	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()
	assert_eq(_world(), unforeseen)


func test_the_blast_uses_the_sweep_that_foresaw_it() -> void:
	var sweep: WildsFloraSweep

	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO), _spell)
	sweep = _sweeps()[0]
	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO), _spell)
	assert_eq(_sweeps().size(), 1, "a mesma previsão não é feita duas vezes")

	_breakables.take_world_impact(_blast_at(Vector3(0.1, 0.0, 0.0), ALMOST_STRONG), _spell)
	assert_true(_breakables._jobs._held_for.has(sweep.task))
	assert_true(_breakables._foresight.is_empty())


func test_a_bolt_during_the_charge_leaves_the_forecast_alone() -> void:
	var sweep: WildsFloraSweep

	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO), _spell)
	sweep = _sweeps()[0]
	_breakables.take_world_impact(_blast_at(Vector3(5.0, 0.0, 0.0), 500.0), null)
	_breakables.take_world_impact(_blast_at(Vector3.ZERO), _spell)

	assert_true(_breakables._jobs._held_for.has(sweep.task))


func test_a_blast_somewhere_else_is_swept_again() -> void:
	var sweep: WildsFloraSweep

	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO), _spell)
	sweep = _sweeps()[0]
	_breakables.take_world_impact(_blast_at(Vector3(5.0, 0.0, 0.0)), _spell)

	assert_false(_breakables._jobs._held_for.has(sweep.task))
	assert_true(_breakables._foresight.is_empty(), "a previsão errada é largada")


func test_what_broke_after_the_forecast_stays_broken() -> void:
	var impact: Impact = _blast_at(Vector3(8.0, 0.0, 8.0))
	var between: Dictionary

	_breakables.foresee_world_impact(impact, _spell)
	_breakables.burn_at(impact.origin + Vector3.RIGHT * 4.0, 10.0)
	_breakables._jobs.flush()
	between = _gone_plants()
	_breakables.take_world_impact(impact, _spell)
	_breakables.flush_jobs()

	assert_gt(between.size(), 0, "o fogo levou algumas depois da conta")
	assert_gt(_gone_plants().size(), between.size())
	assert_true(_gone_plants().has_all(between.keys()), "nenhuma volta")


func test_the_charging_spell_warns_the_world_once_the_aim_rests() -> void:
	var listener: Node = add_child_autoqfree(ForeseeListener.new())

	_spell.aim_from = _spell
	_spell.set_physics_process(false)
	_spell.begin_charge()
	_spell.charge_seconds = ExplosionSpell.FULL_CHARGE_SECONDS
	_spell._foresee(0.1)
	assert_eq(listener.impacts.size(), 0, "acabou de parar")

	for step in 10:
		_spell._foresee(0.1)

	assert_eq(listener.impacts.size(), 2, "avisa uma vez só, o de agora e o próximo")
	assert_eq(listener.impacts[0].energy, ExplosionSpell.MAX_ENERGY)

	_spell._effect.global_position += Vector3.RIGHT * 0.5

	for step in 10:
		_spell._foresee(0.1)

	assert_eq(listener.impacts.size(), 2, "a mira só tremeu")

	_spell._effect.global_position += Vector3.RIGHT * 5.0

	for step in 10:
		_spell._foresee(0.1)

	assert_eq(listener.impacts.size(), 4, "a mira mudou: avisa de novo")
	_spell.cancel()


func test_letting_go_on_the_bell_of_a_circle_uses_a_blast_already_foreseen() -> void:
	var listener: Node = add_child_autoqfree(ForeseeListener.new())

	_spell.aim_from = _spell
	_spell.set_physics_process(false)
	_spell.begin_charge()

	for closed in range(1, ChargeCircles.COUNT):
		_charge_to(ChargeCircles.closes_at(closed - 1) + ChargeCircles.NEXT_SECONDS * 0.5)
		_charge_to(ChargeCircles.closes_at(closed))
		_spell._effect.global_position = _spell.aim_point()

		var impact: Impact = ExplosionSpell._impact_at(
			_spell._effect.global_position, ExplosionSpell.energy_for(_spell.charge_seconds)
		)

		assert_true(listener.foresaw(impact), "círculo %d" % (closed + 1))

	_spell.cancel()


func test_the_world_keeps_the_forecast_of_now_and_of_the_next_circle() -> void:
	var first: WildsFloraSweep

	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO, 1000.0), _spell)
	first = _sweeps()[0]
	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO, 1200.0), _spell)
	assert_eq(_sweeps().size(), 2)
	_breakables.foresee_world_impact(_blast_at(Vector3.ZERO, 1400.0), _spell)
	assert_eq(_sweeps().size(), 2, "a mais velha sai")
	assert_false(_sweeps().has(first))

	_breakables.take_world_impact(_blast_at(Vector3.ZERO, 1200.0), _spell)
	assert_true(_breakables._foresight.is_empty(), "a usada e a que sobrou")


## Anda a carga até seconds, com a previsão olhando no meio do caminho.
func _charge_to(seconds: float) -> void:
	var step: float = (seconds - _spell.charge_seconds) / 20.0

	for tick in 20:
		_spell.charge_seconds += step
		_spell._effect.global_position = _spell.aim_point()
		_spell._foresee(step)


func _sweeps() -> Array:
	return _breakables._foresight.foreseen_by(_spell.get_instance_id())


func _blast_at(spot: Vector3, energy: float = STRONG) -> Impact:
	var ground: Vector3 = _spawn + spot

	ground.y = _streamer.height_at(ground.x, ground.z)

	return Impact.new(ground, Vector3.DOWN, ExplosionSpell.radius_for(energy), energy)


## Plantas, obstáculos e estrago de todos os pedaços.
func _world() -> Dictionary:
	var world: Dictionary = {}

	for view in _streamer.views_in(Rect2(-1.0e4, -1.0e4, 2.0e4, 2.0e4)):
		world[view.chunk.coords] = [
			view.chunk.flora.duplicate(true),
			view.chunk.obstacles.size(),
			_breakables.damage_of(view.chunk.coords).duplicate(),
		]

	return world


## Vector3i(pedaço, e a planta) de tudo o que some.
func _gone_plants() -> Dictionary:
	var gone: Dictionary = {}

	for coords in _breakables._damage_by_chunk:
		gone.merge(_gone_in(coords))

	return gone


func _gone_in(coords: Vector2i) -> Dictionary:
	var damage: Dictionary = _breakables.damage_of(coords)
	var gone: Dictionary = {}

	for plant: Vector2i in damage:
		if damage[plant] == WildsBreakables.Damage.GONE:
			gone[Vector4i(coords.x, coords.y, plant.x, plant.y)] = true

	return gone


class ForeseeListener:
	extends Node
	var impacts: Array[Impact] = []

	func _ready() -> void:
		add_to_group(Destruction.WORLD_IMPACT_GROUP)

	func foresee_world_impact(impact: Impact, _context: Node3D) -> void:
		impacts.append(impact)

	func foresaw(impact: Impact) -> bool:
		for foreseen in impacts:
			if impact.is_like(foreseen, WildsFloraSweep.ORIGIN_SLACK):
				return true

		return false

	func take_world_impact(_impact: Impact, _context: Node3D) -> void:
		pass
