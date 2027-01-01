extends GutTest
## The storm of the forsworn knight (KnightStormMoves, KnightStorm): five blows that always follow
## one another in his berserk, in and out of lightning (owner, 2026-12-31: "exemplo de combo do
## Aldric, mas ao invés da lança com a espada grande").

const STEP: float = 1.0 / 60.0
const STRING: Array[StringName] = [
	&"storm_onset", &"storm_fall", &"storm_step", &"storm_snare", &"storm_verdict"
]
## A roll takes this long: who rolls a blow may roll again so much later (31/12, BossArena).
const ROLL: float = 0.6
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


## Whichever of the five he stopped at, the last one of all is not the one it began with, and he
## went into it again at once: three times in a row in a fight of 2027-01-01.
func test_after_it_he_does_something_else_first() -> void:
	for blow in STRING:
		_boss._last_move = blow

		for draw in 40:
			assert_ne(_boss.pick_move(3.0), STRING[0], "after %s" % blow)

	_boss._last_move = &"cross_cuts"

	var drawn: Array = range(40).map(func(_draw: int) -> StringName: return _boss.pick_move(3.0))

	assert_has(drawn, STRING[0], "but it does come again")


func test_he_opens_the_berserk_with_it_when_the_hero_is_in_reach() -> void:
	BossVow.finish(_boss)
	assert_eq(_boss.current_move(), STRING[0])

	_boss.stand_down()
	_target.position = Vector3(0.0, 0.0, 11.0)
	BossVow.finish(_boss)
	assert_eq(_boss.state(), Boss.State.CHASE, "he goes to him first")


## The cuts come as fast as in the fight the owner gave as a model, one each half a second and less
## (2027-01-01: "o ataque sai lento"): a roll is not over when the next one is there, but it has
## taken him out of its reach.
func test_who_rolls_a_blow_is_out_of_reach_of_the_next_or_may_roll_again() -> void:
	var before: float = -INF
	var start: float = 0.0

	for blow in STRING:
		var move: Dictionary = KnightMoves.MOVES[blow]

		for index: int in move["strikes"].size():
			var strike: Vector4 = move["strikes"][index]
			var away: float = BossSteps.STOP_SHORT + PlayerDodge.ROLL_DISTANCE

			if start + strike.x - before < ROLL:
				assert_lt(
					move["steps"][index].z + strike.z, away, "%s at %.2f s" % [blow, strike.x]
				)

			before = start + strike.x

		start += move["strikes"][-1].x + move["carry"]


## Owner, 2027-01-01: "na hora que ele se teleporta, o ataque sai lento e ele fica muito tempo
## parado depois de ter dado o ataque".
func test_out_of_the_lightning_he_strikes_at_once_and_is_gone_again() -> void:
	var move: Dictionary = KnightMoves.MOVES[STRING[2]]
	var blinks: Array = move["storm"]["blinks"]

	for index in blinks.size():
		var strike: float = move["strikes"][index].x
		var leaves: float = (
			blinks[index + 1].x if index + 1 < blinks.size() else strike + move["carry"]
		)

		assert_between(strike - blinks[index].y, 0.3, 0.4, "seen before the cut %d" % index)
		assert_lt(leaves - strike, 0.2, "and after it")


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


## From the middle to the sides of the snare, and no farther: outside it nobody is burnt.
func test_what_bursts_in_the_snare_stays_between_the_three_blades() -> void:
	_target.position = Vector3(0.0, 0.0, 2.0)
	_perform(STRING[3], KnightMoves.MOVES[STRING[3]]["storm"]["snare"]["bursts"] - 0.05)

	var snare: KnightSnare = _thrown("KnightSnare")[0]
	var middle: Vector3 = snare.middle()
	var side: Vector3 = (snare.corners[0] + snare.corners[1]) * 0.5 - middle

	_step(0.1)

	var fence: Vector2 = Vector2.ZERO

	for roots: KnightRoots in _thrown("KnightRoots"):
		if (roots.global_position * Vector3(1.0, 0.0, 1.0)).distance_to(middle) < 0.01:
			fence = roots.get_instance_shader_parameter(KnightRoots.FENCE)

	assert_almost_eq(fence.y, side.length(), 0.01, "as far as the sides")
	assert_almost_eq(
		absf(wrapf(fence.x - atan2(side.x, side.z), -PI / 3.0, PI / 3.0)), 0.0, 0.01, "turned as it"
	)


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

	_perform(STRING[2], KnightMoves.MOVES[STRING[2]]["storm"]["blinks"][0].x + 0.05)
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

	_perform(STRING[4], KnightMoves.MOVES[STRING[4]]["storm"]["mark"]["seconds"].y + 0.1)
	_boss.stand_down()
	_step(1.5)
	assert_eq(_target.blows.size(), 0, "and so does the mark")
	assert_eq(_boss._boss_body()._lift.position.y, 0.0)


func test_death_during_a_blink_brings_him_back_for_the_fall() -> void:
	var model: KnightModel = _boss._boss_body()._model

	_perform(STRING[2], KnightMoves.MOVES[STRING[2]]["storm"]["blinks"][0].x + 0.05)
	assert_false(model._body.visible)
	_kill_in_last_phase()
	assert_true(model._body.visible)
	assert_eq(_boss.current_move(), &"")
	assert_eq(_boss.seconds_to_strike(), INF)


func test_death_during_the_mark_releases_its_persistent_roots() -> void:
	_perform(STRING[4], KnightMoves.MOVES[STRING[4]]["storm"]["mark"]["seconds"].y + 0.1)
	var roots: KnightRoots = _hazards._storm._roots
	var ring: WarnRing = _hazards._storm._ring

	assert_true(is_instance_valid(roots))
	_kill_in_last_phase()
	assert_null(_hazards._storm)
	assert_true(ring.is_queued_for_deletion())
	await wait_seconds(0.6)
	assert_false(is_instance_valid(roots), "the infinite mark must expire")
	assert_false(is_instance_valid(ring))
	assert_eq(_target.blows.size(), 0)


func test_death_during_a_link_does_not_resume_the_combo_when_death_finishes() -> void:
	var body: BossBody = _boss._boss_body()
	var player: AnimationPlayer = body._animation_player

	_boss._start_move(&"cross_cuts")
	_boss._start_move(&"wide_spin", true)
	assert_eq(player.current_animation, "wide_spin_from_cross_cuts")
	_kill_in_last_phase()
	assert_true(StringName(player.current_animation) in CreatureBody.DEATH_CLIPS)
	player.advance(player.current_animation_length + 0.05)
	assert_ne(player.current_animation, "wide_spin")
	assert_true(StringName(player.assigned_animation) in CreatureBody.DEATH_CLIPS)


func test_killed_between_weapons_he_finishes_the_swap_without_another_strike(
	clip: StringName = use_parameters([&"drawn_fangs", &"drawn_judgement"])
) -> void:
	var model: KnightModel = _boss._boss_body()._model
	var move: Dictionary = KnightMoves.MOVES[clip]

	_boss._weapon = move["with"]
	_boss._boss_body().arm(_boss._weapon)
	_boss._start_move(clip)
	model._animation_player.seek(0.35, true)
	model._process(STEP)
	assert_eq(model.arms().in_hand, &"")
	_kill_in_last_phase()
	model._process(STEP)
	assert_eq(model.arms().in_hand, move["draws"])
	assert_true(StringName(model._animation_player.current_animation) in CreatureBody.DEATH_CLIPS)
	assert_eq(_boss.current_move(), &"")


func _kill_in_last_phase() -> void:
	(_boss.vitals as BossVitals).hold(_boss.boss_id, _boss.phase)
	for hit in 10:
		if not _boss.vitals.is_dead():
			_boss.vitals.take_damage(99999.0)
	assert_true(_boss.vitals.is_dead())
	assert_eq(_boss.state(), Boss.State.DEAD)
	_hazards._physics_process(STEP)


func _perform(move: StringName, seconds: float) -> void:
	_boss._start_move(move)
	_step(seconds)


func _step(seconds: float) -> void:
	for tick in roundi(seconds / STEP):
		_hazards._physics_process(STEP)
		_boss._physics_process(STEP)


func _thrown(kind: String) -> Array:
	return _hazards.find_children("*", kind, false, false)
