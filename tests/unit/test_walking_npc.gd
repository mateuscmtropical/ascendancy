extends GutTest

const NPC_SCENE: PackedScene = preload("res://features/hub/walking_npc.tscn")
const BODY_SCENE: PackedScene = preload("res://art/characters/villager_female.gltf")
const FLOOR_HALF_SIZE: float = 20.0


func before_each() -> void:
	var region: NavigationRegion3D = NavigationRegion3D.new()
	var navigation_mesh: NavigationMesh = NavigationMesh.new()
	var corners: PackedVector3Array = PackedVector3Array(
		[
			Vector3(-FLOOR_HALF_SIZE, 0, -FLOOR_HALF_SIZE),
			Vector3(FLOOR_HALF_SIZE, 0, -FLOOR_HALF_SIZE),
			Vector3(FLOOR_HALF_SIZE, 0, FLOOR_HALF_SIZE),
			Vector3(-FLOOR_HALF_SIZE, 0, FLOOR_HALF_SIZE),
		]
	)

	navigation_mesh.vertices = corners
	navigation_mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = navigation_mesh
	add_child_autofree(region)

	# Mapa de navegação sincroniza em segundo plano (~4 frames).
	await wait_physics_frames(10)


func test_route_index_wraps_to_start() -> void:
	assert_eq(WalkingNpc.next_route_index(0, 3), 1)
	assert_eq(WalkingNpc.next_route_index(2, 3), 0)


func test_talk_turns_alternate_between_the_two_speakers() -> void:
	assert_true(WalkingNpc.is_talk_turn(1.0, 4.0, true), "first speaker talks in the first turn")
	assert_false(WalkingNpc.is_talk_turn(1.0, 4.0, false), "the other listens")
	assert_false(WalkingNpc.is_talk_turn(5.0, 4.0, true), "then the first one listens")
	assert_true(WalkingNpc.is_talk_turn(5.0, 4.0, false), "and the other talks")


func test_patrol_npc_walks_toward_next_point() -> void:
	var npc: WalkingNpc = _spawn_walker(PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0)]), 2.0)

	await wait_physics_frames(60)

	assert_between(npc.global_position.x, 1.0, 2.2, "about one second of walking at 2 m/s")
	assert_almost_eq(npc.global_position.z, 0.0, 0.05)


func test_faster_walker_takes_faster_steps() -> void:
	var stroller: WalkingNpc = _spawn_walker(
		PackedVector3Array([Vector3.ZERO, Vector3(10, 0, 0)]), 1.03
	)
	var hurried: WalkingNpc = _spawn_walker(
		PackedVector3Array([Vector3(0, 0, 5), Vector3(10, 0, 5)]), 1.4
	)
	var stroller_player: AnimationPlayer = stroller.get_node("CharacterModel/AnimationPlayer")
	var hurried_player: AnimationPlayer = hurried.get_node("CharacterModel/AnimationPlayer")

	assert_almost_eq(stroller_player.speed_scale, 1.0, 0.01, "the clip's own speed, its own pace")
	assert_almost_eq(hurried_player.speed_scale, 1.4 / WalkingNpc.WALK_CLIP_SPEED, 0.01)


func test_patrol_npc_pauses_on_arrival_then_turns_back() -> void:
	var npc: WalkingNpc = _spawn_walker(PackedVector3Array([Vector3.ZERO, Vector3(2, 0, 0)]), 2.0)
	var paused_position: Vector3

	npc.pause_seconds = 1.0
	await wait_physics_frames(60)
	paused_position = npc.global_position
	await wait_physics_frames(20)

	assert_almost_eq(
		npc.global_position.distance_to(paused_position), 0.0, 0.01, "still while paused"
	)

	await wait_physics_frames(60)

	assert_lt(npc.global_position.x, paused_position.x - 0.3, "walks back toward the first point")


func test_walkers_on_collision_course_keep_apart() -> void:
	var east_walker: WalkingNpc = _spawn_walker(
		PackedVector3Array([Vector3(-4, 0, 0), Vector3(4, 0, 0)]), 1.3
	)
	var west_walker: WalkingNpc = _spawn_walker(
		PackedVector3Array([Vector3(4, 0, 0), Vector3(-4, 0, 0)]), 1.3
	)
	var closest_distance: float = INF

	for frame in 240:
		await wait_physics_frames(1)
		closest_distance = minf(
			closest_distance, east_walker.global_position.distance_to(west_walker.global_position)
		)

	assert_gt(closest_distance, 0.55, "capsules (r=0.3) never overlap")
	assert_gt(east_walker.global_position.x, 2.0, "east walker got past")


func test_standing_npc_does_not_move() -> void:
	var npc: WalkingNpc = NPC_SCENE.instantiate()

	npc.body_scene = BODY_SCENE
	npc.activity = WalkingNpc.Activity.STAND
	npc.position = Vector3(3, 0, 4)
	add_child_autofree(npc)
	await wait_physics_frames(10)

	assert_false(npc.is_physics_processing())
	assert_eq(npc.global_position, Vector3(3, 0, 4))


func test_chatting_npc_smiles_now_and_then() -> void:
	var npc: WalkingNpc = NPC_SCENE.instantiate()
	var face: FaceAnimator

	npc.body_scene = BODY_SCENE
	npc.activity = WalkingNpc.Activity.STAND
	npc.smile_every_seconds = 0.2
	add_child_autofree(npc)
	face = npc.find_child("FaceAnimator", true, false) as FaceAnimator
	await wait_seconds(0.3)
	face.advance(0.5)

	assert_gt(face.weight_of(&"smile"), 0.5, "smiling after the first beat")


func test_animation_steps_grow_with_distance() -> void:
	assert_eq(CharacterModel.animation_step_for(5.0), 0.0, "near: every frame")
	assert_almost_eq(CharacterModel.animation_step_for(25.0), 1.0 / 30.0, 0.0001)
	assert_almost_eq(CharacterModel.animation_step_for(60.0), 1.0 / 15.0, 0.0001)
	assert_eq(CharacterModel.animation_step_for(200.0), INF, "hidden: no animation")


func test_townsfolk_body_is_cut_from_afar() -> void:
	var npc: WalkingNpc = _spawn_walker(PackedVector3Array([Vector3.ZERO, Vector3(2, 0, 0)]), 1.0)
	## O cristal do carma tem a própria distância (KarmaCrystal.SHOWN_UP_TO): não é corpo.
	var meshes: Array[Node] = npc.find_children("*", "GeometryInstance3D", true, false).filter(
		func(mesh: Node) -> bool: return not mesh is KarmaCrystal
	)

	await wait_physics_frames(2)

	assert_gt(meshes.size(), 0)

	for mesh in meshes:
		assert_eq((mesh as GeometryInstance3D).visibility_range_end, CharacterModel.HIDE_DISTANCE)


func test_closest_still_neighbor_skips_itself_and_whoever_is_too_far() -> void:
	var npc: WalkingNpc = _spawn_stander(Vector3.ZERO, &"ual1/Idle")
	var near: WalkingNpc = _spawn_stander(Vector3(1.5, 0, 0), &"ual1/Idle")
	var far: WalkingNpc = _spawn_stander(Vector3(0, 0, 4.0), &"ual1/Idle")
	var everyone: Array[Node] = [npc, near, far]

	assert_eq(WalkingNpc.closest_still_neighbor(npc, everyone, 2.6), near)
	assert_null(WalkingNpc.closest_still_neighbor(far, everyone, 2.6))


func test_walker_stopping_beside_someone_turns_to_them_and_chats() -> void:
	var walker: WalkingNpc = _spawn_walker(
		PackedVector3Array([Vector3.ZERO, Vector3(3, 0, 0)]), 2.0
	)
	var listener: WalkingNpc = _spawn_stander(Vector3(3.0, 0, 1.8), &"ual1/Idle")
	var model: CharacterModel = walker.get_node("CharacterModel")
	var to_listener: Vector3

	await wait_physics_frames(150)
	to_listener = listener.global_position - walker.global_position

	assert_eq(model.current_animation(), WalkingNpc.CHAT_ANIMATION)
	assert_almost_eq(
		angle_difference(walker.rotation.y, atan2(to_listener.x, to_listener.z)), 0.0, 0.15
	)


func test_standing_townsfolk_fidget_and_sitters_keep_their_pose() -> void:
	var stander: WalkingNpc = _spawn_stander(Vector3.ZERO, &"ual1/Idle")
	var sitter: WalkingNpc = _spawn_stander(Vector3(3, 0, 0), &"ual1/Sitting_Idle")

	# Sem tela o VisibleOnScreenEnabler3D desliga o modelo; aqui ele fica ligado.
	await wait_process_frames(2)
	stander.get_node("CharacterModel").process_mode = Node.PROCESS_MODE_ALWAYS
	sitter.get_node("CharacterModel").process_mode = Node.PROCESS_MODE_ALWAYS
	await wait_seconds(WalkingNpc.FIRST_FIDGET_SECONDS * 1.4)

	assert_false(_accents_of(stander).gestures.is_resting(), "first gesture already playing")
	assert_null(_accents_of(sitter), "sitting pose is left alone")


func test_pauses_vary_around_the_asked_length() -> void:
	var walker: WalkingNpc = _spawn_walker(
		PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0)]), 2.0
	)
	var pauses: Dictionary[float, bool] = {}

	await wait_physics_frames(2)

	for arrival in 6:
		walker._arrive_at_target()
		pauses[walker._pause_left] = true
		assert_between(walker._pause_left, 5.0 * 0.7, 5.0 * 1.3)

	assert_gt(pauses.size(), 1, "not every pause is the same")


func _accents_of(npc: WalkingNpc) -> BodyAccents:
	var skeleton: Skeleton3D = npc.get_node("CharacterModel/Body/Armature/Skeleton3D")

	for child in skeleton.get_children():
		if child is BodyAccents:
			return child

	return null


func _spawn_stander(at: Vector3, animation: StringName) -> WalkingNpc:
	var npc: WalkingNpc = NPC_SCENE.instantiate()

	npc.body_scene = BODY_SCENE
	npc.activity = WalkingNpc.Activity.STAND
	npc.idle_animation = animation
	npc.position = at
	add_child_autofree(npc)

	return npc


func _spawn_walker(route: PackedVector3Array, speed: float) -> WalkingNpc:
	var npc: WalkingNpc = NPC_SCENE.instantiate()

	npc.body_scene = BODY_SCENE
	npc.route = route
	npc.walk_speed = speed
	npc.pause_seconds = 5.0
	add_child_autofree(npc)

	return npc


## Quem reza ficava ajoelhado 4 s e de pé para sempre.
func test_who_kneels_stays_on_the_ground() -> void:
	var npc: WalkingNpc = _still_npc(&"ual1/Fixing_Kneeling")

	for step in 100:
		npc._model._process(0.1)
		assert_lt(
			npc._model.skeleton().get_bone_global_pose(1).origin.y, 0.62, "at %.1f s" % (step * 0.1)
		)


func test_who_reaps_reaps_again_after_a_breather() -> void:
	var npc: WalkingNpc = _still_npc(&"ual2/Farm_Harvest")

	for step in 30:
		npc._model._process(0.1)

	await wait_seconds(WalkingNpc.BREATHER.y + 0.2)
	npc._model._process(0.5)
	assert_between(npc._model.animation_seconds(), 0.4, 1.2, "bending again")


func _still_npc(idle: StringName) -> WalkingNpc:
	var npc: WalkingNpc = NPC_SCENE.instantiate()
	var camera: Camera3D = add_child_autofree(Camera3D.new())

	npc.activity = WalkingNpc.Activity.STAND
	npc.idle_animation = idle
	npc.body_scene = BODY_SCENE
	add_child_autofree(npc)
	camera.position = Vector3(0.0, 1.5, 4.0)
	camera.make_current()

	return npc


func test_stationary_avoidance_stops_the_stride_then_allows_recovery() -> void:
	var walker := _spawn_walker(PackedVector3Array([Vector3.ZERO, Vector3.RIGHT * 8.0]), 1.03)
	var player: AnimationPlayer = walker.get_node("CharacterModel/AnimationPlayer")
	for step in 30:
		walker._move_with_safe_velocity(Vector3.ZERO)
	assert_almost_eq(player.speed_scale, 0.0, 0.001)
	for step in 30:
		walker._move_with_safe_velocity(Vector3.RIGHT * 1.03)
	assert_almost_eq(player.speed_scale, 1.0, 0.01)
