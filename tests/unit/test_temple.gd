extends CavePlaceCase
## O templo afogado (mini_island) montado: o corpo do jogador desce a escada, passa pela sala das
## colunas e pela câmara do sino, chega ao santuário, acha as oferendas e volta pela galeria. A água
## do guardião puxa quem está longe.

## (x, z) na planta.
const TO_THE_SANCTUM: Array[Vector2] = [
	Vector2(0, 6),
	Vector2(0, 14),
	Vector2(0, 24),
	Vector2(0, 33),
	Vector2(0.4, 41),
	Vector2(8, 44.6),
	Vector2(13, 43.8),
	Vector2(20, 48),
	Vector2(24.2, 57),
	Vector2(21.6, 67),
	Vector2(14, 72.6),
	Vector2(12.6, 77),
	Vector2(9, 78),
	Vector2(3, 82),
	Vector2(0, 87),
	Vector2(0, 100)
]
const TO_THE_CHEST: Array[Vector2] = [
	Vector2(-6.6, 42.6), Vector2(-12, 42), Vector2(-20, 44.4), Vector2(-26, 45.4)
]
const BACK_UP: Array[Vector2] = [
	Vector2(-10, 83), Vector2(-19, 75), Vector2(-22, 64), Vector2(-17.6, 55)
]


func before_all() -> void:
	build_place(&"mini_island")


func before_each() -> void:
	await add_hero(Vector2(0, 4))


func after_all() -> void:
	_cave.free()


func test_the_way_goes_down_to_the_sanctum() -> void:
	assert_eq(walk(TO_THE_SANCTUM), "")


func test_the_offerings_are_off_the_hall_of_columns() -> void:
	put(Vector2(-2, 41))
	assert_eq(walk(TO_THE_CHEST), "")


func test_the_gallery_comes_back_only_from_inside() -> void:
	put(Vector2(-9, 48))
	assert_ne(walk([Vector2(-17, 54)]), "", "the bars stop who comes from the columns")
	put(Vector2(-2, 85))
	assert_eq(walk(BACK_UP), "")
	await open_gate()
	put(Vector2(-17, 54))
	assert_eq(walk([Vector2(-9, 48)]), "", "the short way is open now")
	_cave.gate.restore()


func test_chests_and_guards_stand_on_the_rock() -> void:
	check_standing()
	check_bands()


func test_he_wakes_to_the_hero() -> void:
	await check_waking()


func test_a_cracked_column_breaks_him() -> void:
	await check_falling_load()


func test_the_riptide_draws_who_stands_far() -> void:
	var fight: BossFight = station()
	var before: float

	put(_to_arena(9.0))
	await wait_seconds(Boss.RISE_SECONDS + 0.1)
	fight.boss._start_move(&"riptide")
	await wait_seconds(0.4)
	before = _hero.global_position.distance_to(fight.boss.global_position)
	await wait_seconds(1.2)
	assert_lt(_hero.global_position.distance_to(fight.boss.global_position), before - 2.0)
	await leave(fight)
