extends CavePlaceCase
## A mina dos goblins (mini_south) montada: o corpo do jogador anda do terreiro ao salão da lasca, o
## atalho só abre por dentro, os baús são alcançáveis, bicho e chefe ficam no chão da caverna, e as
## armas do lugar (barril e pilha de pedra) ferem quem devem.

## (x, z) na planta.
const TO_THE_HALL: Array[Vector2] = [
	Vector2(1.6, -6),
	Vector2(1.6, 2),
	Vector2(1.4, 10),
	Vector2(-1, 20),
	Vector2(-3, 28),
	Vector2(1, 35)
]
const DOWN_THE_RAMP: Array[Vector2] = [
	Vector2(8, 39.6),
	Vector2(13, 42),
	Vector2(17, 50),
	Vector2(15.4, 57),
	Vector2(15.4, 61),
	Vector2(19, 68.5),
	Vector2(20.6, 77),
	Vector2(16.6, 86.4),
	Vector2(9, 91),
	Vector2(0, 93),
]
const TO_THE_ARENA: Array[Vector2] = [Vector2(0, 100), Vector2(0, 108), Vector2(0, 116)]
const TO_THE_BALCONY: Array[Vector2] = [Vector2(-5.6, 39), Vector2(-7.6, 44), Vector2(-7.4, 57)]
const TO_THE_SIDE_CHEST: Array[Vector2] = [
	Vector2(20.6, 76.6), Vector2(29, 79.4), Vector2(36, 82), Vector2(39.8, 84.6)
]
const BACK_UP: Array[Vector2] = [
	Vector2(-14, 80),
	Vector2(-23, 77.6),
	Vector2(-29.6, 73.2),
	Vector2(-34, 62),
	Vector2(-32, 49),
	Vector2(-24, 40.6)
]


func before_all() -> void:
	build_place(&"mini_south")


func before_each() -> void:
	await add_hero(Vector2(0, 4))


func after_all() -> void:
	_cave.free()


func test_the_way_goes_from_the_mouth_to_the_hall_of_the_sliver() -> void:
	assert_eq(walk(TO_THE_HALL.slice(1) + DOWN_THE_RAMP + TO_THE_ARENA), "")


func test_the_balcony_and_the_side_dig_can_be_reached() -> void:
	put(Vector2(-3, 30))
	assert_eq(walk(TO_THE_BALCONY), "")
	put(DOWN_THE_RAMP[6])
	assert_eq(walk(TO_THE_SIDE_CHEST), "")


func test_the_gallery_comes_back_to_the_weigh_hall_only_from_inside() -> void:
	var gate: DungeonGate = _cave.gate

	put(Vector2(-10, 37))
	assert_ne(walk([Vector2(-20, 38.6)]), "", "the bars stop who comes from the hall")
	put(Vector2(0, 88))
	assert_eq(walk(BACK_UP), "")
	await open_gate()
	put(Vector2(-22, 39.4))
	assert_eq(walk([Vector2(-18, 37.4), Vector2(-10, 37)]), "", "the short way is open now")
	gate.restore()


func test_chests_and_guards_stand_on_the_rock() -> void:
	check_standing()
	check_bands()


func test_the_foreman_waits_digging_and_wakes_to_the_hero() -> void:
	await check_waking()


func test_the_stacked_rocks_break_the_foreman_and_come_back() -> void:
	await check_falling_load()


func test_a_keg_struck_back_bursts_on_the_foreman() -> void:
	var fight: BossFight = station()
	var keg: PowderKeg = PowderKeg.make(DungeonKit.of(BossHazards.KIT), true)
	var before: float

	put(Vector2(0, 112))
	await wait_seconds(Boss.RISE_SECONDS + 0.3)
	before = fight.boss.vitals.value(Vitals.Pool.HEALTH)
	_cave.add_child(keg)
	keg.global_position = _hero.global_position + Vector3(0.0, 0.0, 1.0)
	keg.light()
	Destruction.strike(
		Impact.new(keg.global_position + Vector3.UP * 0.6, Vector3.BACK, 1.0, 40.0), _hero
	)
	assert_eq(keg.state, PowderKeg.State.FLYING)
	await wait_seconds(PowderKeg.RETURN_SECONDS + 0.3)
	assert_lt(fight.boss.vitals.value(Vitals.Pool.HEALTH), before)
	await leave(fight)


func test_every_piece_of_the_mine_has_a_game_material() -> void:
	var kit: DungeonKit = DungeonKit.of(BossHazards.KIT)

	for piece: Array in MinePlan.pieces():
		assert_false(is_nan(piece[1].y), "%s has a height" % piece[0])

	for piece: String in ["headframe", "chain_sliver", "keg", "cradle", "falling_rock"]:
		var mesh: Mesh = kit.mesh_of(piece)

		for surface in mesh.get_surface_count():
			var look: Material = mesh.surface_get_material(surface)

			assert_true(look is ShaderMaterial or look.albedo_color != Color.MAGENTA, piece)
