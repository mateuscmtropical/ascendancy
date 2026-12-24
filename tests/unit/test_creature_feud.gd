extends GutTest
## Bicho que caça bicho (CreatureFeud): o slime grande vai atrás do lobo e do javali, eles brigam de
## volta, o herói que bate num deles fica com ele, e a morte de um não dá nada a ninguém.

const STEP: float = 1.0 / 60.0

var _hero: Node3D


func before_each() -> void:
	_hero = Node3D.new()
	add_child_autofree(_hero)
	_hero.global_position = Vector3(200.0, 0.0, 0.0)


func test_the_great_slime_smells_a_wolf_and_both_fight() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3.ZERO)
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(15.0, 0.0, 0.0))

	_run([slime, wolf], 3.0)
	assert_true(slime._feud.is_on(), "the slime hunts")
	assert_eq(slime.prey, wolf)
	assert_eq(wolf.prey, slime, "the wolf bites back")


func test_the_hunt_ends_with_the_quarry_down_and_the_hunter_goes_back_to_the_hero() -> void:
	for kind: Creature.Species in [Creature.Species.WOLF, Creature.Species.BOAR]:
		var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3.ZERO)
		var quarry: Creature = _spawn(kind, Vector3(10.0, 0.0, 0.0))

		_run([slime, quarry], 90.0)
		assert_true(quarry.vitals.is_dead(), "the quarry falls")
		assert_false(slime.vitals.is_dead())
		assert_false(slime._feud.is_on())
		assert_eq(slime.prey, _hero)
		assert_false(quarry._last_striker is PlayerController, "nobody is paid for it")
		slime.free()


func test_a_blow_of_the_hero_takes_the_beast_for_himself() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3.ZERO)
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(12.0, 0.0, 0.0))

	_run([slime, wolf], 3.0)
	slime.alert()
	assert_false(slime._feud.is_on())
	assert_eq(slime.prey, _hero)
	assert_eq(slime.mood(), Creature.Mood.HUNT)


func test_the_pack_of_the_quarry_comes_too_and_nobody_else_hunts() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3.ZERO)
	var pack: Array[Creature] = []
	var goblin: Creature = _spawn(Creature.Species.GOBLIN, Vector3(0.0, 0.0, 9.0))

	for index in 3:
		pack.append(_spawn(Creature.Species.WOLF, Vector3(14.0, 0.0, index * 3.0)))

	for wolf in pack:
		wolf.group = pack

	_run([slime, goblin] + pack, 3.0)

	for wolf in pack:
		assert_eq(wolf.prey, slime)

	assert_false(goblin._feud.is_on(), "goblins hunt nobody")


func test_a_quarry_that_is_gone_leaves_the_hunter_in_peace() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3.ZERO)
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(12.0, 0.0, 0.0))

	_run([slime, wolf], 3.0)
	wolf.free()
	slime._physics_process(STEP)
	assert_eq(slime.prey, _hero)
	assert_eq(slime.mood(), Creature.Mood.WANDER)


func test_whoever_lives_in_a_pen_does_not_hunt() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3.ZERO)
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(12.0, 0.0, 0.0))

	slime.pen = Rect2(-4.0, -4.0, 8.0, 8.0)
	_run([slime, wolf], 3.0)
	assert_false(slime._feud.is_on())


func test_a_hunt_that_leads_nowhere_ends() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3.ZERO)
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(12.0, 0.0, 0.0))

	_run([slime, wolf], 2.0)
	assert_true(slime._feud.is_on())
	slime._feud._since = CreatureFeud.PATIENCE
	slime._physics_process(STEP)
	assert_false(slime._feud.is_on())
	assert_eq(slime.mood(), Creature.Mood.GO_HOME)


func _spawn(species: Creature.Species, spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.prey = _hero
	creature.position = spot
	creature.seed_random(int(spot.x) + species)
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature


func _run(creatures: Array, seconds: float) -> void:
	for tick in roundi(seconds / STEP):
		for creature: Creature in creatures:
			if not creature.vitals.is_dead():
				creature._physics_process(STEP)
