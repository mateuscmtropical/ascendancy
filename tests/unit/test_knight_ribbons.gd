extends GutTest
## What the blades of the forsworn knight draw in the air behind them (BladeTrail and KnightThread,
## held by KnightArms) and on the floor (KnightFurrow, held by KnightSwordFlare).

const STEP: float = 1.0 / 60.0
const WHIRL: StringName = &"whirling_fangs"
const SPIN: StringName = &"wide_spin"

var _boss: Boss
var _model: KnightModel


func before_each() -> void:
	_boss = Boss.new(&"boss_2")
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_model = _boss._boss_body()._model


## Each was a turn and a half long as he whirls lying in the air, and the two of them were one white
## plate that hid him (seen in the film of 2027-01-01).
func test_the_lines_behind_the_daggers_are_fine_and_gone_before_he_has_turned_once() -> void:
	var spin: Vector2 = KnightModel.SPIN_SECONDS[WHIRL]
	# It starts and stops smoothly: in the middle, half as fast again as on the whole.
	var fastest: float = 1.5 * KnightModel.TURNS[WHIRL] / (spin.y - spin.x)

	for piece: Dictionary in _pieces(KnightArms.DAGGERS):
		var thread: KnightThread = piece["stream"]

		for frame in 60:
			thread.follow(Vector3(frame * 0.05, 1.0, 0.0), true, STEP)

		assert_lt(thread._ages[0] * fastest, 1.0)
		assert_lt(thread.get_instance_shader_parameter(KnightBolt.WIDTH), KnightThread.WIDTH * 0.6)


## The stop of a blow that lands (HitFreeze) holds only his body: what he had left in the air went
## on growing old, and a straight line cut the fire in two where the blade had stopped (seen in the
## film of 2027-01-01).
func test_they_wait_with_him_as_a_blow_of_his_lands(
	weapon: StringName = use_parameters([KnightArms.DAGGERS, KnightArms.SWORD])
) -> void:
	var left: Array

	_model.arm(weapon)
	_model.cut(true)
	_model._animation_player.play(WHIRL if weapon == KnightArms.DAGGERS else SPIN)

	for tick in 30:
		_go_on()

	left = _in_the_air(weapon)
	assert_gt(left[0][0].size(), 10)
	HitFreeze.hold(_boss, _boss.pose_player(), 400)

	for tick in 8:
		_draw()

	assert_eq(_in_the_air(weapon), left)
	HitFreeze._release(weakref(_boss), weakref(_boss.pose_player()))
	_go_on()
	assert_ne(_in_the_air(weapon), left, "and go on with him")


## With the sword put back in the middle of a furrow, the last flames of it burned on the floor
## until he drew it again, seven seconds later (seen in the film of 2027-01-01).
func test_a_furrow_goes_out_with_the_sword_on_his_back_too() -> void:
	var furrow: KnightFurrow = _score()

	assert_gt(furrow._flames.size(), 5)
	_model.arm(KnightArms.DAGGERS)

	for tick in ceili(KnightFurrow.SECONDS / STEP) + 1:
		_model._process(STEP)

	assert_eq(furrow._flames.size(), 0)
	assert_eq(furrow._points.size(), 0)


## The stop of a blow that lands was a second line, with a gap before it, where the hero stood.
func test_a_furrow_goes_on_from_where_a_blow_of_his_held_it() -> void:
	var furrow: KnightFurrow = _score()
	var ages: PackedFloat32Array = furrow._ages.duplicate()
	var end: Vector3 = furrow._points[-1]

	HitFreeze.hold(_boss, _boss.pose_player(), 400)

	for tick in 8:
		_model._process(STEP)

	assert_eq(furrow._ages, ages)
	furrow.follow(end + Vector3(0.2, -KnightFurrow.LIFT, 0.0), 0.0, STEP)
	assert_eq(furrow._starts.count(1), 1, "one line")


## The furrow of his great sword, three metres of it just scored.
func _score() -> KnightFurrow:
	var furrow: KnightFurrow = _model._flare.furrow

	_model.arm(KnightArms.SWORD)

	for tick in 16:
		furrow.follow(Vector3(tick * 0.2, 0.0, 0.0), 0.0, STEP)

	return furrow


func _pieces(weapon: StringName) -> Array:
	return _model.arms()._pieces[weapon]


## The ribbons of the blades of that weapon: where each place of them is, and how old.
func _in_the_air(weapon: StringName) -> Array:
	return _pieces(weapon).map(
		func(piece: Dictionary) -> Array:
			return [piece["trail"]._tips.duplicate(), piece["trail"]._ages.duplicate()]
	)


## A frame of the blow: he steps, and his hands with him.
func _go_on() -> void:
	_boss.position.x += 0.05
	_model._animation_player.advance(STEP)
	_draw()


func _draw() -> void:
	_model._process(STEP)

	for weapon: StringName in [KnightArms.DAGGERS, KnightArms.SWORD]:
		for piece: Dictionary in _pieces(weapon):
			piece["trail"]._process(STEP)
