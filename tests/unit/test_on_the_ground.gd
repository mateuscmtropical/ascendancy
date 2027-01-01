extends GutTest
## The hero stands on the ground and nothing he holds goes into it: his soles are on the floor in
## the clips of the pack and in the ones made in this house (SoleLevel), no foot sinks because he
## leans or because two clips are mixed (Footwork), and the wrist keeps the point of any blade over
## the stone (PointGuard).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const MODEL_SCENE: PackedScene = preload("res://features/player/character_model.tscn")
const BODY_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
## Resting and in guard, of the pack and of this house, one of each library.
const STANDING: Array[StringName] = [
	&"ual1/Idle",
	&"melee/Idle_Armed",
	&"melee/Sword_Idle",
	&"melee/Blocking",
	&"melee/Sword_Idle_2H",
	&"great/Great_Heavy",
	&"links/Low_Sweep",
	&"finish/Finish_Chop",
	&"flow/Low_Sweep",
]
const BALLS: Array[StringName] = [&"ball_l", &"ball_r"]
## The ball of the foot that stands is this high (m) over the floor.
const LOWEST: float = 0.0
const HIGHEST: float = 0.03
## Lengths (m) from the grip to the point, and clips that took it under the ground.
const DEEP: Array[Array] = [
	[&"melee/Great_Run_Slash", 0.97],
	[&"melee/Twin_Heavy_Cut", 1.41],
	[&"flow/Falling_Backhand", 0.97],
]
const PRESS_FRAMES: int = 12
const COMBO_FRAMES: int = 110

var _lowest_ball: float = INF
var _lowest_point: float = INF


func after_each() -> void:
	Input.action_release(&"move_forward")


func test_the_soles_are_on_the_floor_whatever_the_clip() -> void:
	var model: CharacterModel = MODEL_SCENE.instantiate()

	model.body_scene = BODY_SCENE
	add_child_autofree(model)

	for clip in STANDING:
		model.play_animation(clip, 0.001, 0.0)
		await wait_seconds(SoleLevel.SECONDS + 0.05)
		assert_between(_lower_ball(model.skeleton()), LOWEST, HIGHEST, clip)


func test_from_one_kind_of_clip_to_the_other_nothing_jumps() -> void:
	var model: CharacterModel = MODEL_SCENE.instantiate()
	var body: Node3D
	var last: float
	var most: float = 0.0

	model.body_scene = BODY_SCENE
	add_child_autofree(model)
	body = model.get_node(NodePath(CharacterModel.BODY_NODE_NAME))
	model.play_animation(&"melee/Idle_Armed")
	await wait_seconds(0.3)
	model.play_animation(&"melee/Sword_Idle")
	last = body.position.y

	for frame in 20:
		await wait_process_frames(1)
		most = maxf(most, absf(body.position.y - last))
		last = body.position.y

	assert_almost_eq(body.position.y, SoleLevel.HOUSE_LIFT, 0.001)
	assert_lt(most, 0.03, "metres in one frame")


func test_the_wrist_keeps_the_point_over_the_ground(blade: Array = use_parameters(DEEP)) -> void:
	var poser: MeleePoser = MeleePoser.new()
	var hand: int
	var point: Vector3
	var sunk: float = INF
	var kept: float = INF

	add_child_autofree(poser)
	hand = poser._skeleton.find_bone(WeaponHands.MAIN_BONE)
	point = WeaponHands.MAIN_GRIP_OFFSET + WeaponHands.MAIN_GRIP_BASIS * Vector3.UP * blade[1]

	for seconds in poser.moments_of(blade[0]):
		poser.pose(blade[0], seconds)
		sunk = minf(sunk, poser.blade_point(blade[1]).y)
		PointGuard.lift(poser._skeleton, hand, point, 0.0, 1.0)
		kept = minf(kept, poser.blade_point(blade[1]).y)

	assert_lt(sunk, 0.0, "the clip alone")
	assert_almost_eq(kept, PointGuard.CLEAR, 0.005, "metres of the point")


func test_a_blade_that_is_high_is_left_alone() -> void:
	var poser: MeleePoser = MeleePoser.new()
	var hand: int
	var before: Quaternion

	add_child_autofree(poser)
	hand = poser._skeleton.find_bone(WeaponHands.MAIN_BONE)
	poser.pose(&"melee/Sword_Idle", 0.0)
	before = poser._skeleton.get_bone_pose_rotation(hand)
	PointGuard.lift(poser._skeleton, hand, Vector3(0.0, 0.08, 0.7), 0.0, 1.0)

	assert_eq(poser._skeleton.get_bone_pose_rotation(hand), before)


## The greatest sword in both hands, standing and on the run: its point was 14 cm in the stone and
## the ball of the front foot 3 cm under it.
func test_a_great_sword_cuts_over_the_ground(
	is_running: bool = use_parameters([false, true])
) -> void:
	var player: PlayerController = await _with_the_great_sword()
	var skeleton: Skeleton3D = (player.get_node(^"CharacterModel") as CharacterModel).skeleton()

	if is_running:
		Input.action_press(&"move_forward")
		await wait_physics_frames(20)

	skeleton.skeleton_updated.connect(_measure.bind(skeleton))

	for frame in COMBO_FRAMES:
		if frame % PRESS_FRAMES == 0:
			(player.get_node(^"UnarmedFighter") as UnarmedFighter).request_attack(
				UnarmedFighter.Attack.SLASH
			)

		await get_tree().physics_frame

	skeleton.skeleton_updated.disconnect(_measure)

	assert_gt(_lowest_point, 0.0, "metres of the point")
	assert_gt(_lowest_ball, -0.01, "metres of the ball of the foot")


func _with_the_great_sword() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var inventory: Inventory
	var hands: WeaponHands

	_lowest_ball = INF
	_lowest_point = INF
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	inventory = player.get_node(^"Inventory")
	hands = player.get_node(^"WeaponHands")
	inventory.unequip(&"broquel")
	inventory.add_item(&"oathbreaker", 1)
	inventory.equip(&"oathbreaker")
	hands.set_armed(true)
	await wait_physics_frames(4)
	hands._set_grip(true, false)
	await wait_physics_frames(30)
	assert_true(hands.is_two_handed())

	return player


func _measure(skeleton: Skeleton3D) -> void:
	var tip: Node3D = null

	for held in skeleton.find_children("*", "BoneAttachment3D", false, false):
		if (held as BoneAttachment3D).bone_name == WeaponHands.MAIN_BONE:
			var found: Node = held.find_child(WeaponHands.BLADE_TIP_MARKER, true, false)

			tip = found as Node3D if found != null else tip

	_lowest_ball = minf(_lowest_ball, _lower_ball(skeleton))

	if tip != null:
		_lowest_point = minf(_lowest_point, tip.global_position.y)


func _lower_ball(skeleton: Skeleton3D) -> float:
	var lower: float = INF

	for ball in BALLS:
		var pose: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(ball))

		lower = minf(lower, (skeleton.global_transform * pose).origin.y)

	return lower
