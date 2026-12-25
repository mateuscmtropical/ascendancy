extends CavePlaceCase
## O aqueduto quebrado (mini_southwest) montado: o corpo do jogador passa pelo pomar, pelas
## comportas e chega ao tanque; acha o baú e volta pelo ladrão. O javali corre reto o bastante para
## derrubar um pilar em cima de si.

## (x, z) na planta.
const TO_THE_TANK: Array[Vector2] = [
	Vector2(0, 8),
	Vector2(-1.6, 18),
	Vector2(1.6, 25.6),
	Vector2(9, 27.4),
	Vector2(18, 24.6),
	Vector2(27, 26.6),
	Vector2(31.6, 30),
	Vector2(31, 36),
	Vector2(26, 41.8),
	Vector2(17, 43.6),
	Vector2(11.4, 47),
	Vector2(10, 55)
]
const TO_THE_CHEST: Array[Vector2] = [
	Vector2(-6.4, 30), Vector2(-12, 30), Vector2(-17, 34), Vector2(-21, 38)
]
const BACK_UP: Array[Vector2] = [
	Vector2(-4.6, 62.6), Vector2(-12, 59), Vector2(-14.2, 50), Vector2(-12.8, 47)
]


func before_all() -> void:
	build_place(&"mini_southwest")


func before_each() -> void:
	await add_hero(Vector2(0, 4))


func after_all() -> void:
	_cave.free()


func test_the_way_goes_through_the_orchard_to_the_tank() -> void:
	assert_eq(walk(TO_THE_TANK), "")


func test_the_wardens_room_opens_off_the_orchard() -> void:
	put(Vector2(-2, 28))
	assert_eq(walk(TO_THE_CHEST), "")


func test_the_overflow_comes_back_only_from_inside() -> void:
	put(Vector2(-6.4, 36))
	assert_ne(
		walk([Vector2(-9.4, 41.6), Vector2(-13, 47)]), "", "the bars stop who comes from there"
	)
	put(Vector2(2, 63))
	assert_eq(walk(BACK_UP), "")
	await open_gate()
	put(Vector2(-12.6, 46.6))
	assert_eq(walk([Vector2(-9.4, 41.6), Vector2(-6, 35)]), "", "the short way is open now")
	_cave.gate.restore()


func test_chests_and_guards_stand_on_the_rock() -> void:
	check_standing()
	check_bands()


func test_he_sleeps_and_wakes_to_the_hero() -> void:
	await check_waking()


func test_a_falling_pier_breaks_him() -> void:
	await check_falling_load()


## O herói entre ele e o pilar, parado: a corrida acaba ao pé dele.
func test_his_charge_brings_a_pier_down() -> void:
	var fight: BossFight = station()
	var pile: FallingLoad = _cave.find_children("*", "FallingLoad", true, false)[0]
	var way: Vector3

	put(_to_arena(8.0))
	await wait_seconds(Boss.RISE_SECONDS + 0.1)
	way = ((pile.global_position - _cave.arena_center()) * Vector3(1, 0, 1)).normalized()
	_hero.global_position = pile.global_position - way * 1.6 + Vector3.UP * 0.2
	fight.boss._start_move(&"long_charge")
	await wait_seconds(1.75)
	assert_false(pile.is_standing(), "he ran into it")
	await leave(fight)
