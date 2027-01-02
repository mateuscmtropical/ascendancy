extends GutTest
## The blow out of a jump (LeapChop, PlungeLegs): "não tem preparação, antecipação, nem depois do
## pulo" (owner, 2027-01-02). He gathers in the air, falls on it faster and faster with the feet
## already under him, strikes as he lands and stays down before he comes up.

const LIBRARY: AnimationLibrary = preload("res://art/animations/leap_chop.glb")
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const FOOT_BONES: Array[StringName] = [&"foot_l", &"foot_r"]
## No ar os dois pés sobem pelo menos isto acima de onde ficam no pouso (m).
const TUCKED_FEET_LIFT: float = 0.1
const FALL_SPEED: float = 12.0


func test_the_pose_is_tucked_far_from_the_ground_and_reaches_for_it_at_the_landing() -> void:
	assert_eq(PlungeLegs.pose_seconds_before(INF), PlungeLegs.TUCK_SECONDS)
	assert_eq(PlungeLegs.pose_seconds_before(1.0), PlungeLegs.TUCK_SECONDS)
	assert_eq(PlungeLegs.pose_seconds_before(0.0), UnarmedFighter.PLUNGE_HOLD_SECONDS)
	assert_between(
		PlungeLegs.pose_seconds_before(PlungeLegs.OPEN_SECONDS * 0.5),
		PlungeLegs.TUCK_SECONDS,
		UnarmedFighter.PLUNGE_HOLD_SECONDS
	)


func test_in_the_air_every_plunge_draws_both_knees_up(
	clip_name: StringName = use_parameters(LeapChop.every_clip())
) -> void:
	var skeleton: Skeleton3D = _posed_skeleton()
	var player: AnimationPlayer = skeleton.get_meta(&"player")
	var tucked: Array[float] = []
	var landed: Array[float] = []

	player.play(clip_name)
	player.seek(PlungeLegs.TUCK_SECONDS, true)
	tucked = _feet_heights(skeleton)
	player.seek(UnarmedFighter.PLUNGE_HOLD_SECONDS, true)
	landed = _feet_heights(skeleton)

	for index in FOOT_BONES.size():
		assert_gt(
			tucked[index] - landed[index],
			TUCKED_FEET_LIFT,
			"%s %s" % [clip_name, FOOT_BONES[index]]
		)


func test_the_fall_counts_the_time_left_to_the_floor() -> void:
	var body: CharacterBody3D = _body_over_floor(1.2)

	body.velocity = Vector3(0.0, -FALL_SPEED, 0.0)
	assert_almost_eq(PlungeLegs.seconds_to_ground(body), 0.078, 0.01, "1.2 m from 12 m/s on")
	body.position.y = 10.0
	assert_eq(PlungeLegs.seconds_to_ground(body), INF, "too far to open yet")
	body.position.y = 1.2
	body.velocity = Vector3(0.0, 3.0, 0.0)
	assert_eq(PlungeLegs.seconds_to_ground(body), INF, "rising: not falling yet")


## The blade is behind his head at the top, on the ground where it strikes, and there he stays low.
func test_he_winds_up_strikes_the_ground_and_stays_down(
	clip_name: StringName = use_parameters(LeapChop.every_clip())
) -> void:
	var skeleton: Skeleton3D = _posed_skeleton()
	var player: AnimationPlayer = skeleton.get_meta(&"player")
	var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[FighterMoves.Move.SLASH_PLUNGE]
	var hand: int = skeleton.find_bone(&"hand_r")
	var head: int = skeleton.find_bone(&"Head")

	player.play(clip_name)
	player.seek(PlungeLegs.TUCK_SECONDS, true)
	assert_gt(
		skeleton.get_bone_global_pose(hand).origin.y, skeleton.get_bone_global_pose(head).origin.y
	)
	assert_lt(skeleton.get_bone_global_pose(hand).basis.z.z, -0.7, "the blade is behind him")

	for seconds: float in [strike, strike + 0.15, strike + 0.3]:
		player.seek(seconds, true)
		assert_lt(skeleton.get_bone_global_pose(head).origin.y, 1.25, "%s: down" % clip_name)
		assert_lt(skeleton.get_bone_global_pose(hand).basis.z.y, -0.1, "the point in the ground")


func test_he_gathers_falls_and_strikes_as_he_lands() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var fighter: UnarmedFighter
	var struck: Array[float] = []
	var gathered: float
	var air: float = 0.0
	var down: float = 0.0

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	fighter = player.get_node(^"UnarmedFighter")
	await wait_physics_frames(30)
	player.velocity.y = PlayerController.JUMP_VELOCITY
	player.global_position.y += 0.05
	await wait_physics_frames(14)
	fighter.request_plunge()
	fighter.strike_reached.connect(func(_move: int) -> void: struck.append(down))
	gathered = player.global_position.y

	while fighter.is_plunging() and air < 2.0:
		await get_tree().physics_frame
		air += 1.0 / 60.0

		if fighter.leap.seconds < PlungeLegs.GATHER_SECONDS:
			assert_gt(player.global_position.y, gathered - 0.2, "he hangs while he gathers")

	assert_between(air, 0.35, 0.6, "seconds from the button to the ground")

	while struck.is_empty() and down < 1.0:
		await get_tree().physics_frame
		down += 1.0 / 60.0

	assert_lt(down, 0.15, "it strikes as he lands")
	assert_true(player.is_on_floor())


func _body_over_floor(height: float) -> CharacterBody3D:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var body: CharacterBody3D = CharacterBody3D.new()
	var body_shape: CollisionShape3D = CollisionShape3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	sphere.radius = 0.1
	body_shape.shape = sphere
	body_shape.position.y = sphere.radius
	body.add_child(body_shape)
	add_child_autofree(body)
	body.position.y = height

	return body


func _posed_skeleton() -> Skeleton3D:
	var holder: Node3D = Node3D.new()
	var body: Node3D = CHARACTER_SCENE.instantiate()
	var player: AnimationPlayer = AnimationPlayer.new()
	var skeleton: Skeleton3D

	body.name = &"Body"
	holder.add_child(body)
	holder.add_child(player)
	add_child_autofree(holder)
	player.root_node = NodePath("../Body")
	player.add_animation_library(&"leap_chop", LIBRARY)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.set_meta(&"player", player)

	return skeleton


func _feet_heights(skeleton: Skeleton3D) -> Array[float]:
	var heights: Array[float] = []

	for bone in FOOT_BONES:
		var index: int = skeleton.find_bone(bone)

		heights.append((skeleton.global_transform * skeleton.get_bone_global_pose(index).origin).y)

	return heights
