extends CavePlaceCase
## A cisterna do Mire (boss_3) montada: o corpo do jogador desce do ralo ao salão pela parede do
## poço, acha a sala do barqueiro, volta pela galeria; e o chão importa: o baque dele só levanta
## onda dentro de uma poça.

## (x, z) na planta.
const TO_THE_CELLS: Array[Vector2] = [
	Vector2(1.6, -7), Vector2(0, 0), Vector2(0, 10), Vector2(3, 20), Vector2(3, 30), Vector2(5, 34)
]
const DOWN_THE_WELL: Array[Vector2] = [
	Vector2(8, 46),
	Vector2(9.4, 50),
	Vector2(13, 58),
	Vector2(9.6, 66.6),
	Vector2(14, 70.4),
	Vector2(18, 77),
	Vector2(18.2, 84),
	Vector2(14.4, 90),
	Vector2(8, 92.2),
	Vector2(2, 91)
]
const TO_THE_HALL: Array[Vector2] = [Vector2(1.6, 95), Vector2(0, 104), Vector2(0, 116)]
const TO_THE_FERRYMAN: Array[Vector2] = [
	Vector2(29, 87), Vector2(37, 90), Vector2(41, 95.4), Vector2(45, 94)
]
const BACK_UP: Array[Vector2] = [
	Vector2(-7, 83), Vector2(-22, 80), Vector2(-31, 67), Vector2(-29, 53), Vector2(-20.4, 44.8)
]


func before_all() -> void:
	build_place(&"boss_3")


func before_each() -> void:
	await add_hero(Vector2(0, 4))


func after_all() -> void:
	_cave.free()


func test_the_way_goes_down_the_well_to_the_hall() -> void:
	assert_eq(walk(TO_THE_CELLS.slice(1) + DOWN_THE_WELL + TO_THE_HALL), "")


func test_the_ferrymans_room_opens_off_the_walk() -> void:
	put(Vector2(18.2, 82))
	assert_eq(walk(TO_THE_FERRYMAN), "")


func test_the_gallery_comes_back_to_the_cells_only_from_inside() -> void:
	put(Vector2(-9, 44))
	assert_ne(walk([Vector2(-18, 44.4)]), "", "the bars stop who comes from the cells")
	put(Vector2(-2, 84))
	assert_eq(walk(BACK_UP), "")
	await open_gate()
	put(Vector2(-18, 44.6))
	assert_eq(walk([Vector2(-12, 44.2), Vector2(-7, 43)]), "", "the short way is open now")
	_cave.gate.restore()


func test_chests_and_guards_stand_on_the_rock() -> void:
	check_standing()
	check_bands()


func test_he_waits_as_a_puddle_and_wakes_to_the_hero() -> void:
	await check_waking()


func test_his_weight_raises_a_wave_only_in_a_pool() -> void:
	var fight: BossFight = station()
	var pool: Array = _cave.constants()["CAVE"]["pools"][5]
	var dry: Vector3 = Vector3(0.0, -19.0, 128.0)

	put(_to_arena(12.0))
	await wait_seconds(Boss.RISE_SECONDS + 0.2)
	assert_true(BossHazards.is_in_pool(pool[0]))
	assert_false(BossHazards.is_in_pool(dry))
	assert_eq(await _waves_of_a_hammer(fight, dry), 0, "on dry ground he only lands")
	assert_eq(await _waves_of_a_hammer(fight, pool[0]), 1, "in the water it spreads")
	await leave(fight)


func test_a_wave_takes_who_stands_and_spares_who_jumps() -> void:
	var fight: BossFight = station()
	var vitals: Vitals = (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals
	var spot: Vector3

	put(_to_arena(6.0))
	spot = _hero.global_position + Vector3(4.0, 0.0, 0.0)
	_hero.global_position.y += 1.4
	vitals.refill()
	WaveRing.spread(fight, spot, fight.boss, _hero)
	await wait_seconds(0.6)
	assert_eq(vitals.share(Vitals.Pool.HEALTH), 1.0, "it passed under him")
	put(_to_arena(6.0))
	WaveRing.spread(fight, spot, fight.boss, _hero)
	await wait_seconds(0.6)
	assert_lt(vitals.share(Vitals.Pool.HEALTH), 1.0, "it took him")
	await leave(fight)


func _waves_of_a_hammer(fight: BossFight, spot: Vector3) -> int:
	var boss: Boss = fight.boss
	var waves: Array[Node]

	boss.global_position = Vector3(spot.x, -19.0, spot.z)
	boss._start_move(&"bog_hammer")

	for frame in 100:
		await wait_physics_frames(1)
		waves = fight.find_children("*", "WaveRing", true, false)

		if boss.move_seconds() < 1.1:
			boss.global_position = Vector3(spot.x, -19.0, spot.z)

		if not waves.is_empty():
			break

	waves.map(func(one: Node) -> void: one.free())

	return waves.size()
