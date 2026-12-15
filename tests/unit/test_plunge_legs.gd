extends GutTest
## As pernas do mergulho com a espada (comparação A18): encolhidas no ar e já no chão no pouso.
## Pegou dae6e459 encolhendo a pose em que o mergulho espera no ar, que era também o primeiro
## quadro depois do pouso: os pés ficavam 0,30 m acima do chão com o corpo pousado.

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const PLUNGE_CLIPS: Array[StringName] = [
	&"melee/Jump_Chop",
	&"melee/Jump_Chop_Free",
	&"melee/Jump_Chop_2H",
]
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
	clip_name: StringName = use_parameters(PLUNGE_CLIPS)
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
	assert_almost_eq(PlungeLegs.seconds_to_ground(body), 0.1, 0.01, "1.2 m at 12 m/s")
	body.position.y = 10.0
	assert_eq(PlungeLegs.seconds_to_ground(body), INF, "too far to open yet")
	body.position.y = 1.2
	body.velocity = Vector3(0.0, 3.0, 0.0)
	assert_eq(PlungeLegs.seconds_to_ground(body), INF, "rising: not falling yet")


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
	player.add_animation_library(&"melee", MELEE_LIBRARY)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.set_meta(&"player", player)

	return skeleton


func _feet_heights(skeleton: Skeleton3D) -> Array[float]:
	var heights: Array[float] = []

	for bone in FOOT_BONES:
		var index: int = skeleton.find_bone(bone)

		heights.append((skeleton.global_transform * skeleton.get_bone_global_pose(index).origin).y)

	return heights
