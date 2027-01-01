extends GutTest
## The storm of the forsworn knight (KnightStormMoves, KnightStorm): five blows that always follow
## one another in his berserk, in and out of lightning (owner, 2026-12-31: "exemplo de combo do
## Aldric, mas ao invés da lança com a espada grande").

const STEP: float = 1.0 / 60.0
const STRING: Array[StringName] = [
	&"storm_onset", &"storm_fall", &"storm_step", &"storm_snare", &"storm_verdict"
]
## A roll takes this long, and no blow comes faster than one after the other (31/12, BossArena).
const LEAST_BETWEEN: float = 0.6
const AFAR: Vector3 = Vector3(0.0, 0.0, 6.0)
const HALL: float = 12.0


class Target:
	extends Node3D
	var blows: Array[Impact] = []

	func _ready() -> void:
		add_to_group(Destruction.WORLD_IMPACT_GROUP)

	func take_world_impact(impact: Impact, _context: Node3D) -> void:
		if impact.energy_at(global_position + Vector3.UP * BossStrike.STRIKE_HEIGHT) > 0.0:
			blows.append(impact)


var _boss: Boss
var _target: Target
var _hazards: BossHazards


func before_each() -> void:
	_target = Target.new()
	add_child_autofree(_target)
	_target.position = AFAR
	_boss = Boss.new(&"boss_2")
	_boss.prey = _target
	_boss.ground = func(_x: float, _z: float) -> float: return 0.0
	_boss.room = BossRoom.round_of(Vector3.ZERO, HALL)
	_boss.seed_random(7)
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_hazards = BossHazards.new()
	add_child_autofree(_hazards)
	_hazards.set_physics_process(false)
	_hazards.watch(_boss)
	_boss.rouse()
	_step(Boss.RISE_SECONDS + 0.05)
	_boss.phase = 3
	_boss._boss_body().arm(KnightArms.SWORD)
	_boss._weapon = KnightArms.SWORD


func test_each_blow_leads_to_the_next_wherever_the_hero_is() -> void:
	_target.position = Vector3(0.0, 0.0, 60.0)

	for index in STRING.size():
		_boss._start_move(STRING[index])
		_boss._chain = 99
		assert_eq(BossChain.next(_boss), &"" if index == 4 else STRING[index + 1], STRING[index])


func test_only_the_first_is_ever_chosen() -> void:
	for distance: float in [0.5, 3.0, 8.9, 30.0]:
		for blow in STRING.slice(1):
			assert_false(
				BossCatalog.moves_in_reach(&"boss_2", 3, distance, false).has(blow),
				"%s at %.1f m" % [blow, distance]
			)

	assert_true(BossCatalog.moves_in_reach(&"boss_2", 3, 5.0, false).has(STRING[0]))
	assert_false(BossCatalog.moves_in_phase(&"boss_2", 2).has(STRING[0]), "it is of the berserk")


func test_he_opens_the_berserk_with_it_when_the_hero_is_in_reach() -> void:
	BossVow.finish(_boss)
	assert_eq(_boss.current_move(), STRING[0])

	_boss.stand_down()
	_target.position = Vector3(0.0, 0.0, 11.0)
	BossVow.finish(_boss)
	assert_eq(_boss.state(), Boss.State.CHASE, "he goes to him first")


func test_who_rolls_a_blow_has_time_to_roll_the_next() -> void:
	var before: float = -INF
	var start: float = 0.0

	for blow in STRING:
		var move: Dictionary = KnightMoves.MOVES[blow]

		for strike: Vector4 in move["strikes"]:
			assert_gte(start + strike.x - before, LEAST_BETWEEN, "%s at %.2f" % [blow, strike.x])
			before = start + strike.x

		start += move["strikes"][-1].x + move["carry"]


func test_the_flight_goes_through_its_points_and_ends_on_the_floor() -> void:
	for blow in STRING:
		var flight: Array = KnightMoves.MOVES[blow].get("flight", [])

		for point: Vector2 in flight:
			assert_almost_eq(BossSteps.height_at(flight, point.x), point.y, 0.001, blow)

		for tick in 240 if not flight.is_empty() else 0:
			assert_gte(BossSteps.height_at(flight, tick * STEP), 0.0, blow)

		assert_eq(BossSteps.height_at(flight, 9.0), 0.0)
		assert_eq(BossSteps.height_at(flight, 0.0), 0.0)


func test_gone_in_a_flash_he_is_back_at_another_side_of_the_hero() -> void:
	var blinks: Array = KnightMoves.MOVES[STRING[2]]["storm"]["blinks"]
	var model: KnightModel = _boss._boss_body()._model

	_perform(STRING[2], blinks[0].x - 0.05)

	var before: Vector3 = _boss.global_position - _target.global_position

	assert_true(model._body.visible, "not yet")
	_step(0.1)

	var after: Vector3 = _boss.global_position - _target.global_position

	assert_false(model._body.visible, "nobody is there")
	assert_almost_eq(Vector2(after.x, after.z).length(), blinks[0].z, 0.05)
	assert_almost_eq(rad_to_deg(before.angle_to(after)), absf(blinks[0].w), 1.0)
	_step(blinks[0].y - blinks[0].x)
	assert_true(model._body.visible, "and he is back")
	assert_gt(_boss.global_basis.z.dot(-after.normalized()), 0.95, "looking at him")


func test_he_never_comes_back_outside_his_room() -> void:
	_target.position = Vector3(0.0, 0.0, HALL - 1.0)

	for degrees in range(0, 360, 15):
		_boss.global_position = _target.position + Vector3(0.0, 0.0, -4.0)

		var spot: Vector3 = KnightStorm.place_round(_boss, _target.position, 5.2, degrees)

		assert_lt(Vector2(spot.x, spot.z).length(), HALL - KnightStorm.ROOM + 0.05, str(degrees))
		assert_gt(spot.distance_to(_target.position), 3.9, "nor on top of the hero")


func test_he_does_not_come_back_behind_a_wall() -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.4, 4.0, 14.0)
	wall.collision_layer = Destruction.WORLD_LAYER
	wall.add_child(shape)
	add_child_autofree(wall)
	wall.global_position = Vector3(3.0, 2.0, 0.0)
	await wait_physics_frames(2)
	_target.position = Vector3.ZERO
	_boss.global_position = Vector3(0.0, 0.0, 4.0)

	var spot: Vector3 = KnightStorm.place_round(_boss, Vector3.ZERO, 5.2, 90.0)

	assert_lt(spot.x, 2.9, "it stands on this side of the wall")
	assert_almost_eq(Vector2(spot.x, spot.z).length(), 5.2, 0.01)


func test_the_snare_closes_round_the_hero_and_burns_who_stays() -> void:
	_target.position = Vector3(0.0, 0.0, 2.0)
	_perform(STRING[3], 1.3)

	var snare: KnightSnare = _thrown("KnightSnare")[0]

	assert_eq(snare._planted, 3)
	assert_true(snare.holds(_target.global_position))
	assert_eq(_target.blows.size(), 0, "the lightning creeps in first")
	assert_almost_eq(_target.global_position.distance_to(snare.middle()), 0.0, 0.05)
	_step(0.8)

	assert_eq(_target.blows.size(), 1)
	assert_almost_eq(_target.blows[0].energy, 75.0, 0.01)


func test_who_walks_out_of_the_snare_is_not_burnt() -> void:
	_target.position = Vector3(0.0, 0.0, 2.0)
	_perform(STRING[3], 1.3)
	_target.position.x = 4.2
	_step(1.0)

	assert_eq(_target.blows.size(), 0)


func test_near_a_wall_the_snare_stays_in_the_room() -> void:
	_target.position = Vector3(0.0, 0.0, HALL - 1.0)
	_perform(STRING[3], 1.3)

	for corner in (_thrown("KnightSnare")[0] as KnightSnare).corners:
		assert_lt(Vector2(corner.x, corner.z).length(), HALL - KnightStorm.BEHIND)


func test_the_mark_follows_the_hero_then_stays_and_he_falls_on_it() -> void:
	var seconds: Vector4 = KnightMoves.MOVES[STRING[4]]["storm"]["mark"]["seconds"]

	_perform(STRING[4], seconds.x + 0.1)
	_target.position += Vector3(2.0, 0.0, 0.0)
	_step(0.1)

	var ring: WarnRing = _thrown("WarnRing")[0]

	assert_almost_eq(ring.global_position.x, _target.global_position.x, 0.01, "it goes with him")
	_step(seconds.y - _boss.move_seconds() + 0.05)

	var marked: Vector3 = _target.global_position

	_target.position += Vector3(0.0, 0.0, 1.5)
	assert_gt(_boss._boss_body()._lift.position.y, 2.0, "he is up there")
	_step(seconds.w - _boss.move_seconds() + 0.05)

	assert_eq(_target.blows.size(), 1, "still on it")
	assert_almost_eq(_target.blows[0].energy, 99.0, 0.01)
	assert_almost_eq(
		Vector2(_boss.global_position.x - marked.x, _boss.global_position.z - marked.z).length(),
		KnightStorm.SHORT,
		0.1,
		"the point is on the mark, not he"
	)
	assert_almost_eq(_boss._boss_body()._lift.position.y, 0.0, 0.01, "and he is down")


func test_who_leaves_the_mark_is_not_hurt() -> void:
	var mark: Dictionary = KnightMoves.MOVES[STRING[4]]["storm"]["mark"]

	_perform(STRING[4], mark["seconds"].y + 0.05)
	_target.position += Vector3(mark["radius"] + 0.2, 0.0, 0.0)
	_step(1.0)

	assert_eq(_target.blows.size(), 0)


func test_cut_short_he_is_seen_and_nothing_goes_off() -> void:
	var model: KnightModel = _boss._boss_body()._model

	_perform(STRING[2], 0.3)
	assert_false(model._body.visible)
	_boss.break_posture()
	_step(0.1)
	assert_true(model._body.visible, "gone, his posture breaks")

	_boss._enter(Boss.State.CHASE)
	_target.position = Vector3(0.0, 0.0, 2.0)
	_perform(STRING[3], 1.4)
	_boss.stand_down()
	_step(1.5)
	assert_eq(_target.blows.size(), 0, "the snare goes out")

	_perform(STRING[4], 2.3)
	_boss.stand_down()
	_step(1.5)
	assert_eq(_target.blows.size(), 0, "and so does the mark")
	assert_eq(_boss._boss_body()._lift.position.y, 0.0)


## The sword is lit by the sky and the light breaks where he falls; whatever cuts it short puts it
## out too.
func test_the_blade_of_light_lives_from_the_sky_to_the_floor() -> void:
	var model: KnightModel = _boss._boss_body()._model

	model._animation_player.play(STRING[4])
	_play(model, 1.4)
	assert_null(model._storm._lance)
	_play(model, 0.2)
	assert_not_null(model._storm._lance)
	assert_eq(model._storm._legs.size(), 2, "he stands on two legs of light")
	model._animation_player.play(&"Winded")
	_play(model, 0.05)
	assert_null(model._storm._lance)
	assert_eq(model._storm._legs.size(), 0)


func test_each_dash_leaves_his_shape_behind() -> void:
	var model: KnightModel = _boss._boss_body()._model
	var echoes: Array = KnightStormWake.ECHOES[STRING[2]]

	model._animation_player.play(STRING[2])
	_play(model, echoes[0] - 0.05)
	assert_eq(_shapes(model).size(), 0)
	_play(model, 0.1)
	assert_eq(_shapes(model).size(), 1)
	assert_eq(
		_shapes(model)[0].find_children("*", "MeshInstance3D", true, false).filter(
			func(part: MeshInstance3D) -> bool: return part.mesh is ImmediateMesh
		),
		[],
		"his shape and the sword's, not the light round them"
	)


func test_all_the_storm_leaves_goes_away() -> void:
	var world: Node3D = Node3D.new()
	var seconds: float = 0.0
	var snare: KnightSnare = KnightSnare.new(
		[Vector3.ZERO, Vector3(4.0, 0.0, 0.0), Vector3(0.0, 0.0, 4.0)], Color.PURPLE
	)

	add_child_autofree(world)
	KnightBolt.strike(world, Vector3.ZERO, Vector3.ONE, 0.1, 0.3, Color.PURPLE)
	KnightBolt.from_sky(world, Vector3.ZERO, Color.PURPLE)
	KnightBolt.glare(world, Vector3.ZERO, Color.PURPLE, Vector2.ONE)
	KnightRoots.spread(world, Vector3.ZERO, 2.0, Color.PURPLE)
	KnightCrater.open(world, Vector3.ZERO, 3.0)
	KnightLance.plant(world, _boss._boss_body()._model.sword(), Transform3D.IDENTITY, Color.PURPLE)
	world.add_child(snare)

	for corner in 3:
		snare.plant(0.1)

	snare.burst()
	assert_gt(world.get_child_count(), 6)

	while world.get_child_count() > 0 and seconds < 6.0:
		await wait_seconds(0.25)
		seconds += 0.25

	assert_eq(world.get_child_count(), 0, "after %.2f s" % seconds)


func _perform(move: StringName, seconds: float) -> void:
	_boss._start_move(move)
	_step(seconds)


func _step(seconds: float) -> void:
	for tick in roundi(seconds / STEP):
		_hazards._physics_process(STEP)
		_boss._physics_process(STEP)


func _play(model: KnightModel, seconds: float) -> void:
	for tick in roundi(seconds / STEP):
		model._animation_player.advance(STEP)
		model._process(STEP)


func _thrown(kind: String) -> Array:
	return _hazards.find_children("*", kind, false, false)


func _shapes(model: KnightModel) -> Array:
	return model._storm.find_children("*", "KnightGhost", false, false)
