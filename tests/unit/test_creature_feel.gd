extends GutTest
## O jeito dos bichos de luta na hora: o susto ao ver o jogador antes de correr atrás dele, o
## golpe pesado, o ritmo que varia, o passo de lado entre golpes e o tamanho de cada um (70% a
## 130% da espécie).

const FLAT_GROUND: float = 0.0
const STEPS_PER_SECOND: int = 60
const FAR_AWAY: Vector3 = Vector3(10000.0, 0.0, 10000.0)

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func test_a_creature_that_sees_the_player_startles_before_it_gives_chase() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3(8.0, 0.0, 0.0))
	var start: Vector3 = slime.global_position

	await wait_physics_frames(2)
	_step(slime, Creature.NOTICE_SECONDS * 0.8)

	assert_eq(slime.mood(), Creature.Mood.NOTICE, "not chasing yet")
	assert_true(slime._body.is_notice_shown(), "the ! is up")
	assert_true(slime._body._notice_mark.fixed_size, "the ! keeps its size on screen when far")
	assert_true(slime._body._notice_mark.no_depth_test, "the ! shows over the tall grass")
	assert_almost_eq(_flat_distance(slime.global_position, start), 0.0, 0.01, "stands its ground")

	_step(slime, Creature.NOTICE_SECONDS * 0.4)

	assert_eq(slime.mood(), Creature.Mood.HUNT)
	assert_false(slime._body.is_notice_shown(), "the ! goes once the chase starts")


func test_a_creature_struck_while_startled_chases_at_once() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3(8.0, 0.0, 0.0))

	await wait_physics_frames(2)
	assert_eq(slime.mood(), Creature.Mood.NOTICE)

	slime.take_world_impact(_blow_at(slime, 10.0), _prey)

	assert_eq(slime.mood(), Creature.Mood.HUNT)


func test_the_big_slime_shrugs_off_three_blows_and_staggers_on_the_fourth() -> void:
	var brute: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3(3.0, 0.0, 0.0))

	await wait_physics_frames(2)

	for blow in CreatureBlows.HITS_TO_BREAK[Creature.Species.SLIME_BRUTE] - 1:
		brute.take_world_impact(_blow_at(brute, 20.0), _prey)
		_step(brute, 0.5)
		assert_false(brute.is_stunned(), "blow %d: stands firm" % (blow + 1))

	brute.take_world_impact(_blow_at(brute, 20.0), _prey)

	assert_true(brute.is_stunned(), "the fourth blow in a row breaks its poise")

	_step(brute, CreatureBlows.POISE_BREAK_SECONDS + 0.05)

	assert_false(brute.is_stunned(), "a short stagger")


func test_the_big_slime_poise_comes_back_between_slow_blows() -> void:
	var brute: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3(3.0, 0.0, 0.0))

	await wait_physics_frames(2)

	for blow in CreatureBlows.HITS_TO_BREAK[Creature.Species.SLIME_BRUTE]:
		brute.take_world_impact(_blow_at(brute, 20.0), _prey)
		assert_false(brute.is_stunned(), "blow %d, far apart: stands firm" % (blow + 1))
		_step(brute, CreatureBlows.POISE_CHAIN_SECONDS + 0.2)


func test_a_bigger_creature_has_a_bigger_body_hit_capsule_and_reach() -> void:
	var small: Creature = _spawn(Creature.Species.WOLF, Vector3(40.0, 0.0, 0.0), 0.7)
	var big: Creature = _spawn(Creature.Species.WOLF, Vector3(60.0, 0.0, 0.0), 1.3)
	var base: Vector2 = CreatureStats.BODY_BY_SPECIES[Creature.Species.WOLF]

	assert_almost_eq(big._body.scale.x, 1.3, 0.001)
	assert_almost_eq(small._body.scale.x, 0.7, 0.001)
	assert_almost_eq(big.body_size(), base * 1.3, Vector2.ONE * 0.001)
	assert_lt(small.body_size().x, base.x, "the hit capsule shrinks with the body")


func test_the_world_spawns_creatures_of_varied_size_within_thirty_percent() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var sizes: Array[float] = []

	rings.clearing = WildsClearing.hub_default()
	rings.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	rings.prey = _prey
	rings.place_sites(7)
	add_child_autofree(rings)
	rings.set_process(false)

	for site in rings.ring_sites():
		_prey.global_position = FAR_AWAY
		rings._process(CreatureRings.CHECK_SECONDS + 0.01)
		_prey.global_position = site.spot
		rings._process(CreatureRings.CHECK_SECONDS + 0.01)
		sizes.append_array(site.members.map(func(member: Creature) -> float: return member.size))

	assert_gt(sizes.size(), 10)
	assert_gte(sizes.min(), 1.0 - CreatureRings.SIZE_SPREAD)
	assert_lte(sizes.max(), 1.0 + CreatureRings.SIZE_SPREAD)
	assert_gt(sizes.max() - sizes.min(), 0.2, "not all the same size")


func test_creatures_mix_a_slow_heavy_blow_into_their_attacks() -> void:
	var goblin: Creature = _spawn(Creature.Species.GOBLIN, Vector3(40.0, 0.0, 0.0))
	var windups: Array[float] = []

	goblin.seed_random(7)

	for blow in 60:
		goblin._wind_up_blow()
		windups.append(goblin._windup)

	var heavy: int = windups.count(Creature.HEAVY_WINDUP)

	assert_between(heavy, 10, 35, "about a third heavy: %d of 60" % heavy)
	assert_true(windups.has(CreatureStats.WINDUP_BY_SPECIES[Creature.Species.GOBLIN]))
	assert_eq(
		Creature.HEAVY_ENERGY_SHARE,
		1.0,
		"slower to read, same damage: difficulty is the owner's call"
	)


func test_the_rhythm_between_blows_varies_within_thirty_percent() -> void:
	var boar: Creature = _spawn(Creature.Species.BOAR, Vector3(40.0, 0.0, 0.0))
	var base: float = CreatureStats.COOLDOWN_BY_SPECIES[Creature.Species.BOAR]
	var gaps: Array[float] = []

	for blow in 30:
		boar._strike()
		gaps.append(boar._cooldown)

	assert_gte(gaps.min(), base * (1.0 - Creature.COOLDOWN_SPREAD) - 0.001)
	assert_lte(gaps.max(), base * (1.0 + Creature.COOLDOWN_SPREAD) + 0.001)
	assert_gt(gaps.max() - gaps.min(), base * 0.2, "not the same beat every time")


## A12: the big slime slams with both fists, its own clip, not the light blow in slow motion.
func test_the_big_slime_has_its_own_heavy_blow() -> void:
	var brute: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3(8.0, 0.0, 0.0))
	var light: float = CreatureStats.WINDUP_BY_SPECIES[Creature.Species.SLIME_BRUTE]

	brute._body.wind_up(Creature.HEAVY_WINDUP, light / Creature.HEAVY_WINDUP)

	assert_eq(brute._body._animation_player.current_animation, String(CreatureBody.HEAVY_CLIP))


func test_the_plain_slime_never_fights_varied() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(8.0, 0.0, 0.0))
	var heavies: int = 0

	assert_false(slime.is_varied, "the beginner's creature fights as it always did")

	for blow in 40:
		slime._wind_up_blow()
		heavies += int(slime._is_heavy)

	assert_eq(heavies, 0)


func test_a_creature_that_is_not_varied_fights_as_it_always_did() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(8.0, 0.0, 0.0))
	var beats: Dictionary[Vector2, bool] = {}

	slime.is_varied = false
	await wait_physics_frames(3)

	assert_eq(slime.mood(), Creature.Mood.HUNT, "no pause between seeing and chasing")
	assert_true(slime._body.is_notice_shown(), "the ! still shows")

	for blow in 30:
		slime._wind_up_blow()
		slime._strike()
		beats[Vector2(slime._windup, slime._cooldown)] = true

	assert_eq(
		beats.keys(),
		[
			Vector2(
				CreatureStats.WINDUP_BY_SPECIES[Creature.Species.SLIME],
				CreatureStats.COOLDOWN_BY_SPECIES[Creature.Species.SLIME]
			)
		],
		"one blow, one beat: the fights the balance locks were set on"
	)


func test_between_blows_a_creature_side_steps_facing_the_player() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME_BRUTE, Vector3(2.0, 0.0, 0.0))
	var start: Vector3

	slime.alert()
	slime.rotation.y = atan2(-1.0, 0.0)
	slime._cooldown = 1.0
	start = slime.global_position
	_step(slime, 0.4)

	var moved: Vector3 = slime.global_position - start
	var to_prey: Vector3 = (_prey.global_position - slime.global_position).normalized()

	assert_gt(Vector2(moved.x, moved.z).length(), 0.1, "it moves while waiting")
	assert_lt(absf(moved.normalized().dot(to_prey)), 0.5, "sideways, not in or out")
	assert_gt(slime.global_basis.z.dot(to_prey), 0.8, "still looking at the player")


func test_no_creature_stands_inside_the_player(
	species: Creature.Species = use_parameters(Creature.Species.values())
) -> void:
	var creature: Creature = _spawn(species, Vector3(0.2, 0.0, 0.0))

	creature.alert()
	_step(creature, 3.0)

	assert_gte(
		_flat_distance(creature.global_position, _prey.global_position),
		CreatureShape.MIN_PREY_GAP - 0.01,
		"the body stays out of the player"
	)


func test_a_fire_blast_nearby_that_does_not_hurt_scares_whoever_was_strolling() -> void:
	var slime: Creature = _spawn(Creature.Species.SLIME, Vector3(40.0, 0.0, 0.0))
	var boar: Creature = _spawn(Creature.Species.BOAR, Vector3(40.0, 0.0, 6.0))
	var far_slime: Creature = _spawn(Creature.Species.SLIME, Vector3(80.0, 0.0, 0.0))
	var ball: Fireball = autofree(Fireball.new())
	var blast: Impact = Impact.new(Vector3(48.0, 0.0, 0.0), Vector3.DOWN, 3.0, 1600.0)

	await wait_physics_frames(2)
	assert_eq(slime.mood(), Creature.Mood.WANDER, "40 m away: it has not seen the player")

	for creature: Creature in [slime, boar, far_slime]:
		creature.take_world_impact(blast, ball)

	assert_eq(slime.mood(), Creature.Mood.NOTICE, "startled: it faces the player")
	assert_eq(boar.mood(), Creature.Mood.FLEE, "the boar runs")
	assert_eq(far_slime.mood(), Creature.Mood.WANDER, "too far to care")
	assert_eq(boar.vitals.share(Vitals.Pool.HEALTH), 1.0, "nobody was hurt")

	_step(boar, Creature.FLEE_SECONDS + 0.1)

	assert_eq(boar.mood(), Creature.Mood.GO_HOME, "and comes home, not back for a fight")


## A água no caminho de casa: parado na margem ele desistia de toda briga e sarava a cada golpe.
func test_a_wolf_that_cannot_get_home_settles_where_it_is_and_fights() -> void:
	var wolf: Creature = _spawn(Creature.Species.WOLF, Vector3.ZERO)

	wolf.home = Vector3(Creature.LEASH_DISTANCE + 20.0, 0.0, 0.0)
	wolf.is_water = func(x: float, _z: float) -> bool: return x > 1.0
	wolf._mood = Creature.Mood.GO_HOME
	_step(wolf, 2.0)
	assert_ne(wolf.mood(), Creature.Mood.GO_HOME)

	_prey.global_position = wolf.global_position + Vector3(-6.0, 0.0, 0.0)
	wolf.take_world_impact(_blow_at(wolf, 40.0), _prey)
	_step(wolf, 1.0)
	assert_eq(wolf.mood(), Creature.Mood.HUNT)
	assert_lt(wolf.vitals.share(Vitals.Pool.HEALTH), 1.0, "a ferida fica")


func _spawn(species: Creature.Species, spot: Vector3, size: float = 1.0) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = species
	creature.size = size
	creature.is_varied = true
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return FLAT_GROUND
	creature.position = spot
	creature.group = [creature]
	add_child_autofree(creature)

	return creature


func _step(creature: Creature, seconds: float) -> void:
	for tick in ceili(seconds * STEPS_PER_SECOND):
		creature._physics_process(1.0 / STEPS_PER_SECOND)


func _flat_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()


func _blow_at(creature: Creature, energy: float) -> Impact:
	var lift: float = CreatureStats.BODY_BY_SPECIES[creature.species].x
	var center: Vector3 = creature.global_position + Vector3.UP * lift

	return Impact.new(center, Vector3.FORWARD, 1.0, energy)
