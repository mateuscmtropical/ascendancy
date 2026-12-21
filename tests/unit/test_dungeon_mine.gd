extends DungeonWalk
## A mina abandonada do mini chefe mini_south, montada: o corpo do jogador de verdade anda do
## pátio à arena pelos dois caminhos, o elevador só se solta de cima e depois leva de baixo, e o
## baú fica fora do caminho.

const YARD: Vector3 = Vector3(0, 0, -50)
const TO_THE_WORKSHOP: Array[Vector3] = [Vector3(0, 0, -36), Vector3(0, 0, -14)]
const WEST_PATH: Array[Vector3] = [
	Vector3(-4, 0, -9),
	Vector3(-17, 0, -9),
	Vector3(-17, 6, 7),
	Vector3(-10, 8, 4),
	Vector3(-3.5, 8, 2.5),
]
const EAST_PATH: Array[Vector3] = [
	Vector3(4, 0, -9),
	Vector3(16, 0, -8),
	Vector3(19, 5, 4),
	Vector3(10, 8, 4),
	Vector3(3.5, 8, 2.5),
]
const INTO_THE_ARENA: Array[Vector3] = [Vector3(0, 8, 4.5), Vector3(0, 8, 9), Vector3(0, 8, 19)]
const TO_THE_CHEST: Array[Vector3] = [
	Vector3(-4, 0, -9),
	Vector3(-17, 0, -9),
	Vector3(-17, 3, -1),
	Vector3(-24, 3, -2),
	Vector3(-26.6, 3, -2),
]
const INTO_THE_CAGE: Array[Vector3] = [Vector3(0, 0, -5), Vector3(0, 0, -0.4)]


func before_all() -> void:
	build(&"mini_south")


func before_each() -> void:
	await bring_hero(YARD)


func after_all() -> void:
	tear_down()


func test_the_west_rail_reaches_the_arena() -> void:
	assert_eq(walk(TO_THE_WORKSHOP + WEST_PATH + INTO_THE_ARENA), "")


func test_the_east_gallery_reaches_the_arena() -> void:
	assert_eq(walk(TO_THE_WORKSHOP + EAST_PATH + INTO_THE_ARENA), "")


func test_the_chest_waits_in_the_ore_alley_and_opens_once() -> void:
	watch_signals(_dungeon.chest)

	assert_eq(walk(TO_THE_WORKSHOP + TO_THE_CHEST), "")
	await wait_physics_frames(3)
	assert_true(_dungeon.chest.switch.is_in_reach(), "the hero reaches the chest")

	_dungeon.chest.switch.use()
	_dungeon.chest.switch.use()

	assert_signal_emit_count(_dungeon.chest, "opened", 1)


func test_the_lift_is_released_only_from_above_and_then_carries_from_below() -> void:
	var lift: DungeonLift = _dungeon.lift

	assert_eq(walk(TO_THE_WORKSHOP + INTO_THE_CAGE), "", "the shaft's foot is open")
	assert_ne(walk([Vector3(0, 8, 3.5)]), "", "but nobody climbs the shaft")
	await stand(1.5)
	assert_almost_eq(lift.height(), AbandonedMinePlan.TOP, 0.05, "the cage stays braked above")
	assert_false(lift.lever.is_in_reach(), "the brake is out of reach from below")

	_hero.global_position = lift.lever.global_position + Vector3(0.0, 0.3, 1.0)
	await wait_physics_frames(3)
	assert_true(lift.lever.is_in_reach(), "and within reach from the upper landing")

	lift.lever.use()
	await wait_seconds(DungeonLift.BOARD_SECONDS + DungeonLift.TRAVEL_SECONDS + 0.5)
	assert_almost_eq(lift.height(), 0.0, 0.05, "released, the cage goes down")

	_hero.global_position = _dungeon.to_global(YARD) + Vector3.UP * 0.2
	assert_eq(walk(TO_THE_WORKSHOP + INTO_THE_CAGE), "")
	await stand(DungeonLift.BOARD_SECONDS + DungeonLift.TRAVEL_SECONDS + 0.6)
	assert_almost_eq(
		_hero.global_position.y, _dungeon.global_position.y + AbandonedMinePlan.TOP, 0.3
	)
	assert_eq(walk(INTO_THE_ARENA), "", "the short way is open now")


func test_the_arena_tells_when_the_hero_comes_in() -> void:
	watch_signals(_dungeon)
	_hero.global_position = _dungeon.arena_center() + Vector3.UP * 0.2
	await wait_physics_frames(3)
	assert_signal_emitted(_dungeon, "arena_entered")


func test_the_foreman_waits_on_the_arena_floor() -> void:
	await check_boss_station()


func test_the_goblins_stand_in_their_posts() -> void:
	check_guards(3)


func test_every_surface_has_a_game_material() -> void:
	check_materials(AbandonedMinePlan.KITS)
