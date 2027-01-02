extends GutTest
## The first time the hero comes into the hall of Aldric the camera goes to him and back (BossShot):
## from the door nobody saw him drive the great sword into the floor (owner, 2027-01-02).

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const LEDGER_PATH: String = "user://test_boss_shot_progress.cfg"
const RADIUS: float = 30.0
const INSIDE: Vector3 = Vector3(0.0, 0.0, 25.0)
const STEP: float = 1.0 / 60.0
## When he drives the sword in, of his clip (s).
const DRIVES: float = 2.4
## How near (m) the camera is then, and how far it moves at most in a frame.
const NEAR: float = 6.5
## Where the name of the boss starts, over the bar of his health (share of the screen, from above).
const NAME_AT: float = 0.79
const LEAP: float = 1.4

var _fight: BossFight
var _player: PlayerController
var _usual: Camera3D
var _real_path: String


func before_each() -> void:
	_real_path = BossLedger.path
	BossLedger.path = LEDGER_PATH
	DirAccess.remove_absolute(LEDGER_PATH)
	BossShot.seen = {}
	_player = PLAYER.instantiate()
	add_child_autofree(_player)
	_player.set_physics_process(false)
	_player.position = Vector3(0.0, 0.0, 60.0)
	_player.make_camera_current()
	_usual = get_viewport().get_camera_3d()


func after_each() -> void:
	DirAccess.remove_absolute(LEDGER_PATH)
	BossLedger.path = _real_path
	BossShot.seen = {}


func test_it_shows_him_near_and_gives_the_hero_back() -> void:
	var shot: BossShot = _walk_in(&"boss_2")
	var before: Vector3 = _usual.global_position
	var furthest: float = 0.0

	assert_true(shot.is_current())
	assert_false(_player.is_input_enabled)
	assert_lt(shot.global_position.distance_to(before), 0.01, "it leaves from the hero's own eyes")

	while shot._seconds < DRIVES:
		furthest = maxf(furthest, _step(shot))

	for height: float in [0.0, 2.6]:
		var spot: Vector3 = shot._seat * Vector3(0.0, height, 1.0)
		var high: float = shot.unproject_position(spot).y / get_viewport().get_visible_rect().size.y

		assert_between(high, BossShot.BARS, NAME_AT, "his feet and his crest: %.1f" % height)

	assert_lt(shot.global_position.distance_to(shot._boss.global_position), NEAR)

	while shot._seconds < shot.length() - STEP * 1.5:
		furthest = maxf(furthest, _step(shot))

	assert_lt(shot.global_position.distance_to(_usual.global_position), 0.1, "and comes back there")
	assert_lt(furthest, LEAP, "it cuts nowhere")

	while not shot.is_queued_for_deletion():
		_step(shot)

	assert_true(_usual.is_current())
	assert_true(_player.is_input_enabled)


func test_who_falls_and_comes_again_fights_at_once() -> void:
	_walk_in(&"boss_2").finish()
	assert_true(_usual.is_current())
	_fight.restore()
	_fight._physics_process(STEP)

	assert_eq(_fight.boss.state(), Boss.State.RISING)
	assert_null(BossShot.roll(_fight, _fight.boss, _player))
	assert_true(_player.is_input_enabled)
	assert_true(_usual.is_current())


func test_jump_cuts_it_short() -> void:
	var press: InputEventAction = InputEventAction.new()
	var shot: BossShot = _walk_in(&"boss_2")

	press.action = &"jump"
	press.pressed = true
	shot._input(press)

	assert_true(_player.is_input_enabled)
	assert_true(_usual.is_current())


func test_the_hero_taken_away_has_his_screen_back() -> void:
	var shot: BossShot = _walk_in(&"boss_2")

	_player.position = Vector3(500.0, 0.0, 0.0)
	_fight._physics_process(STEP)
	shot._process(STEP)

	assert_true(_player.is_input_enabled)
	assert_true(_usual.is_current())


func test_a_boss_without_one_starts_as_always() -> void:
	assert_null(_walk_in(&"boss_3"))
	assert_true(_player.is_input_enabled)


## The hero inside, and the shot that started (null if none), to be stepped by hand.
func _walk_in(boss_id: StringName) -> BossShot:
	var shot: BossShot

	_fight = BossFight.new()
	add_child_autofree(_fight)
	_fight.set_physics_process(false)
	_fight.setup(boss_id, Vector3.ZERO, RADIUS, _player)
	_player.position = INSIDE
	_player.force_update_transform()
	_fight._physics_process(STEP)
	shot = _fight.get_node_or_null(^"BossShot")

	if shot != null:
		shot.set_process(false)

	return shot


## How far the camera went in that frame.
func _step(shot: BossShot) -> float:
	var from: Vector3 = shot.global_position

	shot._process(STEP)

	return from.distance_to(shot.global_position)
