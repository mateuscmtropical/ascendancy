extends GutTest
## A Gloamwing: paira ao alcance da espada, acende antes de cada acerto, abre de longe com o
## mergulho, liga os golpes, cai no chão quando morre, e o bando da mina ataca um de cada vez.

const STEP: float = 1.0 / 60.0
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _hero: PlayerController
var _moths: Array[Creature] = []


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_moths = []


func test_a_sword_reaches_it_in_the_air() -> void:
	var moth: Creature = _spawn(Vector3(0.0, 0.0, 1.4), 1)
	var fighter: UnarmedFighter = UnarmedFighter.new()
	var slash: Impact

	fighter.request_attack(UnarmedFighter.Attack.SLASH)
	slash = fighter.impact_of(fighter.current_move(), Vector3.ZERO, Vector3.BACK)
	fighter.free()
	moth.take_world_impact(slash, _hero)
	assert_lt(moth.vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_true(moth.is_stunned(), "it is light: a blow shakes it")


func test_its_wings_light_up_before_the_blow_lands() -> void:
	var moth: Creature = _spawn(Vector3(0.0, 0.0, 4.0), 2)
	var model: GloamwingModel = moth._body._model as GloamwingModel
	var dim: float
	var bright: float

	moth.alert()
	model.set_process(false)
	model.pose(STEP)
	dim = model._shine.emission_energy_multiplier
	moth._artist._begin(&"swoop")

	while moth._artist.seconds_to_strike() > 0.05:
		moth._physics_process(STEP)
		model.pose(STEP)

	bright = model._shine.emission_energy_multiplier
	assert_gt(bright, dim * 3.0)

	while moth._artist.is_striking():
		moth._physics_process(STEP)
		model.pose(STEP)

	assert_lt(model._shine.emission_energy_multiplier, bright * 0.5)


func test_it_opens_from_afar_and_strings_its_blows() -> void:
	var moth: Creature = _spawn(Vector3(0.0, 0.0, 5.0), 3)
	var life: Vitals = (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals
	var seen: Dictionary[StringName, bool] = {}
	var longest: int = 0

	moth.alert()

	for _tick in 60 * 40:
		life.refill()
		moth._physics_process(STEP)
		seen[moth._artist.current()] = true
		longest = maxi(longest, moth._artist.chain())

	assert_gte(seen.size(), 6, "%s" % seen)
	assert_true(seen.has(&"swoop"))
	assert_gte(longest, 3)


func test_the_swarm_strikes_one_at_a_time() -> void:
	var life: Vitals = (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals
	var most: int = 0

	for index in 3:
		_spawn(Vector3(index * 2.0 - 2.0, 0.0, 5.0), 10 + index)

	_moths[0].alert()

	for moth in _moths:
		moth.alert()

	for _tick in 60 * 30:
		life.refill()

		for moth in _moths:
			moth._physics_process(STEP)

		most = maxi(
			most,
			_moths.filter(func(moth: Creature) -> bool: return moth._artist.holds_turn()).size()
		)

	assert_eq(most, 1)


func test_it_falls_when_it_dies() -> void:
	var moth: Creature = _spawn(Vector3(0.0, 0.0, 2.0), 4)
	var model: GloamwingModel = moth._body._model as GloamwingModel

	model.set_process(false)
	model.pose(STEP)
	assert_gt(model._body.position.y, 1.0)
	moth.vitals.take_damage(10000.0)

	for _tick in 60:
		model.pose(STEP)

	assert_lt(model._body.position.y, 0.4)


func test_its_end_glows_in_its_own_colour_not_in_white() -> void:
	var moth: Creature = _spawn(Vector3(0.0, 0.0, 2.0), 5)
	var effect: CreatureVanish = moth._body.vanish(func() -> void: pass)

	assert_gt(effect.materials().size(), 0)

	for look in effect.materials():
		assert_lt(look.emission.r, 0.4)


func _spawn(spot: Vector3, seed_value: int) -> Creature:
	var moth: Creature = Creature.new()

	moth.species = Creature.Species.GLOAMWING
	moth.prey = _hero
	moth.position = spot
	moth.seed_random(seed_value)
	_moths.append(moth)
	moth.group = _moths
	add_child_autofree(moth)
	moth.set_physics_process(false)

	return moth
