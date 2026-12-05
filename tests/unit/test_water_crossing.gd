extends GutTest
## Quem cruza o nível da água de cima para baixo gera UMA batida (WaterCrossing).

const LEVEL: float = 5.0
const BODY: int = 42

var _crossing: WaterCrossing


func before_each() -> void:
	_crossing = WaterCrossing.new()


func test_falling_into_the_water_hits_once() -> void:
	var hits: int = 0

	for height in [7.0, 6.0, 5.5, 4.7, 4.0, 3.0, 2.0]:
		hits += int(_crossing.update(BODY, height, LEVEL))

	assert_eq(hits, 1, "uma batida só por travessia")


func test_bobbing_on_the_surface_does_not_repeat_the_hit() -> void:
	var hits: int = 0

	_crossing.update(BODY, 7.0, LEVEL)

	for index in 40:
		var bob: float = LEVEL + sin(index * 1.3) * WaterCrossing.HYSTERESIS * 0.8

		hits += int(_crossing.update(BODY, bob, LEVEL))

	assert_eq(hits, 0, "balançar dentro da folga não é entrar nem sair")


func test_leaving_and_coming_back_hits_again() -> void:
	var hits: int = 0

	for height in [7.0, 3.0, 8.0, 3.0]:
		hits += int(_crossing.update(BODY, height, LEVEL))

	assert_eq(hits, 2, "cada entrada conta")


func test_first_sight_below_the_water_is_not_an_entry() -> void:
	assert_false(_crossing.update(BODY, 1.0, LEVEL))
	assert_true(_crossing.is_body_under(BODY))


func test_dry_land_counts_as_above() -> void:
	var hits: int = 0

	for step in [[7.0, WildsRivers.NO_WATER], [4.0, LEVEL], [4.0, LEVEL]]:
		hits += int(_crossing.update(BODY, step[0], step[1]))

	assert_eq(hits, 1)
	assert_false(_crossing.update(BODY, 9.0, WildsRivers.NO_WATER))
	assert_false(_crossing.is_body_under(BODY))


func test_forget_except_drops_bodies_that_are_gone() -> void:
	_crossing.update(1, 0.0, LEVEL)
	_crossing.update(2, 0.0, LEVEL)
	_crossing.forget_except({2: true})

	assert_eq(_crossing.tracked_count(), 1)
