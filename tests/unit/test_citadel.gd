extends CavePlaceCase
## A cidade do rei goblin (floor_boss) montada: o corpo do jogador desce da sacada à cidade, sobe ao
## salão, acha a despensa e volta pela galeria; o rei espera no trono, salta para o meio, e o cutelo
## dele vai, volta e deixa a mão dele vazia.

## (x, z) na planta.
const DOWN_TO_THE_TOWN: Array[Vector2] = [
	Vector2(0, -6),
	Vector2(0, 0),
	Vector2(0, 10),
	Vector2(2, 20),
	Vector2(2.6, 26.6),
	Vector2(-6, 28.6),
	Vector2(-13, 35.6),
	Vector2(-15.4, 45),
	Vector2(-12.4, 53),
	Vector2(-10.6, 56)
]
const UP_TO_THE_HALL: Array[Vector2] = [
	Vector2(-3, 53),
	Vector2(6, 52),
	Vector2(12.6, 46.6),
	Vector2(13.4, 41.6),
	Vector2(19, 37.4),
	Vector2(25, 40.4),
	Vector2(27, 47),
	Vector2(24.8, 54.6),
	Vector2(18, 61.4),
	Vector2(11, 65),
	Vector2(13, 71),
	Vector2(16, 79),
	Vector2(17, 86)
]
const TO_THE_LARDER: Array[Vector2] = [
	Vector2(-5, 63), Vector2(-10, 74), Vector2(-18, 81), Vector2(-24, 85.4)
]
const BACK_UP: Array[Vector2] = [
	Vector2(30, 55.2),
	Vector2(35, 52),
	Vector2(38, 38),
	Vector2(32, 23),
	Vector2(19, 14.4),
	Vector2(14.6, 13.6)
]
const THRONE: Vector3 = Vector3(18.0, 0.0, 110.0)


func before_all() -> void:
	build_place(&"floor_boss")


func before_each() -> void:
	await add_hero(Vector2(0, 4))


func after_all() -> void:
	_cave.free()


func test_the_way_goes_down_to_the_town_and_up_to_the_throne() -> void:
	assert_eq(walk(DOWN_TO_THE_TOWN.slice(2) + UP_TO_THE_HALL), "")


func test_the_larder_opens_off_the_town() -> void:
	put(Vector2(-9, 57))
	assert_eq(walk(TO_THE_LARDER), "")


func test_the_gallery_comes_back_to_the_way_in_only_from_inside() -> void:
	put(Vector2(4, 12))
	assert_ne(walk([Vector2(14, 13.4)]), "", "the bars stop who comes from the door")
	put(Vector2(25, 54.6))
	assert_eq(walk(BACK_UP), "")
	await open_gate()
	put(Vector2(14, 13.6))
	assert_eq(walk([Vector2(8, 12.6), Vector2(3, 11.6)]), "", "the short way is open now")
	_cave.gate.restore()


func test_chests_and_guards_stand_on_the_rock() -> void:
	check_standing()
	check_bands()


func test_he_wakes_to_the_hero() -> void:
	await check_waking()


func test_the_idols_of_himself_break_him() -> void:
	await check_falling_load()


## Sentado longe do lugar onde o corpo dele luta, já no meio do salão quando a luta começa.
func test_he_leaps_from_the_throne_to_the_middle() -> void:
	var fight: BossFight = station()

	await wait_seconds(0.6)
	assert_lt(_flat_away(_hips_of(fight.boss), THRONE), 1.6, "on his throne")
	put(_to_arena(12.0))
	await wait_seconds(Boss.RISE_SECONDS + 0.1)
	assert_lt(_flat_away(_hips_of(fight.boss), fight.boss.global_position), 1.2)
	await leave(fight)


func test_the_cleaver_goes_out_comes_back_and_leaves_his_hand_empty() -> void:
	var fight: BossFight = station()
	var vitals: Vitals = (_hero.get_node(^"PlayerCombat") as PlayerCombat).vitals
	var blade: HurledBlade
	var after_out: float

	put(_to_arena(8.0))
	await wait_seconds(Boss.RISE_SECONDS + 0.1)
	vitals.refill()
	assert_not_null(HurledBlade.piece_of(fight.boss))
	blade = HurledBlade.hurl(fight, fight.boss, _hero.global_position, Vector4(0, 0.7, 0.7, 20.0))
	assert_null(HurledBlade.piece_of(fight.boss), "his hand is empty")
	assert_null(HurledBlade.hurl(fight, fight.boss, _hero.global_position, Vector4.ONE))
	await wait_seconds(0.7)
	after_out = vitals.share(Vitals.Pool.HEALTH)
	assert_lt(after_out, 1.0, "it cut on the way out")
	await wait_seconds(0.8)
	assert_false(is_instance_valid(blade))
	assert_not_null(HurledBlade.piece_of(fight.boss), "he caught it")
	await leave(fight)


## A soltura da âncora: é o registro da vitória que acorda a ilha do Grande Lago (LakeSleeper).
func test_his_fall_looses_the_anchor_and_the_floor_knows_it() -> void:
	var fight: BossFight = station()
	var anchor: KingAnchor = _cave.anchor

	assert_false(anchor.is_loose)
	put(_to_arena(8.0))
	await wait_seconds(Boss.RISE_SECONDS + 0.1)
	_fell(fight.boss)
	await wait_physics_frames(2)
	assert_true(anchor.is_loose, "a corrente a arranca")
	assert_true(BossLedger.is_defeated(LakeSleeper.JAILER), "a ilha escuta isto")
	fight.restore()
	assert_false(anchor.is_loose, "restaurar mundo a finca de novo")
	assert_false(BossLedger.is_defeated(LakeSleeper.JAILER))
	await leave(fight)


## Golpe nenhum tira mais que uma parte da vida (BossVitals.BLOW_CAP), e a troca de fase a segura.
func _fell(boss: Boss) -> void:
	for _blow in 20:
		if boss.vitals.is_dead():
			return

		if boss.state() == Boss.State.VOW:
			BossVow.finish(boss)

		boss.vitals.take_damage(99999.0)


func _hips_of(boss: Boss) -> Vector3:
	var skeleton: Skeleton3D = boss.find_children("*", "Skeleton3D", true, false)[0]

	return (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hips")).origin
	)


func _flat_away(one: Vector3, other: Vector3) -> float:
	return Vector2(one.x - other.x, one.z - other.z).length()
