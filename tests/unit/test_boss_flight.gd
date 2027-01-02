extends GutTest
## A boss who hangs in the air long enough to walk under him (BossSteps, "flight": the storm of the
## forsworn knight, 2027-01-01): blows, spells and the locked camera find him up there, and the
## floor under him is empty.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const STEP: float = 1.0 / 60.0
const VERDICT: StringName = &"storm_verdict"
## He hangs at the top of his last leap in this second of it.
const HANGS: float = 1.5
const ENERGY: float = 90.0
const CHEST: float = 1.2

var _boss: Boss
var _body: BossBody


func before_each() -> void:
	var prey: Node3D = Node3D.new()

	add_child_autofree(prey)
	prey.position = Vector3(0.0, 0.0, 6.0)
	_boss = Boss.new(&"boss_2")
	_boss.prey = prey
	_boss.ground = func(_x: float, _z: float) -> float: return 0.0
	_boss.seed_random(7)
	add_child_autofree(_boss)
	_boss.set_physics_process(false)
	_boss.rouse()
	_step(Boss.RISE_SECONDS + 0.05)
	_boss.phase = 3
	_body = _boss._boss_body()
	_body.arm(KnightArms.SWORD)
	_boss._weapon = KnightArms.SWORD


func test_under_him_there_is_nobody_to_strike_and_up_there_he_is() -> void:
	_boss._start_move(VERDICT)
	_step(HANGS)
	assert_gt(_body.aloft, 4.0)

	var life: float = _life()

	_strike_at(CHEST)
	assert_eq(_life(), life, "the blade goes through the air he left")
	_strike_at(CHEST + _body.aloft)
	assert_lt(_life(), life, "what flies that high finds him")


func test_a_fireball_crosses_the_empty_floor_and_hits_the_flying_knight() -> void:
	_boss._start_move(VERDICT)
	_step(HANGS)
	assert_gt(_body.aloft, 4.0)

	var low: Vector3 = _boss.global_position + Vector3.UP * CHEST
	var high: Vector3 = low + Vector3.UP * _body.aloft
	var side: Vector3 = Vector3.RIGHT * 3.0

	assert_true(CreatureShape.swept_hit(_boss, low - side, low + side, 0.25).is_empty())
	var hit: Dictionary = CreatureShape.swept_hit(_boss, high - side, high + side, 0.25)
	assert_eq(hit.get("collider"), _boss)


func test_back_on_the_floor_he_is_struck_there() -> void:
	_boss._start_move(VERDICT)
	_step(3.1)
	assert_eq(_body.aloft, 0.0)

	var life: float = _life()

	_strike_at(CHEST)
	assert_lt(_life(), life)


func test_his_posture_broken_in_the_air_brings_him_down() -> void:
	_boss._start_move(VERDICT)
	_step(HANGS)
	_boss.break_posture()
	assert_eq(_body.aloft, 0.0)


## In the short leaps of any other blow he is struck as ever, where he stands.
func test_a_hop_is_no_flight() -> void:
	_body.hop(2.4)
	assert_eq(_body.aloft, 0.0)
	assert_gt(_body.lift_offset().y, 1.0)


## He left the screen by its top: the camera looked at the floor under him.
func test_the_locked_camera_keeps_him_in_view_as_he_hangs_over_the_hero() -> void:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var lock: TargetLock = hero.get_node("TargetLock")
	var camera: PlayerCamera = hero.get_node("CameraYaw")

	add_child_autofree(hero)
	# there is no floor here
	hero.set_physics_process(false)
	hero.make_camera_current()
	camera.is_fighting = true
	_boss.global_position = Vector3(0.0, 0.0, -6.6)
	await wait_physics_frames(2)
	lock.toggle()
	assert_eq(lock.target(), _body as CreatureBody)
	await wait_seconds(0.8)

	var pitch: float = camera.pitch()

	# how far off and how high: the last leap of his storm, and the one over the hero
	for hang: Vector2 in [Vector2(6.6, 4.6), Vector2(3.0, 2.8)]:
		_boss.global_position.z = -hang.x
		_body.fly(hang.y)
		await wait_seconds(0.8)

		var crest: Vector3 = _body.to_global(_body.lift_offset() + Vector3.UP * _body.height())
		var aim: float = _body.global_position.y + hang.y + TargetLock.AIM_HEIGHT

		assert_true(camera.lens().is_position_in_frustum(crest), "his crest, %.1f m up" % hang.y)
		assert_true(
			camera.lens().is_position_in_frustum(hero.global_position), "and the hero's feet"
		)
		assert_almost_eq(lock.aim_point().y, aim, 0.01, "and the aim goes up with him")

	_boss.global_position.z = -6.6
	_body.fly(0.0)
	await wait_seconds(0.8)
	assert_almost_eq(camera.pitch(), pitch, 0.02, "the camera comes down with him")


func _life() -> float:
	return _boss.vitals.value(Vitals.Pool.HEALTH)


## A blade that passes where he is, so high (m) above the floor.
func _strike_at(height: float) -> void:
	var from: Vector3 = _boss.global_position + Vector3(0.0, height, 1.5)
	var blow: Impact = Impact.new(from, Vector3.FORWARD, 0.6, ENERGY, 1.5)

	_boss.take_world_impact(blow, _boss.prey)


func _step(seconds: float) -> void:
	for tick in roundi(seconds / STEP):
		_boss._physics_process(STEP)
