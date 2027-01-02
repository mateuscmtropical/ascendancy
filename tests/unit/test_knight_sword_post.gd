extends GutTest
## How Aldric comes to the fight and what becomes of his great sword (BossEntrance,
## KnightSwordPost). Owner, 2027-01-01: "Ele levanta do trono, finca a espada grande no chão e vai
## andando. Ai na segunda fase ele chama a espada e ela vai sozinha pra mão dele. Não reto e direto,
## tem que ter efeito e movimento".

const STEP: float = 1.0 / 60.0
const FAR: Vector3 = Vector3(0.0, 0.0, 30.0)
## The dais before the throne, over the floor of the hall (m).
const DAIS: float = 1.44

var _prey: Node3D
var _boss: Boss
var _model: KnightModel


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)
	_prey.position = FAR
	_boss = _seated()


func test_he_leaves_the_sword_in_the_floor_before_the_throne_and_draws_the_daggers() -> void:
	assert_eq(_model.arms().in_hand, KnightArms.SWORD, "across his knees")
	_rise()

	var stands: Transform3D = _model.sword().global_transform
	var point: Vector3 = _point()

	assert_eq(_model.arms().in_hand, KnightArms.DAGGERS)
	assert_true(_model.arms().is_sword_left())
	assert_lt(stands.basis.y.normalized().y, -0.99, "its point down")
	assert_between(point.y, DAIS - 0.7, DAIS - 0.2, "in the stone, and not under it all")
	assert_lt(_flat(point).length(), 1.5, "by the throne")
	assert_gt(absf(point.x), 0.68, "his arm goes by it")
	assert_gt(_blaze(), 0.0, "it smoulders")

	_go_on(3.0)
	assert_gt(_boss.position.z, 3.0)
	assert_eq(_model.sword().global_transform, stands, "and it stays there")


func test_he_comes_walking_until_the_hero_is_near() -> void:
	_rise()
	assert_eq(_boss.state(), Boss.State.MARCH)

	var from: Vector3 = _boss.position

	_go_on(4.0)
	assert_almost_eq(_boss.position.distance_to(from), 4.0 * 1.8, 0.8, "no faster than a walk")
	assert_eq(_model._animation_player.current_animation, String(BossBody.MARCH_CLIP))
	assert_gt(_boss.global_basis.z.z, 0.95)
	_prey.position = _boss.position + Vector3(0.0, 0.0, 7.0)
	_go_on(0.1)
	assert_ne(_boss.state(), Boss.State.MARCH)


func test_a_hero_who_hurts_him_from_afar_has_him_running() -> void:
	_rise()
	_go_on(0.5)
	_boss.vitals.take_damage(30.0)
	_go_on(1.2)

	assert_ne(_boss.state(), Boss.State.MARCH)
	assert_gt(_boss.position.z, 4.0)


func test_called_the_sword_goes_round_him_and_into_his_hand() -> void:
	_rise()
	_prey.position = Vector3(3.0, 0.0, 15.0)
	_boss.position = Vector3(1.0, 0.0, 13.0)
	_go_on(0.1)

	var stood: Vector3 = _model.sword().global_position
	var hub: Vector3 = _boss.global_position
	var way: PackedVector3Array = []
	var round_him: float = 0.0
	var last: Vector3 = stood

	BossVow.start(_boss)

	while _model.arms().in_hand != KnightArms.SWORD and way.size() < 300:
		last = _model.sword().global_position
		_go_on(STEP)
		way.append(_model.sword().global_position)
		round_him += absf(_flat(last - hub).signed_angle_to(_flat(way[-1] - hub), Vector3.UP))

	assert_almost_eq(way.size() * STEP, KnightSwordPost.CAUGHT, 0.1)
	assert_eq(way[20], stood, "he puts the daggers away first")
	assert_gt(round_him, TAU * 0.55, "not straight to him")
	assert_gt(_most_aside(way, stood, hub), 1.5)
	assert_gt(Array(way).map(func(spot: Vector3) -> float: return spot.y).max(), DAIS + 2.5)
	assert_lt(way[-2].distance_to(way[-1]), 1.2, "it flies into his hand, and does not appear")
	assert_false(_model.arms().is_sword_left())

	_go_on(1.5)
	assert_ne(_boss.state(), Boss.State.VOW, "he fights on")
	assert_eq(_model.arms().in_hand, KnightArms.SWORD)


## Owner, 2027-01-02: "ele meio que desce como se fosse um golpe, faltou um efeito de fogo nessa
## hora".
func test_he_brings_it_down_in_fire() -> void:
	_rise()
	_go_on(0.1)
	BossVow.start(_boss)
	_go_on(KnightSwordPost.CAUGHT + 0.3)

	assert_eq(_model.arms().in_hand, KnightArms.SWORD)
	assert_true(_model.wake().is_wheeling(), "its fire stays in the air as it goes")

	var before: int = _model.wake().find_children("*", "KnightPyre", true, false).size()

	_go_on(KnightSwordPost.FALLS - KnightSwordPost.CAUGHT - 0.2)

	var burst: Array = _model.wake().find_children("*", "KnightPyre", true, false)

	assert_eq(burst.size(), before + 1, "and bursts out of the floor")
	assert_lt(_point().y - _model.global_position.y, 0.35, "where the point is then")


func test_stopped_in_the_middle_of_the_call_he_has_the_sword() -> void:
	_rise()
	BossVow.start(_boss)
	_go_on(1.8)
	assert_true(_model.arms().is_loose)
	_boss.stand_down()
	_go_on(0.3)

	assert_eq(_model.arms().in_hand, KnightArms.SWORD)
	assert_false(_model.arms().is_loose)
	assert_false(_model.arms().is_sword_left())


func test_the_call_works_before_the_sword_is_in_the_floor() -> void:
	_boss.rouse()
	_go_on(1.0)
	BossVow.start(_boss)
	_go_on(3.9)

	assert_eq(_model.arms().in_hand, KnightArms.SWORD)
	assert_false(_model.arms().is_sword_left())


func test_in_the_last_phase_it_goes_to_his_back_and_not_to_the_floor() -> void:
	_rise()
	_boss.phase = 3
	BossVow.finish(_boss)
	_boss._start_move(&"drawn_fangs")
	_go_on(0.4)

	assert_eq(_model.arms().in_hand, &"")
	assert_false(_model.arms().is_sword_left())


func test_who_falls_and_comes_back_finds_it_across_his_knees() -> void:
	_rise()

	var left: Node3D = _model.sword()

	_boss.free()
	assert_false(is_instance_valid(left), "none of it stays in the floor")
	_boss = _seated()
	assert_eq(_model.arms().in_hand, KnightArms.SWORD)
	assert_false(_model.arms().is_sword_left())


func _seated() -> Boss:
	var boss: Boss = Boss.new(&"boss_2")

	boss.prey = _prey
	boss.ground = func(_x: float, z: float) -> float: return DAIS if z < 1.9 else 0.0
	boss.seed_random(3)
	add_child_autofree(boss)
	boss.set_physics_process(false)
	boss.position.y = DAIS
	_model = boss._boss_body()._model
	_model.set_process(false)
	_model._animation_player.callback_mode_process = (
		AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	)
	_model.sit()

	return boss


func _rise() -> void:
	_boss.rouse()
	_go_on(BossEntrance.seconds_of(_boss) + 0.1)


## The boss, his clips and his sword, step by step.
func _go_on(seconds: float) -> void:
	for tick in roundi(seconds / STEP):
		_boss._physics_process(STEP)
		_model._animation_player.advance(STEP)
		_hang_all()
		_model.wake()._process(STEP)
		_model._process(STEP)


## What hangs from his bones goes with them only when a frame is drawn.
func _hang_all() -> void:
	var skeleton: Skeleton3D = _model._body.get_node(CharacterModel.SKELETON_PATH)

	skeleton.force_update_all_bone_transforms()

	for held: BoneAttachment3D in skeleton.find_children("*", "BoneAttachment3D", false, false):
		held.on_skeleton_update()


func _point() -> Vector3:
	return _model.arms()._tip_of(_model.sword()).global_position


func _blaze() -> float:
	return (_model.arms()._pieces[KnightArms.SWORD][0]["blaze"] as KnightBlaze)._asked.x


func _most_aside(way: PackedVector3Array, from: Vector3, to: Vector3) -> float:
	var ahead: Vector3 = _flat(to - from).normalized()
	var most: float = 0.0

	for spot in way:
		most = maxf(most, absf(_flat(spot - from).cross(ahead).y))

	return most


func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)
