extends GutTest
## Os pés do chefe entre os golpes (BossFooting): rodeia, recua ou avança sem dar as costas, e quem
## bate demais na mesma abertura leva troco.

const STEP: float = 1.0 / 60.0
const SPEED: Vector2 = Vector2(1.6, 4.6)

const FINISHES: Dictionary = {
	&"mini_southwest": [&"stampede", &"long_charge", &"wheel_charge"],
	&"mini_south": [&"pick_swing"],
	&"floor_boss": [&"chain_haul"],
	&"boss_3": [&"body_flop", &"bog_hammer", &"undertow", &"sink", &"deep_gulp", &"bog_spit"],
}

var _arena: Node3D
var _footing: BossFooting = BossFooting.new()


func before_each() -> void:
	_arena = add_child_autofree(Node3D.new())


func test_circling_goes_around_and_comes_to_the_ring() -> void:
	var spot: Vector3 = Vector3(0.0, 0.0, 5.0)
	var start: Vector3 = spot
	var swept: float = 0.0

	_footing.way = BossFooting.Way.CIRCLE

	for tick in 600:
		var before: Vector3 = spot

		spot += _footing.pace(-spot, SPEED) * STEP
		swept += before.signed_angle_to(spot, Vector3.UP)

	assert_almost_eq(spot.length(), BossFooting.RING, 0.2)
	assert_gt(absf(swept), PI, "deu a volta nele")
	assert_gt(spot.distance_to(start), 0.5)


## Owner's film, 2026-12-31: the knight went round the hero running, bent over and backwards, for he
## runs four times as fast as he walks.
func test_the_knight_walks_round_the_hero() -> void:
	var info: Dictionary = BossCatalog.of(&"boss_2")

	for way: BossFooting.Way in BossFooting.Way.values():
		_footing.way = way
		var pace: float = _footing.pace(Vector3(0.0, 0.0, 3.0), info["stalk"]).length()

		assert_between(
			pace,
			info["speed"].x * 0.8,
			info["speed"].x * CreatureBody.RUN_SHARE * 0.9,
			BossFooting.Way.find_key(way)
		)


func test_backing_off_opens_distance_and_pressing_stops_short() -> void:
	_footing.way = BossFooting.Way.BACK
	assert_lt(_footing.pace(Vector3(0.0, 0.0, 2.0), SPEED).z, 0.0)

	_footing.way = BossFooting.Way.PRESS
	assert_gt(_footing.pace(Vector3(0.0, 0.0, 4.0), SPEED).z, 0.0)
	assert_eq(_footing.pace(Vector3(0.0, 0.0, 1.5), SPEED), Vector3.ZERO)


func test_whoever_pressed_up_to_the_hero_goes_round_him() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var boss: Boss = _boss(hero)

	hero.position = Vector3(0.0, 0.0, 1.5)
	boss._footing.way = BossFooting.Way.PRESS
	boss._footing.shift(boss, STEP)
	assert_eq(boss._footing.way, BossFooting.Way.CIRCLE)
	assert_gt(boss.global_position.length(), 0.0)


func test_a_waiting_boss_moves_and_keeps_his_eyes_on_the_hero() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var boss: Boss = _boss(hero)
	var walked: float = 0.0

	hero.position = Vector3(0.0, 0.0, 3.0)
	boss._enter(Boss.State.CHASE)
	boss._pause = 2.0
	boss._footing.way = BossFooting.Way.CIRCLE

	for tick in 60:
		var before: Vector3 = boss.global_position

		boss._physics_process(STEP)
		walked += boss.global_position.distance_to(before)

	assert_gt(walked, 1.0)
	assert_eq(boss.state(), Boss.State.CHASE)
	assert_lt(boss.global_basis.z.angle_to(hero.position - boss.global_position), 0.3)


func test_two_blows_in_an_opening_are_free_and_more_get_an_answer() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var boss: Boss = _boss(hero)

	hero.position = Vector3(0.0, 0.0, 2.0)
	boss._open_for(Boss.State.OPEN, 1.0)

	for blow in BossFooting.GREED:
		boss._footing.take_blow(boss)

	boss._physics_process(STEP)
	assert_eq(boss.state(), Boss.State.OPEN)

	for blow in 40:
		boss._footing.take_blow(boss)

	for tick in 58:
		boss._physics_process(STEP)

	assert_eq(boss.state(), Boss.State.OPEN, "o troco espera o fim da abertura")
	boss._physics_process(STEP)
	assert_eq(boss.state(), Boss.State.MOVE)
	assert_gt(boss.seconds_to_strike(), 0.2, "com o aviso inteiro")


func test_a_broken_boss_takes_every_blow() -> void:
	var boss: Boss = _boss(add_child_autofree(Node3D.new()))

	boss.prey.position = Vector3(0, 0, 3)
	boss._open_for(Boss.State.OPEN, 1.0)
	boss._drain_poise(boss._poise, boss.prey)

	for blow in 40:
		boss._footing.take_blow(boss)

	for tick in 50:
		boss._physics_process(STEP)
	assert_eq(boss.state(), Boss.State.BROKEN)
	assert_eq(boss.global_position, Vector3.ZERO)
	assert_eq(boss._boss_body()._performed, Boss.BROKEN_CLIP)


## A freada ou o impacto termina em guarda, sem uma segunda pose durante a abertura.
func test_the_last_hit_goes_straight_back_to_guard() -> void:
	for id: StringName in FINISHES:
		var info: Dictionary = BossCatalog.of(id)
		var poses: GDScript = load(info["poses"])
		var clips: Dictionary = poses.clips()

		for name: StringName in FINISHES[id]:
			var move: Dictionary = info["moves"][name]
			var last: float = move["strikes"][-1].x
			var clip: Dictionary = clips[move.get("clip", name)]
			var keys: Array = clip["keys"]

			assert_between(clip["seconds"] - last, 0.0, 0.5 + 0.00001, name)
			assert_eq(keys[-1][0], clip["seconds"], name)
			assert_eq(keys[-1][2], keys[0][2], name)


func test_after_each_finisher_the_clip_gives_way_to_a_step_before_the_next_attack() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	hero.position = Vector3(0, 0, 3.4)

	for id: StringName in FINISHES:
		var boss: Boss = _boss(hero, id)
		var player: AnimationPlayer = boss.pose_player()

		for name: StringName in FINISHES[id]:
			boss.position = Vector3.ZERO
			boss._start_move(name)
			boss._clock = boss._move["strikes"][-1].x + Boss.CUT_SPAN.y
			boss._strikes_done = boss._move["strikes"].size()
			boss._chain = 99
			player.seek(boss._clock, true)
			boss._follow_up()
			boss._footing.way = BossFooting.Way.CIRCLE
			for tick in 36:
				boss._physics_process(STEP)
				player.advance(STEP)

			assert_eq(boss.state(), Boss.State.OPEN, name)
			assert_gt(boss.position.length(), 0.3, name)
			assert_false(boss._boss_body()._is_busy, name)
			assert_has(
				[&"Walk", &"WalkSlow", &"Guard_Walk"], StringName(player.current_animation), name
			)


func test_every_boss_walks_facing_the_hero_while_still_open_to_damage() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())

	for id: StringName in BossCatalog.BOSSES:
		var boss: Boss = _boss(hero, id)
		var health: float = boss.vitals.value(Vitals.Pool.HEALTH)

		hero.position = Vector3(1.6, 0.0, 3.0)
		boss._open_for(Boss.State.OPEN, 1.5)
		boss._footing.way = BossFooting.Way.CIRCLE
		for tick in 36:
			boss._physics_process(STEP)

		assert_gt(boss.position.length(), 0.3, id)
		assert_lt(boss.global_basis.z.angle_to(hero.position - boss.position), 0.3, id)
		assert_eq(boss.state(), Boss.State.OPEN, id)
		boss.take_world_impact(
			Impact.new(boss.position + Vector3.UP, Vector3.BACK, 1.0, 10.0), hero
		)
		assert_lt(boss.vitals.value(Vitals.Pool.HEALTH), health, id)
		assert_eq(boss.state(), Boss.State.OPEN, id)

	# Deixa os efeitos do impacto terminarem antes de desmontar a arena.
	await wait_seconds(0.65)


func _boss(hero: Node3D, id: StringName = &"mini_north") -> Boss:
	var boss: Boss = Boss.new(id)

	boss.seed_random(7)
	boss.ground = func(_x: float, _z: float) -> float: return 0.0

	boss.prey = hero
	_arena.add_child(boss)
	boss.set_physics_process(false)

	return boss
