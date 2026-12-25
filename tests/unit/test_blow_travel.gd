extends GutTest
## A blow struck with a direction held carries the whole body, and the feet hold the ground under
## it instead of sliding (BlowTravel, Footwork, StrideTurn).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SLASH: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
const STEP_SECONDS: float = 1.0 / 60.0
const RUN: Vector3 = Vector3(0.0, 0.0, 5.2)
## How far (m) the toes of a standing foot may move in a frame, with the body going 0.087 in it.
const MAX_SLIP: float = 0.03
## Share of a combo on the run with neither foot on the ground: strides, not a glide (it was half).
const MAX_AIRBORNE: float = 0.3
## A strike and the foot that carries it come down within this many frames; cuts of two combos.
const LANDING_FRAMES: int = 2
const CUTS_IN_A_ROW: int = 8

var _fighter: UnarmedFighter
var _body: Node3D
var _slips: Array[float] = []
var _frames: int = 0
var _airborne: int = 0
var _last_toes: Array[Vector3] = [Vector3.INF, Vector3.INF]


func before_each() -> void:
	_slips.clear()
	_frames = 0
	_airborne = 0
	_last_toes = [Vector3.INF, Vector3.INF]
	_fighter = UnarmedFighter.new()
	_fighter.is_on_the_move = true
	add_child_autofree(_fighter)
	_body = Node3D.new()
	add_child_autofree(_body)


func test_a_cut_on_the_run_advances_without_stopping() -> void:
	var travelled: Vector3 = _travel(RUN)

	assert_between(travelled.z, 1.2, 3.0, "metres of one cut")


func test_a_standing_cut_stays() -> void:
	assert_eq(_travel(Vector3.ZERO), Vector3.ZERO)


func test_the_body_stops_at_striking_distance_from_an_enemy() -> void:
	var foe: Node3D = Node3D.new()

	add_child_autofree(foe)
	foe.global_position = Vector3(0.0, 0.0, 2.0)
	foe.add_to_group(TargetLock.GROUP)

	assert_between(_travel(RUN).z, 0.5, 0.85)


func test_away_from_the_target_it_strikes_first_and_hops_back() -> void:
	var travel: BlowTravel = BlowTravel.new()

	_fighter.asked_flourish = BlowFlourish.Kind.AWAY
	_fighter.request_attack(SLASH)
	travel.begin(_fighter, -RUN, _body)

	assert_eq(travel.speed_at(_fighter), 0.0, "planted into the strike")

	while _fighter.move_seconds() < UnarmedFighter.STRIKE_SECONDS_BY_MOVE[_fighter.current_move()]:
		_fighter.advance(STEP_SECONDS)

	assert_gt(travel.speed_at(_fighter), 4.0)


func test_the_feet_do_not_slide_under_a_combo_on_the_run() -> void:
	var player: PlayerController = _spawn_player()
	var model: CharacterModel = player.get_node("CharacterModel")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var start: Vector3

	await wait_physics_frames(10)
	Input.action_press(&"move_forward")
	await wait_physics_frames(30)
	start = player.global_position
	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	await wait_physics_frames(8)
	model.skeleton().skeleton_updated.connect(_measure_toes.bind(model))
	await wait_physics_frames(60)
	Input.action_release(&"move_forward")

	assert_gt(start.distance_to(player.global_position), 1.0, "the body went on")
	assert_gt(_slips.size(), 10, "feet on the ground were measured")
	assert_lt(_slips.max(), MAX_SLIP, "metres in a frame")
	assert_lt(_airborne / float(_frames), MAX_AIRBORNE, "of the combo with both feet up")


func test_standing_the_front_foot_lands_with_the_blade() -> void:
	var player: PlayerController = _spawn_player()
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var feet: Footwork = HeroFeet.of(player.get_node("CharacterModel"))

	await wait_physics_frames(10)
	(player.get_node("WeaponHands") as WeaponHands).set_armed(true)
	await wait_physics_frames(30)

	for blow in CUTS_IN_A_ROW:
		fighter.request_attack(SLASH)
		await wait_for_signal(fighter.strike_reached, 2.0)
		await wait_physics_frames(LANDING_FRAMES)

		assert_false(
			feet.is_stepping(0),
			"in the air at %s" % UnarmedFighter.Move.keys()[fighter.current_move()]
		)


func test_the_front_foot_stays_between_two_blows_on_the_spot() -> void:
	var stance: RootedStance = RootedStance.new()
	var planted: Array[Transform3D] = [
		Transform3D(Basis(), Vector3.BACK * 0.8), Transform3D(Basis(), Vector3.FORWARD * 0.2)
	]
	var back: Transform3D = Transform3D(Basis(), Vector3.BACK * 0.4)
	var ahead: Transform3D = Transform3D(Basis(), Vector3.BACK * 1.2)

	assert_eq(
		stance.patience(planted, back, 0, Vector3.BACK), Footwork.STEP_ERROR, "travelling, it steps"
	)

	stance.is_on = true

	assert_gt(stance.patience(planted, back, 0, Vector3.BACK), 0.4, "asked back, it waits")
	assert_eq(
		stance.patience(planted, ahead, 0, Vector3.BACK),
		Footwork.STEP_ERROR,
		"asked ahead, it lunges"
	)
	assert_eq(
		stance.patience(planted, back, 1, Vector3.BACK), Footwork.STEP_ERROR, "the back one gathers"
	)


func test_the_hips_go_with_the_foot_that_stayed() -> void:
	var player: PlayerController = _spawn_player()
	var skeleton: Skeleton3D = (player.get_node("CharacterModel") as CharacterModel).skeleton()
	var hips: int = skeleton.find_bone(&"pelvis")
	var stance: RootedStance = RootedStance.new()
	var before: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(hips).origin
	var gone: Vector3

	stance.is_on = true
	stance.carry_hips(skeleton, hips, Vector3.BACK * 0.4, 1.0, 1.0)
	gone = skeleton.global_transform * skeleton.get_bone_global_pose(hips).origin - before

	assert_almost_eq(gone.z, 0.4 * RootedStance.CARRY_SHARE, 0.01)
	assert_almost_eq(gone.y, 0.0, 0.01)


func test_turning_back_he_brakes_before_he_turns() -> void:
	assert_true(HeroFeet.brakes_to_turn(RUN, -RUN))
	assert_false(HeroFeet.brakes_to_turn(RUN, RUN))
	assert_false(HeroFeet.brakes_to_turn(RUN, Vector3.LEFT), "a corner is only a corner")
	assert_false(HeroFeet.brakes_to_turn(RUN * 0.1, -RUN), "nearly still, he just turns")


func test_the_step_runs_backward_only_away_from_the_target() -> void:
	var stride: StrideTurn = StrideTurn.new()

	add_child_autofree(stride)
	stride.travel(PI / 2.0)

	assert_false(stride.is_backward, "round the target the hips turn")

	stride.travel(PI)

	assert_true(stride.is_backward)

	stride.travel(0.0)

	assert_false(stride.is_backward)


func test_round_the_target_the_body_keeps_it_in_front() -> void:
	var target: Vector3 = Vector3.BACK * 4.0

	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		assert_gt(StrideTurn.facing(target, way).normalized().dot(Vector3.BACK), 0.9, str(way))


## Toes of the feet that neither step nor just landed, frame against frame.
func _measure_toes(model: CharacterModel) -> void:
	var skeleton: Skeleton3D = model.skeleton()
	var feet: Footwork = HeroFeet.of(model)

	# Given back to the clip of the run (HeroFeet), the legs are no longer the blow's.
	if not feet.is_held():
		_last_toes = [Vector3.INF, Vector3.INF]

		return

	_frames += 1
	_airborne += int(feet.is_stepping(0) and feet.is_stepping(1))

	for side in 2:
		var bone: int = skeleton.find_bone(Footwork.LEGS[side][3])
		var toes: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		var is_standing: bool = not feet.is_stepping(side)

		toes.y = 0.0

		if is_standing and _last_toes[side].is_finite():
			_slips.append(toes.distance_to(_last_toes[side]))

			if _slips[-1] > MAX_SLIP:
				gut.p(
					(
						"side %d slipped %.3f at speed %s"
						% [side, _slips[-1], HeroFeet.of(model).velocity]
					)
				)

		_last_toes[side] = toes if is_standing else Vector3.INF


func _travel(asked: Vector3) -> Vector3:
	var travel: BlowTravel = BlowTravel.new()
	var velocity: Vector3 = asked

	_body.global_position = Vector3.ZERO
	_fighter.request_attack(SLASH)
	travel.begin(_fighter, asked, _body)

	while travel.is_carrying(_fighter):
		velocity = travel.steer(_fighter, velocity, _body, STEP_SECONDS)
		_body.global_position += velocity * STEP_SECONDS
		_fighter.advance(STEP_SECONDS)

	return _body.global_position


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)

	return player
