extends GutTest
## The hero's body over the clips (HeroMotion): the trunk leans with the speed and into the curves
## and stands up again, a blow quiets it, the head looks at the locked enemy within its limits and
## the feet stand on a ramp. The pose is read by BoneAttachment3D (after every modifier).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const TUNING: MotionTuning = HeroMotion.TUNING
const STEP_SECONDS: float = 1.0 / 60.0
const LAYERS: Array[NodePath] = [
	^"PoseFade", ^"RunLean", HeroFeet.NODE, ^"SlopeFeet", ^"SlopeLegs", ^"SoleTilt", ^"HeadLook"
]
const RAMP: float = deg_to_rad(20.0)
## From the ball of the foot to the ground, standing: what the clip leaves on flat ground (m).
const SOLE_GAP: float = 0.03
## The most the head turns in a second (degrees): a flick is some 2000, whatever a frame lasts.
const FASTEST_HEAD: float = 600.0

var _player: PlayerController
var _model: CharacterModel
var _probes: Dictionary[StringName, BoneAttachment3D] = {}


func after_each() -> void:
	for action in [&"move_forward", &"sprint", &"walk"]:
		Input.action_release(action)


func test_the_trunk_leans_with_the_speed_and_stands_up_when_he_stops() -> void:
	var lean: RunLean
	var run_lean: float

	await _spawn(0.0)
	lean = _layer(^"RunLean")
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)
	run_lean = rad_to_deg(lean.lean.x)
	Input.action_press(&"sprint")
	await wait_physics_frames(60)

	assert_between(run_lean, 6.0, 12.0, "degrees forward at the run")
	assert_gt(rad_to_deg(lean.lean.x), run_lean + 1.0, "more at the sprint")
	assert_lt(rad_to_deg(lean.lean.x), 12.0 + 0.1)

	Input.action_release(&"sprint")
	Input.action_release(&"move_forward")
	await wait_physics_frames(60)

	assert_almost_eq(rad_to_deg(lean.lean.x), 0.0, 0.3, "upright again")
	assert_false(lean.active, "standing it costs nothing")


func test_the_whole_body_no_longer_tilts_like_a_board() -> void:
	var body: Node3D

	await _spawn(0.0)
	body = _model.get_node("Body")
	Input.action_press(&"move_forward")
	await wait_physics_frames(12)

	assert_lt(rad_to_deg(body.basis.y.angle_to(Vector3.UP)), 0.5, "the spine takes the lean")


func test_a_left_curve_banks_him_to_the_left() -> void:
	var lean: RunLean
	var side: float

	await _spawn(0.0)
	lean = _layer(^"RunLean")
	Input.action_press(&"move_forward")
	await wait_physics_frames(60)

	for step in 40:
		(_player.get_node("CameraYaw") as Node3D).rotation.y += (
			TUNING.full_curve_rate * STEP_SECONDS
		)
		await get_tree().physics_frame

	side = rad_to_deg(lean.lean.y)

	assert_between(side, 7.0, 12.1, "degrees to the left")


func test_a_blow_quiets_the_layer_and_it_comes_back() -> void:
	var lean: RunLean
	var fighter: UnarmedFighter

	await _spawn(0.0)
	lean = _layer(^"RunLean")
	fighter = _player.get_node("UnarmedFighter")
	Input.action_press(&"move_forward")
	await wait_physics_frames(40)

	assert_almost_eq(lean.weight, TUNING.influence, 0.001)

	fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	await wait_physics_frames(12)

	assert_true(fighter.is_attacking())
	assert_almost_eq(lean.weight, TUNING.influence * TUNING.acting_influence, 0.001)

	await wait_physics_frames(90)

	assert_almost_eq(lean.weight, TUNING.influence, 0.001, "back after the blow")


func test_the_weight_reaches_the_shown_trunk() -> void:
	var lean: RunLean
	var whole: float
	var most: float
	var least: float

	await _spawn(0.0)
	lean = _layer(^"RunLean")
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_physics_frames(80)
	whole = await _chest_ahead(lean, 1.0)
	most = await _chest_ahead(lean, TUNING.acting_influence)
	least = await _chest_ahead(lean, 0.0)

	assert_between(whole - least, 7.0, 11.0, "degrees of lean at the sprint")
	assert_almost_eq(most - least, (whole - least) * TUNING.acting_influence, 1.0)


func test_a_buckler_in_the_hand_keeps_him_more_upright() -> void:
	var lean: RunLean

	await _spawn(0.0)
	lean = _layer(^"RunLean")
	_player.get_node("WeaponHands").toggle_drawn()
	await wait_seconds(1.4)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await wait_physics_frames(80)

	assert_true(lean.has_buckler)
	assert_almost_eq(rad_to_deg(lean.lean.x), TUNING.shield_max_lean, 0.2)


func test_a_dash_lets_every_layer_go() -> void:
	var dodge: PlayerDodge
	var lean_left: float = 1.0
	var is_on_the_slope: bool = true

	await _spawn(RAMP)
	dodge = _player.get_node("PlayerDodge")
	Input.action_press(&"move_forward")
	await wait_physics_frames(40)
	Input.action_release(&"move_forward")
	dodge.start(Vector3.FORWARD)

	while dodge.is_rolling():
		lean_left = (_layer(^"RunLean") as RunLean).weight
		is_on_the_slope = (_layer(^"SlopeFeet") as SlopeFeet).active
		await get_tree().physics_frame

	assert_almost_eq(lean_left, 0.0, 0.01, "at the end of the dash")
	assert_false(is_on_the_slope, "at the end of the dash")


func test_the_knees_reach_the_bottom_of_a_landing_in_time() -> void:
	var sway: BodySway = BodySway.new()
	var deepest: float = 0.0
	var deepest_at: float = 0.0

	for seconds: float in [0.08, 0.12]:
		sway.reset()
		deepest = 0.0
		sway.dip_seconds = seconds
		sway.land(BodySway.HARD_LANDING_SPEED)

		for step in 120:
			sway.advance(Vector2.ZERO, STEP_SECONDS / 4.0)

			if sway.dip > deepest:
				deepest = sway.dip
				deepest_at = (step + 1) * STEP_SECONDS / 4.0

		assert_almost_eq(deepest_at, seconds, 0.01)
		assert_almost_eq(deepest, 1.0, 0.12, "as deep, however fast")

	assert_between(TUNING.landing_seconds, 0.08, 0.12)


func test_the_head_looks_at_the_locked_enemy_and_lets_one_behind_go() -> void:
	var fighter: UnarmedFighter
	var head: HeadLook
	var resting: float
	var front: Vector3
	var left: Vector3
	var turned: float

	await _spawn(0.0)
	fighter = _player.get_node("UnarmedFighter")
	head = _layer(^"HeadLook")
	resting = _head_yaw()
	front = _model.global_basis.z
	left = _model.global_basis.x
	fighter.aim_point = _player.global_position + (front + left) * 4.0 + Vector3.UP
	await wait_physics_frames(90)
	turned = _head_yaw() - resting

	assert_between(turned, 0.15, deg_to_rad(TUNING.head_side_limit), "to the left, not all the way")

	fighter.aim_point = _player.global_position - front * 4.0 + Vector3.UP
	await wait_physics_frames(90)

	assert_lt(head.influence, 0.01, "the neck is the clip's again")
	assert_false(head.active)


## The neck flicked up to 45 degrees in one frame as the enemy he is locked on went by behind him,
## on his way round it or in a roll past it (2026-12-31): he looked for it over his back.
func test_the_head_does_not_flick_as_the_enemy_passes_behind_him() -> void:
	var fastest: float = 0.0

	await _spawn(0.0)

	for pace: float in [12.0, 40.0]:
		for side: float in [1.0, -1.0]:
			fastest = maxf(fastest, await _fastest_turn_of_the_head(pace, side))

	assert_between(rad_to_deg(fastest), 60.0, FASTEST_HEAD, "degrees in a second")


## The floor under him goes with the place it belongs to: for a frame his feet still have it, and a
## freed one could not even be handed to who would let it go.
func test_ground_that_is_gone_is_the_world_again() -> void:
	var ground: FootGround = FootGround.new()
	var raft: Node3D = Node3D.new()

	add_child(raft)
	raft.position = Vector3(3.0, 0.0, 0.0)
	ground.stand_on(raft)
	assert_eq(ground.place().origin, raft.position)
	raft.free()
	ground.stand_on(raft)
	assert_eq(ground.place(), Transform3D.IDENTITY)


func test_both_feet_stand_on_a_ramp() -> void:
	await _spawn(RAMP)
	await wait_physics_frames(40)

	for bone: StringName in [&"ball_l", &"ball_r"]:
		assert_between(_height_over_ramp(bone), -0.005, SOLE_GAP, "%s on the ground" % bone)

	assert_true((_layer(^"SlopeFeet") as SlopeFeet).legs.active)


func test_on_flat_ground_the_legs_are_the_clips() -> void:
	await _spawn(0.0)
	Input.action_press(&"move_forward")
	await wait_physics_frames(40)

	assert_false((_layer(^"SlopeFeet") as SlopeFeet).active)
	assert_false((_layer(^"SlopeFeet") as SlopeFeet).legs.active)


func test_the_layers_come_in_order_and_survive_a_new_body() -> void:
	var skeleton: Skeleton3D

	await _spawn(0.0)
	_player.set_appearance(load("res://art/characters/adventurer_female.gltf"), Color.WHITE)
	await wait_physics_frames(5)
	skeleton = _model.skeleton()

	var places: Array = LAYERS.map(
		func(path: NodePath) -> int: return skeleton.get_node(path).get_index()
	)
	var in_order: Array = places.duplicate()

	in_order.sort()

	assert_eq(places, in_order)


## The hero on a plane that rises that much (rad) towards -Z, where he runs, a second later.
func _spawn(slope: float) -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	ground.rotation.x = slope
	add_child_autofree(ground)
	_player = PLAYER_SCENE.instantiate()
	# A final sample can still be inside Skeleton3D.skeleton_updated at teardown.
	add_child_autoqfree(_player)
	_model = _player.get_node("CharacterModel")

	for bone: StringName in [&"Head", &"spine_03", &"ball_l", &"ball_r"]:
		_probes[bone] = BoneAttachment3D.new()
		_probes[bone].bone_name = bone
		_model.skeleton().add_child(_probes[bone])

	await wait_physics_frames(60)


func _layer(layer_name: NodePath) -> SkeletonModifier3D:
	return _model.skeleton().get_node(layer_name) as SkeletonModifier3D


## Mean lean (degrees) of the chest over some frames with that much of the layer.
func _chest_ahead(lean: RunLean, weight: float) -> float:
	var sum: float = 0.0
	var frames: int = 0
	var seconds_left: float = StrideTree.cycle_at(8.2) * 2.0

	while seconds_left > 0.0:
		lean.weight = weight
		await _model.skeleton().skeleton_updated
		seconds_left -= _model.get_process_delta_time()
		sum += rad_to_deg(_probes[&"spine_03"].global_basis.y.angle_to(Vector3.UP))
		frames += 1

	return sum / frames


func _head_yaw() -> float:
	var ahead: Vector3 = _model.global_basis.inverse() * _probes[&"Head"].global_basis.z

	return atan2(ahead.x, ahead.z)


## How fast (rad/s) the head turns at most while the enemy goes, at that pace (rad/s), from one side
## of him to the other behind his back, and a little after.
func _fastest_turn_of_the_head(pace: float, side: float) -> float:
	var fighter: UnarmedFighter = _player.get_node("UnarmedFighter")
	var gone: float = 0.0
	var lasted: float = 0.0
	var fastest: float = 0.0
	var was: float

	fighter.aim_point = _enemy_at(0.9 * side)
	await wait_physics_frames(60)
	was = _head_yaw()

	while gone < TAU + pace * 0.3:
		await get_tree().process_frame

		# what is seen now is what the frame before this one drew
		if lasted > 0.0:
			fastest = maxf(fastest, absf(angle_difference(was, _head_yaw())) / lasted)

		was = _head_yaw()
		lasted = _model.get_process_delta_time()
		gone += pace * lasted
		fighter.aim_point = _enemy_at((0.9 + minf(gone, TAU - 1.8)) * side)

	return fastest


## A point to be locked on, that far (rad) to the left of where he faces.
func _enemy_at(side: float) -> Vector3:
	var way: Vector3 = _model.global_basis.z.rotated(Vector3.UP, side)

	return _player.global_position + way * 4.0 + Vector3.UP


func _height_over_ramp(bone: StringName) -> float:
	var point: Vector3 = _probes[bone].global_position

	return point.y + tan(RAMP) * point.z


func test_put_somewhere_else_his_feet_do_not_stay_behind() -> void:
	var feet: Footwork

	await _spawn(0.0)
	await wait_physics_frames(20)
	feet = HeroFeet.of(_model)
	assert_true(feet.is_held())

	for away: float in [5.0, 0.9]:
		_player.global_position += Vector3(away, 0.0, 0.0)
		await wait_physics_frames(3)

		for side in 2:
			assert_lt(feet.planted_at(side).distance_to(_player.global_position), 0.6)

		await wait_physics_frames(20)
