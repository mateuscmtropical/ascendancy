extends CavePlaceCase
## O gelo do teto da toca (HangingIce): range e cai em quem passa embaixo, lobo ou herói, e um golpe
## de longe o derruba.

const PIT_ICE: Vector2 = Vector2(-3.0, -80.0)
const AWAY: Vector2 = Vector2(-3.0, -88.0)

var _ice: HangingIce


func before_all() -> void:
	build_place(&"mini_north")


func before_each() -> void:
	await add_hero(AWAY)

	for one in _cave.ice:
		one.prey = null
		one.restore()

		if Vector2(one.position.x, one.position.z).distance_to(PIT_ICE) < 0.5:
			_ice = one

	_ice.prey = _hero


func after_all() -> void:
	_cave.free()


func test_only_the_high_ones_on_the_way_are_loose() -> void:
	assert_between(_cave.ice.size(), 4, 8)

	for one in _cave.ice:
		assert_gt(one._drop, 5.0)
		assert_gt(one.global_position.distance_to(_cave.arena_center()), 15.5)


func test_it_warns_before_it_falls_and_grows_back() -> void:
	var combat: PlayerCombat = _hero.get_node("PlayerCombat")
	var full: float = combat.vitals.value(Vitals.Pool.HEALTH)

	put(PIT_ICE)
	await wait_seconds(0.3)
	assert_eq(_ice.state, HangingIce.State.CREAKING)
	assert_eq(combat.vitals.value(Vitals.Pool.HEALTH), full)
	# Dá tempo de sair.
	put(AWAY)
	await wait_for_signal(_ice.fallen, 3.0)
	assert_eq(combat.vitals.value(Vitals.Pool.HEALTH), full)
	assert_false(_ice._ice.visible)

	_ice._clock = HangingIce.REGROW_SECONDS
	put(Vector2(-1.0, -98.0))
	await wait_seconds(0.2)
	assert_eq(_ice.state, HangingIce.State.HANGING)


func test_who_stays_under_it_is_hurt() -> void:
	var combat: PlayerCombat = _hero.get_node("PlayerCombat")
	var full: float = combat.vitals.value(Vitals.Pool.HEALTH)

	put(PIT_ICE)
	await wait_for_signal(_ice.fallen, 3.0)
	assert_lt(combat.vitals.value(Vitals.Pool.HEALTH), full)
	assert_gt(combat.vitals.value(Vitals.Pool.HEALTH), full * 0.5)


func test_a_far_blow_drops_it_on_a_wolf() -> void:
	var wolf: Creature = Creature.new()
	var full: float

	wolf.species = Creature.Species.WOLF
	wolf.ground = _cave._ground_at
	add_child_autofree(wolf)
	wolf.global_position = _ice._spot()
	wolf.home = wolf.global_position
	full = wolf.vitals.value(Vitals.Pool.HEALTH)
	Destruction.strike(
		Impact.new(_ice.global_position + Vector3.DOWN, Vector3.FORWARD, 0.8, 20.0), _hero
	)
	await wait_for_signal(_ice.fallen, 3.0)
	assert_lt(wolf.vitals.value(Vitals.Pool.HEALTH), full)
