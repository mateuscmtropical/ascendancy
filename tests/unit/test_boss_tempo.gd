extends GutTest
## O ritmo dos golpes dos chefes (BossTempo): mais rápido na fase nova, um pouco diferente a cada
## vez, com o relógio parado enquanto a arma espera no alto.

const MOVE: Dictionary = {"strikes": [Vector4(1.0, 30.0, 3.0, 90.0)]}
const STEP: float = 1.0 / 60.0

var _tempo: BossTempo = BossTempo.new()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _boss: Boss


func before_each() -> void:
	_random.seed = 5
	_boss = autofree(Boss.new(&"boss_2"))
	_boss._state = Boss.State.MOVE
	_boss._move = MOVE
	_boss._tempo = _tempo


func test_the_new_phase_hits_faster_and_no_two_blows_alike() -> void:
	var paces: Array[float] = []

	for turn in 30:
		_tempo.start({"pace": {1: 1.0, 2: 1.3}}, 2, MOVE, _random)
		paces.append(_tempo.pace)

	assert_gte(paces.min(), 1.3 * (1.0 - BossTempo.SPREAD) - 0.001)
	assert_lte(paces.max(), 1.3 * (1.0 + BossTempo.SPREAD) + 0.001)
	assert_gt(paces.max() - paces.min(), 0.05)


func test_what_flies_on_its_own_time_keeps_the_written_time() -> void:
	_tempo.start({"pace": {1: 1.3}}, 1, MOVE.merged({"steady": true}), _random)
	assert_eq(_tempo.pace, 1.0)


func test_a_held_blow_waits_and_then_falls() -> void:
	var held: float = 0.0

	while _tempo._hold_left <= 0.0:
		_tempo.start({}, 1, MOVE, _random)

	while _boss._clock < 1.0 and held < 2.0:
		_boss._clock += _tempo.advance(_boss, STEP)
		held += STEP if _tempo.step == 0.0 else 0.0

	assert_gte(_boss._clock, 1.0, "it does fall")
	assert_between(held, BossTempo.HOLD_SECONDS.x - 0.02, BossTempo.HOLD_SECONDS.y + 0.02)
