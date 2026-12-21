extends DungeonWalk
## O covil dos lobos do mini chefe mini_north, montado: o corpo do jogador de verdade anda da fenda
## à furna pelos dois caminhos, as toras do atalho só se empurram de dentro e viram rampa, e o baú
## fica no nicho fora do caminho.

const MOUTH: Vector3 = Vector3(-60, 0, 9)
const UP_THE_SLOT: Array[Vector3] = [
	Vector3(-50, 0, 8),
	Vector3(-40, 0, 5),
	Vector3(-31, 0, 9),
	Vector3(-22, 0, 6),
	Vector3(-15, 0, 3),
	Vector3(-10, 0, 1),
]
const OSSUARY_PATH: Array[Vector3] = [
	Vector3(-10, 0, -4),
	Vector3(-8, 0.4, -12),
	Vector3(-4, 0.6, -17),
	Vector3(0, 0.6, -15),
	Vector3(6, 0.6, -10),
	Vector3(9.5, 0.8, -8),
	Vector3(14, 0.8, -4),
]
const ICE_LEDGE_PATH: Array[Vector3] = [
	Vector3(-9, 0, 7),
	Vector3(-5, 1.2, 12),
	Vector3(2, 3, 15),
	Vector3(9, 3, 14),
	Vector3(13, 0.8, 12),
	Vector3(14.5, 0.8, 10.5),
]
const INTO_THE_PIT: Array[Vector3] = [Vector3(20, 0.8, 0)]
const TO_THE_CHEST: Array[Vector3] = [
	Vector3(-9, 0, 7),
	Vector3(-5, 1.2, 12),
	Vector3(2, 3, 15),
	Vector3(1.5, 3.2, 19.5),
	Vector3(0.5, 3.2, 20.6),
]
const UP_THE_LEDGE: Array[Vector3] = [
	Vector3(-8, 0, 1.5), Vector3(-5.5, 0.6, 1.5), Vector3(-2, 1.8, 1.65), Vector3(4, 1.4, 2)
]
const BACK_FROM_THE_PIT: Array[Vector3] = [
	Vector3(9, 0.8, 2), Vector3(-1, 1.8, 2), Vector3(-6.5, 0, 1.5)
]


func before_all() -> void:
	build(&"mini_north")


func before_each() -> void:
	await bring_hero(MOUTH)


func after_all() -> void:
	tear_down()


func test_the_ossuary_path_reaches_the_pit() -> void:
	assert_eq(walk(UP_THE_SLOT + OSSUARY_PATH + INTO_THE_PIT), "")


func test_the_ice_ledge_path_reaches_the_pit() -> void:
	assert_eq(walk(UP_THE_SLOT + ICE_LEDGE_PATH + INTO_THE_PIT), "")


func test_the_chest_waits_in_the_niche_and_opens_once() -> void:
	watch_signals(_dungeon.chest)

	assert_eq(walk(UP_THE_SLOT + TO_THE_CHEST), "")
	await wait_physics_frames(3)
	assert_true(_dungeon.chest.switch.is_in_reach(), "the hero reaches the chest")

	_dungeon.chest.switch.use()
	_dungeon.chest.switch.use()

	assert_signal_emit_count(_dungeon.chest, "opened", 1)


func test_the_logs_are_pushed_only_from_inside_and_become_a_ramp() -> void:
	var gate: DungeonGate = _dungeon.gate

	assert_ne(walk(UP_THE_SLOT + UP_THE_LEDGE), "", "nobody climbs the ledge from the fork")
	await wait_physics_frames(3)
	assert_false(gate.lever.is_in_reach(), "the logs are out of reach from below")

	_hero.global_position = _dungeon.to_global(Vector3(20, 0.8, 0)) + Vector3.UP * 0.2
	assert_ne(walk(BACK_FROM_THE_PIT), "", "the standing logs close the ledge")
	await wait_physics_frames(3)
	assert_true(gate.lever.is_in_reach(), "and the hero behind them reaches them")

	gate.lever.use()
	await wait_seconds(DungeonGate.LEVER_SWING + DungeonGate.RISE_SECONDS + 0.3)
	assert_almost_eq(gate.lift(), WolfDenPlan.GATE_RISE, 0.05)

	_hero.global_position = _dungeon.to_global(MOUTH) + Vector3.UP * 0.2
	assert_eq(walk(UP_THE_SLOT + UP_THE_LEDGE + INTO_THE_PIT), "", "the short way is open now")


func test_the_pit_tells_when_the_hero_comes_in() -> void:
	watch_signals(_dungeon)
	_hero.global_position = _dungeon.arena_center() + Vector3.UP * 0.2
	await wait_physics_frames(3)
	assert_signal_emitted(_dungeon, "arena_entered")


func test_the_alpha_waits_on_the_pit_floor() -> void:
	await check_boss_station()


func test_the_wolves_stand_in_their_posts() -> void:
	check_guards(3)


func test_every_surface_has_a_game_material() -> void:
	check_materials(WolfDenPlan.KITS)
