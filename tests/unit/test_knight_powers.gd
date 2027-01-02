extends GutTest
## What the forsworn knight throws from afar (KnightCrescent, KnightRift and the wave of fire of
## his leap) and what his great sword gives off (KnightSwordFlare, KnightImpact); owner, 2026-12-31:
## "falta o cavaleiro lançar poder e ter mais efeito nas armas dele".

const STEP: float = 1.0 / 60.0
const POWERS: Array[StringName] = [&"flying_crescent", &"twin_crescents", &"oath_rift"]
const AFAR: Vector3 = Vector3(0.0, 0.0, 8.0)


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
	_boss.seed_random(7)
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_hazards = BossHazards.new()
	add_child_autofree(_hazards)
	_hazards.set_physics_process(false)
	_hazards.watch(_boss)
	_boss.rouse()
	_step(Boss.RISE_SECONDS + 0.05)
	_boss.phase = 2
	_boss._boss_body().arm(KnightArms.SWORD)
	_boss._weapon = KnightArms.SWORD


## The links into a blow and out of it are cut for the blow whose clip it is.
func test_a_borrowed_clip_is_played_as_its_own_blow_plays_it() -> void:
	for power in POWERS:
		var move: Dictionary = KnightMoves.MOVES[power]
		var own: Dictionary = KnightMoves.MOVES[KnightMoves.clip_of(power)]

		assert_eq(_beats(move), _beats(own), "%s lands when it does" % power)

		for part: String in ["pace", "with", "carry", "link"]:
			assert_eq(move[part], own[part], "%s: %s" % [power, part])


func test_he_throws_from_afar_in_the_second_phase_and_more_in_the_last() -> void:
	for power in POWERS:
		assert_false(BossCatalog.moves_in_phase(&"boss_2", 1).has(power), "no sword, no power")
		assert_true(BossCatalog.moves_in_phase(&"boss_2", 3).has(power), power)
		assert_gte(KnightMoves.MOVES[power]["range"].x, 4.0, "%s is no blow for near" % power)

	assert_true(BossCatalog.moves_in_reach(&"boss_2", 2, 8.0, false).has(&"flying_crescent"))
	assert_true(BossCatalog.moves_in_reach(&"boss_2", 2, 8.0, false).has(&"oath_rift"))


func test_the_cut_leaves_the_blade_and_hurts_once_who_stands_in_its_way() -> void:
	_perform(&"flying_crescent", 0.8)
	assert_eq(_thrown("KnightCrescent").size(), 0, "not before the blade cuts")
	_step(0.1)
	assert_eq(_thrown("KnightCrescent").size(), 1)
	assert_eq(_target.blows.size(), 0, "it has to get there")
	_step(1.0)

	assert_eq(_target.blows.size(), 1)
	assert_almost_eq(_target.blows[0].energy, BossHazards.FIRE_ENERGY, 0.01)
	assert_gt(_target.blows[0].direction.z, 0.9, "from where he threw it")


## Owner, 2027-01-02: "o projétil está muito lento e deveria ir mais longe".
func test_it_is_fast_and_hurts_as_much_at_the_end_of_its_way() -> void:
	var far: Vector3 = Vector3(0.0, 0.0, 26.0)

	assert_gte(KnightCrescent.SPEED, 28.0)
	assert_true(BossCatalog.moves_in_reach(&"boss_2", 2, 20.0, false).has(&"flying_crescent"))
	_target.position = far
	_boss.look_at(far, Vector3.UP, true)
	KnightCrescent.throw(_hazards, _boss, 1.2, BossHazards.FIRE_ENERGY)
	_step(0.9)

	assert_eq(_target.blows.size(), 1)
	assert_almost_eq(_target.blows[0].energy, BossHazards.FIRE_ENERGY, 0.01)


func test_one_step_aside_lets_the_upright_cut_go_by() -> void:
	_perform(&"flying_crescent", 0.9)
	_target.position.x = 1.6
	_step(1.0)

	assert_eq(_target.blows.size(), 0)


func test_a_lying_cut_is_wide_and_does_not_take_who_is_over_it() -> void:
	var cut: KnightCrescent = KnightCrescent.throw(_hazards, _boss, -0.2, 40.0)

	cut.set_physics_process(false)
	_target.global_position = cut.global_position + Vector3(1.6, -KnightCrescent.HEIGHT, 0.0)
	assert_true(cut.is_through(_target), "a step aside is not enough")
	_target.global_position = cut.global_position + Vector3.UP * 1.2
	assert_false(cut.is_through(_target))
	_target.global_position = cut.global_position + Vector3(0.0, -KnightCrescent.HEIGHT, 2.0)
	assert_false(cut.is_through(_target), "it is not there yet")


func test_the_cut_dies_at_the_end_of_its_way() -> void:
	var cut: KnightCrescent = KnightCrescent.throw(_hazards, _boss, PI / 2.0, 40.0)
	var from: Vector3 = _boss.global_position

	cut.set_physics_process(false)
	_target.position = Vector3(30.0, 0.0, 0.0)

	for tick in 90:
		cut._physics_process(STEP)

	assert_true(cut._is_over)
	assert_almost_eq(cut.global_position.distance_to(from), KnightCrescent.FARTHEST, 0.6)
	assert_gt(cut._furrow._points.size(), 0, "it scored the floor")

	for tick in ceili(KnightFurrow.SECONDS / STEP) + 1:
		cut._physics_process(STEP)

	assert_eq(cut._furrow._points.size(), 0, "and that goes out after it")
	assert_false(cut._furrow._sparks.emitting)


func test_the_berserk_throws_two_and_they_hurt_more() -> void:
	_enrage()
	_perform(&"twin_crescents", 2.4)

	assert_eq(_target.blows.size(), 2, "one for each cut")
	assert_almost_eq(_target.blows[0].energy, BossHazards.FIRE_ENERGY * 1.25, 0.01)


func test_the_rift_runs_past_the_hero_without_warning_rings() -> void:
	var count: int = int(KnightMoves.MOVES[&"oath_rift"]["rift"].y)

	_perform(&"oath_rift", 1.4)
	assert_eq(_boss._boss_body()._performed, &"held_overhead")
	assert_eq(_thrown("WarnRing").size(), 0)
	assert_eq(_thrown("KnightRift").size(), 1)

	var rift: KnightRift = _thrown("KnightRift")[0]

	assert_eq(rift._spots.size(), count + 1, "the blade and every column")
	assert_gt(rift._spots[-1].z, _target.global_position.z, "running straight back is no way out")
	assert_eq(_target.blows.size(), 0, "the crack runs ahead of the fire")
	_boss.stand_down()
	_step(1.6)

	assert_eq(rift.find_children("*", "KnightImpact", false, false).size(), count)
	assert_between(_target.blows.size(), 1, 2, "standing still he is taken")
	assert_almost_eq(_target.blows[0].energy, BossHazards.FIRE_ENERGY, 0.01)


func test_out_of_the_line_the_rift_takes_nobody() -> void:
	_perform(&"oath_rift", 1.4)
	_target.position.x = 2.4
	_boss.stand_down()
	_step(1.6)

	assert_eq(_target.blows.size(), 0)


func test_his_leap_sends_a_wave_of_fire() -> void:
	var waves: Array

	_perform(&"falling_judgement", 1.3)
	waves = _thrown("WaveRing")

	assert_eq(waves.size(), 1)
	assert_eq((waves[0].material_override as ShaderMaterial).shader, WaveRing.FLAMES)


func test_a_slam_of_the_great_sword_breaks_the_floor_once() -> void:
	var model: KnightModel = _boss._boss_body()._model
	var before: int
	var impacts: Array

	_boss._start_move(&"held_overhead")
	_play(model, 1.3)
	before = _impacts(model).size()
	_play(model, 0.1)
	impacts = _impacts(model)

	assert_eq(before, 0, "not before it lands")
	assert_eq(impacts.size(), 1)
	assert_almost_eq(impacts[0].global_position.y, model.global_position.y, 0.05, "on the floor")
	assert_gt(impacts[0].global_position.z, 1.5, "where the blade fell, not under him")


func test_the_great_sword_sheds_embers_only_in_his_hands() -> void:
	var model: KnightModel = _boss._boss_body()._model

	model._process(STEP)
	assert_true(model._flare._rising.emitting)
	assert_false(model._flare._pouring.emitting, "it does not cut")
	model.cut(true)
	model._process(STEP)
	assert_true(model._flare._pouring.emitting)
	model.arm(KnightArms.DAGGERS)
	model._process(STEP)
	assert_false(model._flare._rising.emitting)
	assert_false(model._flare._pouring.emitting)


## The same crescent, and lightning on its edge (owner, 2027-01-01: "na terceira fase combinar os
## 2").
func test_in_the_berserk_there_is_lightning_in_the_fire_he_throws() -> void:
	var sheets: Array = [false, true].map(
		func(is_raging: bool) -> MeshInstance3D:
			return KnightCrescent.throw(_hazards, _boss, 0.0, 40.0, is_raging)._blade
	)

	assert_false(_hazards._is_raging())
	_enrage()
	assert_true(_hazards._is_raging())
	assert_eq(
		sheets.map(func(sheet: MeshInstance3D) -> float: return _asked(sheet, &"volt")), [0.0, 1.0]
	)


## The point of the blade near the floor scores it, and leaves two lines when it was lifted between.
func test_the_point_scores_the_floor_only_where_it_touches_it() -> void:
	var furrow: KnightFurrow = KnightFurrow.new()

	add_child_autofree(furrow)

	for tick in 5:
		furrow.follow(Vector3(tick * 0.2, 0.05, 0.0), 0.0, STEP)

	assert_true(furrow.is_scoring())
	furrow.follow(Vector3(1.2, 0.9, 0.0), 0.0, STEP)
	assert_false(furrow.is_scoring(), "in the air")
	assert_eq(furrow._points.size(), 5)
	furrow.follow(Vector3(2.0, 0.05, 0.0), 0.0, STEP)
	assert_eq(furrow._starts.count(1), 2)

	for tick in ceili(KnightFurrow.SECONDS / STEP) + 1:
		furrow.follow(Vector3(3.0, 0.9, 0.0), 0.0, STEP)

	assert_eq(furrow._points.size(), 0, "it goes out")


## Swung round on the floor it goes a metre from one frame to the next, and the furrow was a thick
## line cut square at its ends and broken at each (seen in the film of 2026-12-31).
func test_the_furrow_bends_as_the_point_does_and_comes_to_a_point_at_its_ends() -> void:
	const RADIUS: float = 1.8
	const TURN: float = 0.6
	var furrow: KnightFurrow = KnightFurrow.new()
	var furthest: float = 0.0

	add_child_autofree(furrow)

	for frame in 8:
		furrow.follow(Vector3(sin(frame * TURN), 0.0, cos(frame * TURN)) * RADIUS, 0.0, 1.0 / 30.0)

	var joints: PackedVector4Array = furrow._joints(1, 6)
	var widths: PackedFloat32Array = furrow._widths(joints)

	for joint: Vector4 in joints:
		furthest = maxf(furthest, absf(Vector2(joint.x, joint.z).length() - RADIUS))

	assert_lt(furthest, 0.05, "a straight way from one to the next is 0.08 off")
	assert_eq(widths[0], 0.0)
	assert_eq(widths[-1], 0.0)
	assert_gt(widths[widths.size() / 2], KnightFurrow.WIDTH * 0.6)


## The brown puffs of the fields do not belong on the stone of his hall.
func test_every_slam_of_his_raises_his_own_dust() -> void:
	for move: StringName in KnightMoves.MOVES:
		if KnightMoves.MOVES[move].get("slams", false):
			assert_true(KnightMoves.MOVES[move].get("own_dust", false), move)


func _asked(sheet: MeshInstance3D, what: StringName) -> Variant:
	return sheet.get_instance_shader_parameter(what)


func _enrage() -> void:
	_boss.phase = 3
	_boss._boss_body()._model.kindle()


func _beats(move: Dictionary) -> Array:
	return move["strikes"].map(func(strike: Vector4) -> float: return strike.x)


## Starts the blow at its own pace and stays with it for so many seconds.
func _perform(move: StringName, seconds: float) -> void:
	_boss._start_move(move)
	_boss._tempo.rest()
	_step(seconds)


func _step(seconds: float) -> void:
	for tick in ceili(seconds / STEP):
		_boss._physics_process(STEP)

		if _hazards != null:
			_hazards._physics_process(STEP)

			for thrown in _hazards.get_children():
				if thrown is KnightCrescent or thrown is KnightRift or thrown is WaveRing:
					thrown.set_physics_process(false)
					thrown._physics_process(STEP)


func _play(model: KnightModel, seconds: float) -> void:
	for tick in ceili(seconds / STEP):
		model._animation_player.advance(STEP)
		model._process(STEP)
		model.wake()._process(STEP)


func _thrown(kind: String) -> Array:
	return _hazards.find_children("*", kind, false, false)


func _impacts(model: KnightModel) -> Array:
	return model.wake().find_children("*", "KnightImpact", false, false)
