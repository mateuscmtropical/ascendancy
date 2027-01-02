extends GutTest
## A cabeça do chefe (Boss), passo a passo, contra um alvo de mentira: aviso antes de cada golpe,
## sair da linha livra, a postura que quebra, a magia que ele segura e a cura punida. As fases e as
## correntes ficam em test_boss_phases.gd.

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
		# from afar it is what he throws that hurts (test_knight_powers.gd): near him, the blade
		var is_thrown: bool = info.has("crescents") or info.has("rift")
		var reach: Vector2 = info["range"]
		# what only follows another blow is in nobody's reach; and one that cuts nobody hurts
		# in its own way (test_knight_storm.gd)
		var usual: float = clampf(2.5, reach.x, reach.y) if is_finite(reach.x) else 2.5
		var cuts: Array = info["strikes"].filter(
			func(strike: Vector4) -> bool: return strike.y > 0.0
		)

		_boss.position = Vector3.ZERO
		_target.position = Vector3(0.0, 0.0, 2.5 if is_thrown else usual)
		_target.blows.clear()
		_boss._start_move(move)
		_boss._tempo.rest()
		_step(first.x - 0.05)
		assert_eq(_target.blows.size(), 0, "%s gives its warning" % move)
		_step(info["strikes"][-1].x - first.x + 0.1)
		assert_eq(_target.blows.size(), cuts.size(), "%s lands on who stays" % move)


func test_who_leaves_the_line_after_he_commits_is_not_hit() -> void:
	var strike: Vector4 = BossCatalog.of(&"boss_2")["moves"][&"held_overhead"]["strikes"][0]

	_boss._start_move(&"held_overhead")
	_boss._tempo.rest()
	_step(strike.x - Boss.COMMIT_SECONDS + 0.05)
	_target.position += Vector3(2.5, 0.0, 0.0)
	_step(0.5)

	assert_eq(_target.blows.size(), 0)


## His lunge threw his own body inside the hero who pressed in (owner, 29/12).
func test_his_blows_never_carry_him_into_who_presses_in() -> void:
	var least: float = CreatureShape.prey_gap(_boss) + BossCatalog.of(&"boss_2")["stance"]

	for move: StringName in [&"forsworn_rush", &"viper_lunge", &"falling_scissors"]:
		var last: Vector4 = BossCatalog.of(&"boss_2")["moves"][move]["strikes"][-1]

		_boss.position = Vector3.ZERO
		_target.position = Vector3(0.0, 0.0, 5.0)
		_boss._start_move(move)
		_boss._tempo.rest()

		for frame in ceili(last.x / STEP):
			_target.position.z -= 3.0 * STEP
			_boss._physics_process(STEP)
			assert_gt(
				_boss.global_position.distance_to(_target.global_position) + 0.06, least, move
			)


func test_the_opening_comes_after_the_blow_and_lasts() -> void:
	var move: Dictionary = BossCatalog.of(&"boss_2")["moves"][&"held_overhead"]

	_boss._start_move(&"held_overhead")
	_boss._tempo.rest()
	assert_true(_boss.is_winding_up())
	_step(move["strikes"][0].x + 0.3)
	assert_true(_boss.is_recovering())
	_step(move["recover"] - 0.5)
	assert_true(_boss.is_recovering(), "long enough for two or three cuts")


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


# O corpo com cena própria não dizia o nome do modelo, e o passo tocava sempre no mesmo ritmo.
func test_his_steps_follow_the_speed_on_the_ground() -> void:
	assert_true(CreatureStride.CLIP_SPEED_BY_MODEL.has(_boss._boss_body()._model_name))


func test_a_heal_during_his_opening_is_punished_right_after_it() -> void:
	_target.position = Vector3(0.0, 0.0, 3.7)
	_wake()
	_boss._open_for(Boss.State.OPEN, 0.2)
	_boss.punish()
	_step(0.3)

	assert_eq(_boss.current_move(), &"viper_lunge")


func test_no_single_blow_ends_the_fight_and_magic_is_held_in_part() -> void:
	var caster: Node3D = autofree(Node3D.new())
	var most: float = BossCatalog.of(&"boss_2")["health"] * BossVitals.BLOW_CAP
	var held: float = (
		100.0 * BossCatalog.of(&"boss_2")["magic_share"] * HeroLevel.boss_share(_boss.level)
	)

	_wake()
	_boss.take_world_impact(_blow(100.0), caster)
	assert_almost_eq(_lost(), held, 0.1)
	_boss.take_world_impact(_blow(90000.0), caster)
	assert_almost_eq(_lost(), held + most, 0.1)


func test_he_stays_inside_the_arena() -> void:
	_boss.room = BossRoom.round_of(Vector3.ZERO, 5.0)
	_wake()
	_target.position = Vector3(0.0, 0.0, 30.0)
	_step(5.0)

	assert_lte(_boss.position.length(), 5.0)


func test_he_dies_once_and_says_so() -> void:
	watch_signals(_boss)
	_wake()

	for phase in 3:
		_lose_down_to(0.0)
		BossVow.finish(_boss)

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
