extends GutTest
## The forsworn knight killed in the middle of something: gone in a flash, with the mark on the
## floor, in a link of his string or with a hand between two weapons. He is seen falling, nothing
## of his goes off after it and the string does not go on.

const STEP: float = 1.0 / 60.0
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


func test_death_during_a_blink_brings_him_back_for_the_fall() -> void:
	var model: KnightModel = _boss._boss_body()._model

	_perform(&"storm_step", KnightMoves.MOVES[&"storm_step"]["storm"]["blinks"][0].x + 0.05)
	assert_false(model._body.visible)
	_kill_in_last_phase()
	assert_true(model._body.visible)
	assert_eq(_boss.current_move(), &"")
	assert_eq(_boss.seconds_to_strike(), INF)


func test_death_during_the_mark_releases_its_persistent_roots() -> void:
	_perform(
		&"storm_verdict", KnightMoves.MOVES[&"storm_verdict"]["storm"]["mark"]["seconds"].y + 0.1
	)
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
