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


## As pequenas do bando de caça seguem o grande, mas uma pequena avulsa, mesmo ao lado da
## presa, não inicia a caçada. O bando nasce pelo anel do mundo; o teste não monta `group` à mão.
func test_the_spawned_slime_pack_hunts_together_but_a_lone_blob_does_not(
	kind: Creature.Species = use_parameters([Creature.Species.WOLF, Creature.Species.BOAR])
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = Wilds.DEFAULT_SEED
	var sites: Array[CreatureRings.Site] = CreatureWildSites.place(FloorLayout.of_floor(1), rng)
	var first: int = sites.find_custom(
		func(s: CreatureRings.Site) -> bool:
			return s.species == Creature.Species.SLIME and s.has_leader
	)
	assert_ne(first, -1, "the floor has a slime hunting party")
	if first == -1:
		return

	var site: CreatureRings.Site = sites[first]
	_hero.global_position = site.spot + Vector3.RIGHT * 80.0
	var quarry: Creature = _spawn(kind, site.spot + Vector3.FORWARD * 14.0)
	var lone: Creature = _spawn(Creature.Species.SLIME, quarry.position + Vector3.RIGHT * 3.0)
	_run([lone, quarry], 3.0)
	assert_false(lone._feud.is_on(), "a round slime does not start a hunt")
	assert_false(quarry._feud.is_on())

	var rings: CreatureRings = CreatureRings.new()
	rings.prey = _hero
	rings.use_sites([site])
	add_child_autofree(rings)
	rings.set_process(false)
	for frame in CreatureRings.GROUP_BY_SPECIES[Creature.Species.SLIME].y:
		rings._process(STEP)

	var leaders: int = 0
	for member in site.members:
		if member.species == Creature.Species.SLIME_BRUTE:
			leaders += 1
	assert_eq(leaders, 1, "one humanoid leads this wild band")
	assert_gt(site.members.size(), leaders, "there are also round slimes")
	_run(site.members + [quarry, lone], 2.0)
	for member in site.members:
		assert_eq(member.prey, quarry, "the spawned party joins the same hunt")
	assert_false(lone._feud.is_on(), "another round slime is not part of the pack")
	assert_eq(lone.prey, _hero)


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

	# A primeira busca é sorteada antes de seed_random. Se começar tarde, o slime
	# ainda está no raio de chegada e passa de GO_HOME a WANDER no mesmo passo.
	slime._feud._look_left = 0.0
	_run([slime, wolf], 2.0)
	assert_true(slime._feud.is_on())
	assert_gt(slime.global_position.distance_to(slime.home), CreatureRoam.HOME_REACHED)

	slime._feud._since = CreatureFeud.PATIENCE
	slime._physics_process(STEP)
	assert_false(slime._feud.is_on())
	assert_eq(slime.prey, _hero)
	assert_eq(slime.mood(), Creature.Mood.GO_HOME)


func test_a_timed_out_hunt_already_home_resumes_wandering() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3.ZERO)
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3(12.0, 0.0, 0.0))

	slime._feud._look_left = 0.0
	_run([slime, wolf], 2.0)
	assert_true(slime._feud.is_on())
	slime.global_position = slime.home + Vector3.RIGHT * (CreatureRoam.HOME_REACHED * 0.5)
	assert_lt(slime.global_position.distance_to(slime.home), CreatureRoam.HOME_REACHED)
	slime._feud._since = CreatureFeud.PATIENCE
	slime._physics_process(STEP)
	assert_false(slime._feud.is_on())
	assert_eq(slime.mood(), Creature.Mood.WANDER)
	assert_same(slime.prey, _hero)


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
