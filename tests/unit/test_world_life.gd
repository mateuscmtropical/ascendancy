extends GutTest
## Testes da vida do mundo (features/life/): copas achadas nos pedaços e na vila, folhas caindo
## nas copas mais perto, borboletas no anel em volta do jogador e revoadas que cruzam o céu por
## cima dele e só saem de dia.

const TREE_FOOT: Vector3 = Vector3(10.0, 3.0, 20.0)


func test_trees_of_a_chunk_become_crowns_and_bushes_do_not() -> void:
	var crowns: TreeCrowns = TreeCrowns.new()
	var chunk: WildsChunk = _chunk_with(WildsFlora.Kind.OLD_TREE_WIDE, TREE_FOOT, 1.0)
	var bush_chunk: WildsChunk = _chunk_with(WildsFlora.Kind.BUSH, TREE_FOOT, 1.0)
	var found: int
	var crown: Vector4
	var expected: Vector3 = TreeCrowns.CROWN_BY_KIND[WildsFlora.Kind.OLD_TREE_WIDE]

	bush_chunk.coords = Vector2i(5, 5)
	crowns.add_chunk(chunk)
	crowns.add_chunk(bush_chunk)
	found = crowns.nearest(TREE_FOOT, 4, 30.0)
	crown = crowns.found_crown(0)

	assert_eq(crowns.crown_count(), 1, "só a árvore vira copa, a moita não")
	assert_eq(found, 1)
	assert_almost_eq(crown.y, TREE_FOOT.y + expected.x, 0.01, "folhas caem de cima do pé")
	assert_almost_eq(crown.w, expected.y, 0.01, "raio da copa da espécie")
	assert_eq(crowns.found_leaf(0), TreeCrowns.Leaf.OLD)


func test_crowns_follow_the_chunk_corner_and_the_plant_size() -> void:
	var crowns: TreeCrowns = TreeCrowns.new()
	var chunk: WildsChunk = _chunk_with(WildsFlora.Kind.BLOOM_TREE, TREE_FOOT, 1.5)
	var corner: Vector3 = Vector3(-64.0, 0.0, 128.0)
	var crown: Vector4

	chunk.coords = Vector2i(-1, 2)
	crowns.add_chunk(chunk)
	crowns.nearest(corner + TREE_FOOT, 1, 5.0)
	crown = crowns.found_crown(0)

	assert_almost_eq(crown.x, corner.x + TREE_FOOT.x, 0.01)
	assert_almost_eq(crown.z, corner.z + TREE_FOOT.z, 0.01)
	assert_almost_eq(crown.w, TreeCrowns.CROWN_BY_KIND[WildsFlora.Kind.BLOOM_TREE].y * 1.5, 0.01)
	assert_eq(crowns.found_leaf(0), TreeCrowns.Leaf.PETAL_PINK)


func test_an_unloaded_chunk_takes_its_crowns_away() -> void:
	var crowns: TreeCrowns = TreeCrowns.new()
	var chunk: WildsChunk = _chunk_with(WildsFlora.Kind.APPLE_TREE, TREE_FOOT, 1.0)

	crowns.add_chunk(chunk)
	crowns.remove_chunk(chunk.coords)

	assert_eq(crowns.crown_count(), 0)
	assert_eq(crowns.nearest(TREE_FOOT, 3, 50.0), 0)


func test_nearest_keeps_the_closest_crowns_within_reach() -> void:
	var crowns: TreeCrowns = TreeCrowns.new()
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var plants: PackedFloat32Array = PackedFloat32Array()
	var distances: Array[float] = [3.0, 40.0, 8.0, 15.0, 70.0, 1.0]
	var found: int
	var found_distances: Array[float] = []

	for distance in distances:
		WildsFlora.append_transform(plants, Vector3(distance, 0.0, 0.5), 0.0, Vector3.ONE)

	chunk.flora[WildsFlora.Kind.BROADLEAF_ROUND] = plants
	crowns.add_chunk(chunk)
	found = crowns.nearest(Vector3(0.0, 0.0, 0.5), 3, 50.0)

	for index in found:
		found_distances.append(crowns.found_crown(index).x)

	found_distances.sort()
	assert_eq(found, 3)
	assert_eq(found_distances, [1.0, 3.0, 8.0], "as três mais perto, nada além do alcance")
	assert_eq(crowns.nearest(Vector3(0.0, 0.0, 0.5), 10, 50.0), 5, "a de 70 m fica de fora")


func test_town_trees_are_read_from_their_model_and_palms_are_skipped() -> void:
	var crowns: TreeCrowns = TreeCrowns.new()
	var trees: Node3D = Node3D.new()
	var bloom: Node3D = Node3D.new()
	var palm: Node3D = Node3D.new()

	bloom.scene_file_path = "res://art/town/trees/tree_bloom_2.gltf"
	bloom.position = Vector3(4.0, 0.3, 4.0)
	palm.scene_file_path = "res://art/town/palm_9.gltf"
	trees.add_child(bloom)
	trees.add_child(palm)
	add_child_autofree(trees)
	crowns.add_town_trees(trees)

	assert_eq(crowns.crown_count(), 1, "palmeira não solta folha")
	assert_eq(crowns.nearest(Vector3.ZERO, 2, 20.0), 1)
	assert_eq(
		crowns.found_leaf(0), TreeCrowns.Leaf.PETAL_YELLOW, "ipê-amarelo solta pétala amarela"
	)


func test_leaf_emitters_hang_on_the_nearest_crowns_and_the_rest_stop() -> void:
	var leaves: LeafFall = LeafFall.new()
	var crowns: TreeCrowns = TreeCrowns.new()
	var chunk: WildsChunk = _chunk_with(WildsFlora.Kind.OLD_TREE_TALL, TREE_FOOT, 1.0)
	var emitter: GPUParticles3D
	var drop_height: float = TreeCrowns.CROWN_BY_KIND[WildsFlora.Kind.OLD_TREE_TALL].x

	crowns.add_chunk(chunk)
	leaves.crowns = crowns
	add_child_autofree(leaves)
	leaves.hang_on_nearest_crowns(TREE_FOOT)
	emitter = leaves.emitter_at(0)

	assert_eq(leaves.active_emitter_count(), 1, "uma árvore, um emissor; os outros param")
	assert_almost_eq(emitter.global_position.x, TREE_FOOT.x, 0.01)
	assert_almost_eq(emitter.global_position.y, TREE_FOOT.y + drop_height, 0.01, "embaixo da copa")
	assert_between(drop_height, 2.0, 7.0, "folha não cai de alto demais nem de dentro do chão")

	leaves.hang_on_nearest_crowns(TREE_FOOT + Vector3(500.0, 0.0, 0.0))
	assert_eq(leaves.active_emitter_count(), 0, "longe das árvores, nenhuma folha")


func test_butterfly_ring_points_stay_between_near_and_far() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var center: Vector3 = Vector3(30.0, 5.0, -12.0)
	var shortest: float = INF
	var longest: float = 0.0

	random.seed = 7

	for draw in 300:
		var flat: Vector3 = ButterflySwarm.ring_point(center, random) - center

		shortest = minf(shortest, Vector2(flat.x, flat.z).length())
		longest = maxf(longest, Vector2(flat.x, flat.z).length())

	assert_gte(shortest, ButterflySwarm.RING_NEAR - 0.01)
	assert_lte(longest, ButterflySwarm.RING_FAR + 0.01)
	assert_lt(ButterflySwarm.RING_FAR, ButterflySwarm.LEAVE_DISTANCE, "casa nova não é largada já")


func test_butterflies_settle_on_the_ground_around_the_focus() -> void:
	var swarm: ButterflySwarm = ButterflySwarm.new()
	var ground: StaticBody3D = _flat_ground(Vector3(0.0, 2.0, 0.0))

	add_child_autofree(ground)
	add_child_autofree(swarm)
	await wait_physics_frames(2)
	swarm.move_far_homes(Vector3(0.0, 2.0, 0.0))

	for index in ButterflySwarm.COUNT:
		var height: float = swarm.home_of(index).y - 2.0

		assert_true(swarm.has_home(index), "borboleta %d achou chão" % index)
		assert_between(
			height, ButterflySwarm.FLIGHT_HEIGHT.x - 0.01, ButterflySwarm.FLIGHT_HEIGHT.y + 0.01
		)


func test_far_butterflies_move_home_when_the_focus_walks_away() -> void:
	var swarm: ButterflySwarm = ButterflySwarm.new()
	var ground: StaticBody3D = _flat_ground(Vector3.ZERO)
	var walked_to: Vector3 = Vector3(150.0, 0.0, 0.0)

	add_child_autofree(ground)
	add_child_autofree(swarm)
	await wait_physics_frames(2)
	swarm.move_far_homes(Vector3.ZERO)
	swarm.move_far_homes(walked_to)

	for index in ButterflySwarm.COUNT:
		assert_lt(swarm.home_of(index).distance_to(walked_to), ButterflySwarm.LEAVE_DISTANCE)


func test_a_flock_crosses_high_above_the_focus_and_lands_out_of_sight() -> void:
	var flock: BirdFlock = BirdFlock.new()
	var center: Vector3 = Vector3(12.0, 4.0, -30.0)
	var closest: float = INF
	var steps: int = ceili(BirdFlock.HALF_PATH * 2.0 / BirdFlock.SPEED / 0.5) + 2

	add_child_autofree(flock)
	flock.launch_across(center)

	assert_true(flock.visible and flock.is_flying())
	assert_gt(flock.global_position.distance_to(center), BirdFlock.HALF_PATH * 0.9, "nasce longe")

	for step in steps:
		closest = minf(closest, flock.global_position.distance_to(center))
		flock.fly(0.5)

	assert_gte(flock.global_position.y - center.y, BirdFlock.ALTITUDE.x - 0.01, "voa alto")
	assert_lt(closest, 160.0, "passa perto o bastante para ser vista")
	assert_false(flock.is_flying(), "termina a travessia")
	assert_false(flock.visible, "some depois de passar")


func test_no_flock_and_no_butterflies_at_night() -> void:
	var night: DayNightCycle = DayNightCycle.new()
	var flock: BirdFlock = BirdFlock.new()
	var swarm: ButterflySwarm = ButterflySwarm.new()

	night.sunlight = 0.0
	flock.day_night = night
	swarm.day_night = night

	assert_false(flock.is_daytime())
	assert_false(swarm.is_daytime())
	night.sunlight = 1.0
	assert_true(flock.is_daytime())
	assert_true(swarm.is_daytime())
	night.free()
	flock.free()
	swarm.free()


func _chunk_with(kind: WildsFlora.Kind, foot: Vector3, size: float) -> WildsChunk:
	var chunk: WildsChunk = WildsChunk.new(Vector2i.ZERO)
	var plants: PackedFloat32Array = PackedFloat32Array()

	WildsFlora.append_transform(plants, foot, 0.4, Vector3.ONE * size)
	chunk.flora[kind] = plants

	return chunk


func _flat_ground(top: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(400.0, 1.0, 400.0)
	shape.shape = box
	shape.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(shape)
	body.position = top

	return body


func test_butterflies_never_cross_the_lens_and_stay_small() -> void:
	var found: RegExMatch = (
		RegEx
		. create_from_string("uniform float camera_clearance = ([0-9.]+);")
		. search(ButterflySwarm.SHADER.code)
	)
	var clearance: float = found.get_string(1).to_float() if found != null else 0.0

	assert_gte(clearance, 3.0, "gone within 3 m of the camera")
	assert_lte(ButterflySwarm.WING_SPAN, 0.15, "a real butterfly, not a sheet of paper")


func test_stationary_crown_queries_refresh_on_streaming_and_range_changes() -> void:
	var crowns: TreeCrowns = TreeCrowns.new()
	var chunk: WildsChunk = _chunk_with(WildsFlora.Kind.BROADLEAF_ROUND, TREE_FOOT, 1.0)
	var here: Vector3 = TREE_FOOT + Vector3.RIGHT * 5.0

	assert_eq(crowns.nearest(here, 4, 10.0), 0)
	crowns.add_chunk(chunk)
	assert_eq(crowns.nearest(here, 4, 10.0), 1)
	var shown: Vector4 = crowns.found_crown(0)
	assert_eq(crowns.nearest(here, 4, 10.0), 1)
	assert_eq(crowns.found_crown(0), shown)
	assert_eq(crowns.nearest(here, 4, 2.0), 0)
	assert_eq(crowns.nearest(here, 0, 10.0), 0)
	assert_eq(crowns.nearest(here, 2, 10.0), 1)
	crowns.remove_chunk(chunk.coords)
	assert_eq(crowns.nearest(here, 2, 10.0), 0)
