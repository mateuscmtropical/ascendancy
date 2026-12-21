extends GutTest
## A cabeça do chefe (Boss), passo a passo, contra um alvo de mentira: aviso antes de cada golpe,
## sair da linha livra, a fase 2 na vida do catálogo, a postura que quebra, a magia que ele segura,
## os golpes que emendam e a cura punida.

const STEP: float = 1.0 / 60.0


class Target:
	extends Node3D
	## Conta os golpes que chegaram e quando.
	var blows: Array[Impact] = []

	func _ready() -> void:
		add_to_group(Destruction.WORLD_IMPACT_GROUP)

	func take_world_impact(impact: Impact, _context: Node3D) -> void:
		blows.append(impact)


var _boss: Boss
var _target: Target


func before_each() -> void:
	_target = Target.new()
	add_child_autofree(_target)
	_boss = Boss.new(&"boss_2")
	_boss.prey = _target
	_boss.ground = func(_x: float, _z: float) -> float: return 0.0
	_boss.seed_random(7)
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_target.position = Vector3(0.0, 0.0, 3.0)


func test_he_waits_untouched_until_the_fight_starts() -> void:
	_hit(60.0)
	_step(2.0)

	assert_eq(_boss.state(), Boss.State.WAITING)
	assert_eq(_boss.vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_eq(_target.blows.size(), 0)


func test_every_move_warns_for_its_time_before_it_lands() -> void:
	for move: StringName in BossCatalog.of(&"boss_2")["moves"]:
		var info: Dictionary = BossCatalog.of(&"boss_2")["moves"][move]
		var first: Vector4 = info["strikes"][0]

		_boss.position = Vector3.ZERO
		_target.position = Vector3(0.0, 0.0, clampf(2.5, info["range"].x, info["range"].y))
		_target.blows.clear()
		_boss._start_move(move)
		_step(first.x - 0.05)
		assert_eq(_target.blows.size(), 0, "%s gives its warning" % move)
		_step(info["strikes"][-1].x - first.x + 0.1)
		assert_eq(_target.blows.size(), info["strikes"].size(), "%s lands on who stays" % move)


func test_who_leaves_the_line_after_he_commits_is_not_hit() -> void:
	var strike: Vector4 = BossCatalog.of(&"boss_2")["moves"][&"held_overhead"]["strikes"][0]

	_boss._start_move(&"held_overhead")
	_step(strike.x - Boss.COMMIT_SECONDS + 0.05)
	_target.position += Vector3(2.5, 0.0, 0.0)
	_step(0.5)

	assert_eq(_target.blows.size(), 0)


func test_the_opening_comes_after_the_blow_and_lasts() -> void:
	var move: Dictionary = BossCatalog.of(&"boss_2")["moves"][&"held_overhead"]

	_boss._start_move(&"held_overhead")
	assert_true(_boss.is_winding_up())
	_step(move["strikes"][0].x + 0.3)
	assert_true(_boss.is_recovering())
	_step(move["recover"] - 0.5)
	assert_true(_boss.is_recovering(), "long enough for two or three cuts")


func test_the_second_phase_comes_at_its_share_of_the_health_with_new_moves() -> void:
	var share: float = BossCatalog.share_of_phase(&"boss_2", 2)

	watch_signals(_boss)
	_wake()
	_lose_down_to(share + 0.02)
	assert_eq(_boss.phase, 1)
	assert_signal_not_emitted(_boss, "phase_changed")
	_lose_down_to(share)

	assert_eq(_boss.phase, 2)
	assert_eq(_boss.state(), Boss.State.VOW)
	assert_signal_emit_count(_boss, "phase_changed", 1)
	_step(Boss.VOW_SECONDS + 0.1)
	assert_true(_picks(5.0).has(&"falling_judgement"))


func test_the_first_phase_never_uses_the_second_phase_moves() -> void:
	_wake()

	assert_false(_picks(5.0).has(&"falling_judgement"))
	assert_false(_picks(2.5).has(&"broken_vow"))


func test_he_does_not_repeat_a_move_while_another_reaches() -> void:
	_wake()

	for turn in 12:
		var last: StringName = _boss._last_move

		_boss._last_move = _boss.pick_move(2.5)
		assert_ne(_boss._last_move, last)


func test_enough_blows_break_his_posture() -> void:
	_wake()
	_lose_down_to(1.0 - BossCatalog.of(&"boss_2")["poise_share"] - 0.03)

	assert_eq(_boss.state(), Boss.State.BROKEN)
	_step(Boss.BROKEN_SECONDS - 0.1)
	assert_true(_boss.is_recovering())


func test_his_posture_holds_more_than_the_usual_share() -> void:
	_wake()
	_lose_down_to(1.0 - Boss.POISE_SHARE - 0.03)

	assert_ne(_boss.state(), Boss.State.BROKEN)


func test_the_same_move_does_not_always_run_into_the_same_one() -> void:
	var seen: Dictionary[StringName, bool] = {}

	_target.position = Vector3(0.0, 0.0, 2.5)
	_wake()
	_boss.phase = 2

	for turn in 40:
		_boss._start_move(&"cross_cuts")
		_boss._follow_up()
		seen[_boss.current_move()] = true

	assert_eq(seen.size(), 3, "two ways to go on, and the opening right away: %s" % seen)


func test_a_chain_ends_in_an_opening_at_the_length_of_its_phase() -> void:
	_wake()
	_boss.phase = 2
	_boss._start_move(&"cross_cuts")
	_boss._chain = BossCatalog.of(&"boss_2")["chain"][2]
	_boss._follow_up()

	assert_true(_boss.is_recovering())


func test_no_blow_skips_a_phase_and_nothing_enters_while_he_changes() -> void:
	watch_signals(_boss)
	_wake()

	for blow in 60:
		_boss.vitals.take_damage(9999.0)

	assert_eq(_boss.phase, 2)
	assert_almost_eq(_boss.vitals.share(Vitals.Pool.HEALTH), 0.7, 0.001)
	_hit(60.0)
	assert_almost_eq(_boss.vitals.share(Vitals.Pool.HEALTH), 0.7, 0.001, "only the spark")
	_step(Boss.VOW_SECONDS + 0.1)

	for blow in 60:
		_boss.vitals.take_damage(9999.0)

	assert_eq(_boss.phase, 3)
	assert_almost_eq(_boss.vitals.share(Vitals.Pool.HEALTH), 0.4, 0.001)
	_step(Boss.VOW_SECONDS + 0.1)
	_hit(60.0)
	assert_lt(_boss.vitals.share(Vitals.Pool.HEALTH), 0.4)
	assert_signal_emit_count(_boss, "phase_changed", 2)


func test_his_health_stays_over_his_head_for_the_whole_fight() -> void:
	var body: BossBody = _boss._boss_body()

	assert_false(body.is_bar_shown(), "waiting, none")
	_wake()
	_step(CreatureBody.BAR_SECONDS + 1.0)
	assert_true(body.is_bar_shown())
	assert_eq(body._bar.layers, 1)
	assert_true(body._name_tag.visible)
	assert_eq(body._name_tag.text, "Aldric, the Forsworn Knight")
	body.mark(true)
	body.mark(false)
	assert_true(body._name_tag.visible, "losing the lock keeps the name")
	_boss.stand_down()
	assert_false(body._name_tag.visible)


func test_the_other_bosses_keep_the_bar_at_the_bottom() -> void:
	for id: StringName in BossCatalog.BOSSES:
		assert_eq(BossCatalog.has_stacked_bar(id), id == &"boss_2", id)


func test_a_heal_during_his_opening_is_punished_right_after_it() -> void:
	_target.position = Vector3(0.0, 0.0, 3.7)
	_wake()
	_boss._open_for(Boss.State.OPEN, 0.2)
	_boss.punish()
	_step(0.3)

	assert_eq(_boss.current_move(), &"lunging_thrust")


func test_no_single_blow_ends_the_fight_and_magic_is_held_in_part() -> void:
	var caster: Node3D = autofree(Node3D.new())
	var most: float = BossCatalog.of(&"boss_2")["health"] * BossVitals.BLOW_CAP

	_wake()
	_boss.take_world_impact(_blow(100.0), caster)
	assert_almost_eq(_lost(), 100.0 * BossCatalog.of(&"boss_2")["magic_share"], 0.1)
	_boss.take_world_impact(_blow(90000.0), caster)
	assert_almost_eq(_lost(), 60.0 + most, 0.1)


func test_he_stays_inside_the_arena() -> void:
	_boss.arena_radius = 5.0
	_wake()
	_target.position = Vector3(0.0, 0.0, 30.0)
	_step(5.0)

	assert_lte(_boss.position.length(), 5.0)


func test_he_dies_once_and_says_so() -> void:
	watch_signals(_boss)
	_wake()

	for phase in 3:
		_lose_down_to(0.0)
		_boss._end_vow()

	assert_signal_emit_count(_boss, "died", 1)
	assert_false(_boss.is_fighting())


func _wake() -> void:
	_boss.rouse()
	_step(Boss.RISE_SECONDS + 0.05)
	_boss._enter(Boss.State.CHASE)


func _step(seconds: float) -> void:
	for frame in ceili(seconds / STEP):
		_boss._physics_process(STEP)


func _blow(energy: float) -> Impact:
	var chest: Vector3 = _boss.global_position + Vector3.UP

	return Impact.new(chest, Vector3.BACK, 1.0, energy)


func _hit(energy: float) -> void:
	_boss.take_world_impact(_blow(energy), _target)


## Golpes de mão pequenos até a vida chegar a esta parte.
func _lose_down_to(share: float) -> void:
	for turn in 400:
		if (
			_boss.vitals.share(Vitals.Pool.HEALTH) <= share
			or (_boss.vitals as BossVitals).is_warded
		):
			return

		_hit(30.0)


func _lost() -> float:
	return _boss.vitals.maximum(Vitals.Pool.HEALTH) - _boss.vitals.value(Vitals.Pool.HEALTH)


## Todos os golpes que ele sorteia a esta distância.
func _picks(distance: float) -> Dictionary[StringName, bool]:
	var picked: Dictionary[StringName, bool] = {}

	for turn in 80:
		picked[_boss.pick_move(distance)] = true

	return picked
