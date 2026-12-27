extends GutTest
## Work spread over frames or not done at all: world chunks raised off scene, travellers arriving
## one body per frame, villagers who stand still without footstep physics, the far lake's hole.

const NPC_SCENE: PackedScene = preload("res://features/hub/walking_npc.tscn")
const BODY_SCENE: PackedScene = preload("res://art/characters/villager_female.gltf")
const WORLD_SEED: int = 4242
const SETTLE_SECONDS: float = 30.0


func test_a_chunk_raised_in_steps_is_the_same_as_one_raised_at_once() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(WORLD_SEED)
	var chunk: WildsChunk = WildsChunkBuilder.build(terrain, Vector2i(3, -4))
	var whole: WildsChunkView = autofree(WildsChunkView.build(chunk))
	var slow: WildsChunkView = autofree(WildsChunkView.begin(chunk, WildsThinCrown.Use.WHOLE))
	var steps: int = 1

	while not slow.raise_one():
		steps += 1

	assert_gt(steps, chunk.flora.size(), "each kind of plant is a step of its own")
	assert_eq(_shape_of(slow), _shape_of(whole))


func test_a_chunk_enters_the_scene_only_when_whole() -> void:
	var streamer: WildsStreamer = _open_world()
	var seen: Array[int] = []

	streamer.chunk_loaded.connect(
		func(_chunk: WildsChunk, view: WildsChunkView) -> void: seen.append(view._unraised.size())
	)
	await wait_until(func() -> bool: return streamer._raising != null, SETTLE_SECONDS)

	assert_false(streamer.is_settled())
	assert_null(streamer._raising.get_parent(), "off the scene while it is raised")

	await wait_until(streamer.is_settled, SETTLE_SECONDS)

	assert_gt(seen.size(), 0)
	assert_eq(seen.max(), 0, "nothing left to raise")


func test_a_half_raised_chunk_is_dropped_on_a_teleport_and_comes_back() -> void:
	var streamer: WildsStreamer = _open_world()
	var side: int = streamer.view_radius * 2 + 1

	await wait_until(func() -> bool: return streamer._raising != null, SETTLE_SECONDS)
	streamer.load_around(streamer.focus.global_position)

	assert_null(streamer._raising)

	await wait_until(streamer.is_settled, SETTLE_SECONDS)

	assert_eq(streamer.loaded_chunk_count(), side * side)


func test_villager_who_stands_still_has_no_footstep_physics() -> void:
	var standing: WalkingNpc = _villager(WalkingNpc.Activity.STAND)
	var walking: WalkingNpc = _villager(WalkingNpc.Activity.PATROL)

	assert_false(standing.get_node(^"Footsteps").is_physics_processing())
	assert_true(walking.get_node(^"Footsteps").is_physics_processing())
	assert_false((walking.get_node(^"Footsteps/GroundProbe") as RayCast3D).enabled)


func test_villager_on_a_beat_still_steps_on_the_ground_under_him() -> void:
	var walker: BeatWalker = BeatWalker.new_walker(BeatWalker)
	var steps: FootstepPlayer
	var planks: StaticBody3D = _planks()

	walker.body_scene = BODY_SCENE
	walker.ground = func(_x: float, _z: float) -> float: return 0.0
	walker.beat = PackedVector2Array([Vector2(0.0, 6.0), Vector2.ZERO])
	add_child_autofree(planks)
	add_child_autofree(walker)
	steps = walker.get_node(^"Footsteps")
	watch_signals(steps)
	await wait_physics_frames(60)

	assert_signal_emitted(steps, "stepped")
	assert_eq(steps.stream, FootstepPlayer.STEP_SOUNDS[GroundSurface.Kind.WOOD])


func _open_world() -> WildsStreamer:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var focus: Node3D = add_child_autoqfree(Node3D.new())

	streamer.view_radius = 2
	streamer.open_world(WORLD_SEED)
	focus.global_position = Wilds.find_spawn(streamer.terrain)
	streamer.focus = focus
	streamer.load_around(focus.global_position)

	return streamer


## Every node under view, in order: class, instance count and visibility range.
func _shape_of(view: WildsChunkView) -> PackedStringArray:
	var shape: PackedStringArray = []

	for node: Node in view.find_children("*", "", true, false):
		var group: MultiMeshInstance3D = node as MultiMeshInstance3D
		var count: int = group.multimesh.instance_count if group != null else -1
		var reach: float = group.visibility_range_end if group != null else -1.0

		shape.append("%s %d %.2f" % [node.get_class(), count, reach])

	return shape


func _villager(activity: WalkingNpc.Activity) -> WalkingNpc:
	var npc: WalkingNpc = NPC_SCENE.instantiate()

	npc.body_scene = BODY_SCENE
	npc.activity = activity
	npc.route = PackedVector3Array([Vector3.ZERO, Vector3(5.0, 0.0, 0.0)])
	add_child_autofree(npc)

	return npc


func _planks() -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20.0, 0.2, 20.0)
	shape.position.y = -0.1
	body.add_child(shape)
	body.set_meta(GroundSurface.META_NAME, GroundSurface.Kind.WOOD)

	return body
