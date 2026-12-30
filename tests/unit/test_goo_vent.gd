extends CavePlaceCase
## Os ralos do Mire (GooVent): avisam, jorram, e deixam passar quem conta o tempo ou fica fora.

const CORRIDOR: Vector2 = Vector2(1.4, 97.0)

var _vent: GooVent


func before_all() -> void:
	build_place(&"boss_3")


func before_each() -> void:
	await add_hero(CORRIDOR + Vector2(-2.6, 0.0))

	for one in _cave.wares:
		one.prey = null

		if Vector2(one.position.x, one.position.z).distance_to(CORRIDOR) < 0.5:
			_vent = one

	_vent._clock = GooVent.REST_SECONDS - 0.05
	_vent.prey = _hero


func after_all() -> void:
	_cave.free()


func test_every_vent_is_on_the_floor_and_can_be_passed_by() -> void:
	assert_eq(_cave.wares.size(), 8)

	for one in _cave.wares:
		var spot: Vector3 = one.global_position
		var sides: Array = [-1.0, 1.0].filter(
			func(side: float) -> bool:
				return not is_nan(_cave._ground_at(spot.x + side * (GooVent.RADIUS + 0.6), spot.z))
		)

		assert_almost_eq(spot.y, _cave._ground_at(spot.x, spot.z), 0.2)
		assert_gt(sides.size(), 0, str(spot))


func test_it_warns_then_hurts_who_stands_on_it_once() -> void:
	var combat: PlayerCombat = _hero.get_node("PlayerCombat")
	var full: float = combat.vitals.value(Vitals.Pool.HEALTH)
	var hurt: float

	put(CORRIDOR)
	await wait_seconds(GooVent.BUBBLE_SECONDS - 0.2)
	assert_eq(combat.vitals.value(Vitals.Pool.HEALTH), full, "only the warning so far")
	assert_true(_vent._glob.visible)
	await wait_seconds(0.5)
	hurt = combat.vitals.value(Vitals.Pool.HEALTH)
	assert_lt(hurt, full)
	assert_gt(hurt, full * 0.6)
	assert_true(_vent._jet.visible)
	await wait_seconds(0.5)
	assert_almost_eq(combat.vitals.value(Vitals.Pool.HEALTH), hurt, 1.0, "once a jet")


func test_beside_it_or_between_jets_nobody_is_hurt() -> void:
	var combat: PlayerCombat = _hero.get_node("PlayerCombat")
	var full: float = combat.vitals.value(Vitals.Pool.HEALTH)

	await wait_seconds(GooVent.BUBBLE_SECONDS + GooVent.JET_SECONDS + 0.2)
	put(CORRIDOR)
	await wait_seconds(GooVent.REST_SECONDS - 0.6)
	assert_eq(combat.vitals.value(Vitals.Pool.HEALTH), full)
