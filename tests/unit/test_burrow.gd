extends CavePlaceCase
## A toca da Frostmane (mini_north) montada: o corpo do jogador anda da garganta ao covil, sai pela
## queda d'água congelada e salta no fosso, volta pela galeria; os pilares de gelo quebram a loba, e
## a caça na névoa dá a volta nele e volta a aparecer.

## (x, z) na planta.
const TO_THE_ROOTS: Array[Vector2] = [
	Vector2(1, 12),
	Vector2(0, 2),
	Vector2(0, -9),
	Vector2(2.6, -19),
	Vector2(1, -31),
	Vector2(0, -36)
]
const TO_THE_PIT: Array[Vector2] = [
	Vector2(-2, -44), Vector2(-5, -51), Vector2(-11, -61), Vector2(-8, -72), Vector2(-4, -80)
]
const TO_THE_DEN: Array[Vector2] = [Vector2(-3, -89), Vector2(0, -98), Vector2(0, -110)]
const BEHIND_THE_FALL: Array[Vector2] = [
	Vector2(6, -42),
	Vector2(20, -45),
	Vector2(27, -52),
	Vector2(31.4, -51.4),
	Vector2(35, -52.4),
	Vector2(34.9, -54.6)
]
const DOWN_THE_DROP: Array[Vector2] = [
	Vector2(28.6, -58),
	Vector2(28.4, -62),
	Vector2(25.4, -70),
	Vector2(14, -80),
	Vector2(8.8, -80),
	Vector2(4, -79)
]
const BACK_UP: Array[Vector2] = [
	Vector2(-11, -82),
	Vector2(-23, -77),
	Vector2(-28, -62),
	Vector2(-27, -42),
	Vector2(-20, -24),
	Vector2(-12, -14.8)
]


func before_all() -> void:
	build_place(&"mini_north")


func before_each() -> void:
	await add_hero(Vector2(0, 0))


func after_all() -> void:
	_cave.free()


func test_the_way_goes_from_the_gorge_to_the_den() -> void:
	assert_eq(walk(TO_THE_ROOTS.slice(1) + TO_THE_PIT + TO_THE_DEN), "")


func test_the_frozen_fall_hides_a_chest_and_drops_into_the_pit() -> void:
	put(Vector2(0, -36))
	assert_eq(walk(BEHIND_THE_FALL), "")
	put(Vector2(27, -52))
	assert_eq(walk(DOWN_THE_DROP), "")


func test_the_gallery_comes_back_to_the_mouth_only_from_inside() -> void:
	put(Vector2(0, -13))
	assert_ne(walk([Vector2(-9.4, -14)]), "", "the bars stop who comes from the mouth")
	put(Vector2(-6, -80))
	assert_eq(walk(BACK_UP), "")
	await open_gate()
	put(Vector2(-10, -14.2))
	assert_eq(walk([Vector2(-6, -13.6), Vector2(0, -12)]), "", "the short way is open now")
	_cave.gate.restore()


func test_chests_and_guards_stand_on_the_rock() -> void:
	check_standing()
	check_bands()


func test_she_sleeps_and_wakes_to_the_hero() -> void:
	await check_waking()


func test_a_pillar_of_ice_breaks_her() -> void:
	var pillar: FallingLoad = _cave.find_children("*", "FallingLoad", true, false)[0]
	var ice: Mesh = DungeonKit.of(BossHazards.COLD_KIT).mesh_of("cradle")

	assert_eq(pillar._tower.mesh, ice, "of ice, not the timber of the mine")
	await check_falling_load()


func test_the_mist_hunt_goes_round_him_and_shows_again() -> void:
	var fight: BossFight = station()
	var boss: Boss = fight.boss
	var part: GeometryInstance3D
	var start: Vector3

	put(_to_arena(6.0))
	await wait_seconds(Boss.RISE_SECONDS + 0.2)
	part = boss._body.find_children("*", "MeshInstance3D", true, false)[0]
	start = boss.global_position
	boss._start_move(&"mist_hunt")
	await wait_seconds(1.4)
	assert_gt(part.transparency, 0.5, "gone in the mist")
	assert_gt(boss.global_position.distance_to(start), 3.0, "she moves while she is gone")
	await wait_seconds(1.5)
	assert_almost_eq(part.transparency, 0.0, 0.01, "in sight before she leaps")
	# A poeira do salto some antes de a luta ser solta.
	await wait_seconds(FallDust.LIFE_SECONDS + 1.0)
	await leave(fight)
