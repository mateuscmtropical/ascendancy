extends CavePlaceCase
## A torre dos contrabandistas (mini_east) montada: o corpo do jogador sobe o fosso inteiro em volta
## do elevador, acha o cofre no meio da subida, chega ao salão do capitão e desce pela galeria. O
## capitão some na fumaça e reaparece, e joga barris.

## (x, z) na planta.
const UP_THE_SHAFT: Array[Vector2] = [
	Vector2(0, 8),
	Vector2(1.8, 18),
	Vector2(3.4, 22),
	Vector2(8.4, 30.6),
	Vector2(12, 38),
	Vector2(14, 43.6),
	Vector2(20, 44.4),
	Vector2(24, 49),
	Vector2(25.4, 55),
	Vector2(22.4, 61.8),
	Vector2(14, 65),
	Vector2(6.2, 62),
	Vector2(2.8, 54.0),
	Vector2(-4, 56.5),
	Vector2(-10.6, 61.6),
	Vector2(-13.8, 68),
	Vector2(-14, 80)
]
const TO_THE_CHEST: Array[Vector2] = [Vector2(16, 71), Vector2(21, 77), Vector2(24.6, 82)]
const BACK_DOWN: Array[Vector2] = [
	Vector2(-19, 60), Vector2(-25, 51), Vector2(-25, 40), Vector2(-20, 31.4), Vector2(-16.6, 29.4)
]


func before_all() -> void:
	build_place(&"mini_east")


func before_each() -> void:
	await add_hero(Vector2(0, 4))


func after_all() -> void:
	_cave.free()


func test_the_way_winds_up_the_shaft_to_the_captains_hall() -> void:
	assert_eq(walk(UP_THE_SHAFT), "")


func test_the_walk_leaves_no_crack_along_the_wall() -> void:
	check_no_crack(Vector2(6.2, 62.0), Vector2(1.2, 60.0), Vector2(2.8, 54.0))
	check_no_crack(Vector2(25.0, 57.0), Vector2(28.0, 59.0), Vector2(22.4, 61.8))


func test_the_strongroom_opens_off_the_walk() -> void:
	put(Vector2(14, 65))
	assert_eq(walk(TO_THE_CHEST), "")


func test_the_gallery_comes_back_down_only_from_above() -> void:
	put(Vector2(-6, 27))
	assert_ne(walk([Vector2(-16, 29)]), "", "the bars stop who comes from the stash")
	put(Vector2(-12, 61.6))
	assert_eq(walk(BACK_DOWN), "")
	await open_gate()
	put(Vector2(-16.4, 29.2))
	assert_eq(walk([Vector2(-11, 27.6), Vector2(-5, 27)]), "", "the short way is open now")
	_cave.gate.restore()


func test_chests_and_guards_stand_on_the_rock() -> void:
	check_standing()
	check_bands()


func test_he_wakes_to_the_hero() -> void:
	await check_waking()


func test_a_falling_net_breaks_him() -> void:
	await check_falling_load()


func test_he_vanishes_in_smoke_and_comes_back_whole() -> void:
	var fight: BossFight = station()
	var parts: Array[Node]

	put(_to_arena(8.0))
	await wait_seconds(Boss.RISE_SECONDS + 0.1)
	parts = fight.boss.find_children("*", "MeshInstance3D", true, false)
	fight.boss._start_move(&"smoke_step")
	await wait_seconds(0.9)
	assert_true(parts.any(_is_thin), "he is hard to see")
	await wait_seconds(1.0)
	assert_false(parts.any(_is_thin), "he shows himself before the blow")
	await leave(fight)


func test_his_powder_leaves_his_hand() -> void:
	var fight: BossFight = station()

	put(_to_arena(10.0))
	await wait_seconds(Boss.RISE_SECONDS + 0.1)
	fight.boss._start_move(&"powder_throw")
	await wait_seconds(1.2)
	assert_eq(fight.find_children("*", "PowderKeg", true, false).size(), 1)
	await leave(fight)


static func _is_thin(part: MeshInstance3D) -> bool:
	return part.transparency > 0.5
