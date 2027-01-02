extends GutTest
## As fases do cavaleiro (Boss com phase_shares): a troca na vida certa sem pular fase, a arma de
## cada uma, as correntes que variam e a vida em três linhas em cima dele. O resto da cabeça do
## chefe fica em test_boss.gd.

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
	_step(_vow_seconds() + 0.1)
	assert_true(_picks(5.0).has(&"falling_judgement"))


func test_the_first_phase_never_uses_the_second_phase_moves() -> void:
	_wake()

	assert_false(_picks(5.0).has(&"falling_judgement"))
	assert_false(_picks(2.5).has(&"broken_vow"))


func test_the_same_move_does_not_always_run_into_the_same_one() -> void:
	var seen: Dictionary[StringName, bool] = {}

	_target.position = Vector3(0.0, 0.0, 2.5)
	_wake()
	_boss.phase = 2
	BossVow.finish(_boss)

	for turn in 40:
		_boss._start_move(&"cross_cuts")
		_boss._follow_up()
		seen[_boss.current_move()] = true

	assert_eq(seen.size(), 4, "three ways to go on, and the opening right away: %s" % seen)


func test_a_chain_ends_in_an_opening_at_the_length_of_its_phase() -> void:
	_wake()
	_boss.phase = 2
	_boss._start_move(&"cross_cuts")
	_boss._chain = BossCatalog.of(&"boss_2")["chain"][2]
	_boss._follow_up()

	assert_true(_boss.is_recovering())


func test_a_chained_blow_skips_its_start_and_still_warns() -> void:
	var rake: Dictionary = KnightMoves.MOVES[&"low_rake"]

	_wake()
	_boss._start_move(&"twin_fangs")
	_boss._start_move(&"low_rake", true)

	assert_almost_eq(
		_boss.seconds_to_strike(),
		(rake["strikes"][0].x - rake["link"]) / rake["pace"],
		0.06,
		"the pace of a blow changes a little each time (BossTempo)"
	)


func test_the_parting_cut_takes_him_away_from_the_hero() -> void:
	_target.position = Vector3(0.0, 0.0, 2.0)
	_wake()
	_boss.phase = 2
	_boss._start_move(&"parting_cut")
	_boss._tempo.rest()
	_step(1.15)

	assert_lt(_boss.position.z, -2.0)


func test_each_phase_fights_with_its_own_weapon() -> void:
	var model: KnightModel = _boss._boss_body()._model

	_wake()
	assert_eq(model.arms().in_hand, KnightArms.DAGGERS)
	assert_true(_picks(3.2).has(&"twin_fangs"))
	assert_false(_picks(3.2).has(&"cross_cuts"))
	BossVow.start(_boss)
	assert_eq(_boss.seconds_to_strike(), INF, "changing weapons he hurts nobody")
	_step(_vow_seconds() + 0.1)
	assert_eq(model.arms().in_hand, KnightArms.SWORD)
	assert_true(_picks(3.2).has(&"cross_cuts"))
	assert_false(_picks(3.2).has(&"twin_fangs"))


func test_no_blow_skips_a_phase_and_nothing_enters_while_he_changes() -> void:
	watch_signals(_boss)
	_wake()

	for blow in 60:
		_boss.vitals.take_damage(9999.0)

	assert_eq(_boss.phase, 2)
	assert_almost_eq(_boss.vitals.share(Vitals.Pool.HEALTH), 0.7, 0.001)
	_hit(60.0)
	assert_almost_eq(_boss.vitals.share(Vitals.Pool.HEALTH), 0.7, 0.001, "only the spark")
	_step(_vow_seconds() + 0.1)

	for blow in 60:
		_boss.vitals.take_damage(9999.0)

	assert_eq(_boss.phase, 3)
	assert_almost_eq(_boss.vitals.share(Vitals.Pool.HEALTH), 0.4, 0.001)
	_step(_vow_seconds() + 0.1)
	_hit(60.0)
	assert_lt(_boss.vitals.share(Vitals.Pool.HEALTH), 0.4)
	assert_signal_emit_count(_boss, "phase_changed", 2)


## Owner, 2026-12-29: "3 barras mas no mesmo estilo dos outros bosses". Nothing over his head.
func test_nothing_of_his_health_is_over_his_head() -> void:
	var body: BossBody = _boss._boss_body()

	_wake()
	_step(0.2)
	assert_eq(body._bar.layers, 0)
	assert_eq(body._name_tag.layers, 0)


func test_he_has_a_bar_for_each_phase_and_the_others_one() -> void:
	var bar: BossBar = BossBar.new()

	add_child_autofree(bar)

	for id: StringName in BossCatalog.BOSSES:
		var is_knight: bool = id == &"boss_2"
		var fight: BossFight = autofree(BossFight.new())

		fight.boss_id = id
		bar.open("", fight._turns())
		assert_eq(BossCatalog.has_stacked_bar(id), is_knight, id)
		assert_eq(bar.rows().size(), 3 if is_knight else 1, id)
		assert_eq(bar.rows()[0].y, 1.0, id)
		assert_eq(bar.rows()[-1].x, 0.0, id)


func test_the_bar_on_top_empties_first() -> void:
	var bar: BossBar = BossBar.new()
	var fills: Array

	add_child_autofree(bar)
	bar.open("Aldric", [0.7, 0.4])
	fills = bar.rows().map(func(row: Vector2) -> float: return BossBar.fill_of(row, 0.55))
	assert_eq(fills[0], 0.0)
	assert_almost_eq(fills[1] as float, 0.5, 0.001)
	assert_eq(fills[2], 1.0)


func _wake() -> void:
	_boss.rouse()
	_step(BossEntrance.seconds_of(_boss) + 0.05)
	_boss._enter(Boss.State.CHASE)


## How long he takes to enter this phase: the vow of its own, if it has one (BossCatalog).
func _vow_seconds() -> float:
	return _boss._vow.get("seconds", Boss.VOW_SECONDS)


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


## Todos os golpes que ele sorteia a esta distância.
func _picks(distance: float) -> Dictionary[StringName, bool]:
	var picked: Dictionary[StringName, bool] = {}

	for turn in 80:
		picked[_boss.pick_move(distance)] = true

	return picked
