extends GutTest
## O trigal de Westfold: onde nasce trigo e onde não, o moinho cujos cestos levam à fenda do elo, os
## espantalhos que só andam de noite e sem ninguém olhando, e o Linkmite que se vira ao bater.

const STEP: float = 1.0 / 60.0

var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func test_wheat_grows_in_the_plots_and_not_on_road_halt_or_yard() -> void:
	var posts: Array[Vector2] = ThresherField.posts()
	var bare: Array[Vector2] = [
		WestfoldSite.MILL, WestfoldSite.HALT, WestfoldSite.SHARD, WestfoldSite.LANE[1]
	]

	assert_eq(posts.size(), ThresherField.COUNT, "um espantalho por talhão grande")
	assert_eq(
		posts.map(func(at: Vector2) -> float: return WestfoldSite.wheat_share(at.x, at.y)).min(),
		1.0
	)
	assert_eq(
		bare.map(func(at: Vector2) -> float: return WestfoldSite.wheat_share(at.x, at.y)).max(), 0.0
	)


func test_nothing_of_the_forest_stands_in_the_field() -> void:
	for at in ThresherField.posts() + [WestfoldSite.MILL, WestfoldSite.SHARD]:
		assert_true(_terrain.is_road_at(at.x, at.y, 1.0), "%s fica livre de árvore e pedra" % at)


func test_no_crater_opens_under_glasshaven_or_the_link() -> void:
	var town: WildsClearing = _terrain.clearing
	var street: Vector2 = GlasshavenSite.GATE + Vector2(0.0, -40.0)

	assert_lte(WildsTownEdge._room_at(town, street.x, street.y), 0.0)
	assert_lte(WildsTownEdge._room_at(town, WestfoldSite.MILL.x, WestfoldSite.MILL.y), 0.0)
	assert_gt(WildsTownEdge._room_at(town, WestfoldSite.HALT.x, WestfoldSite.HALT.y), 20.0)


func test_wheat_tufts_stand_in_a_plot_and_leave_the_road_to_the_grass() -> void:
	var post: Vector2 = ThresherField.posts()[0]
	var corner: Vector2 = (post / WildsGrass.TILE_SIZE).floor() * WildsGrass.TILE_SIZE
	var samples: PackedVector2Array = WheatTufts.samples_in(corner, _terrain.clearing, 0)
	var grid: Vector2 = (post - corner) / WildsChunk.CELL

	assert_gt(WheatTufts.at(samples, grid, 1.0).x, 1.0, "trigo alto no meio do talhão")
	assert_eq(WheatTufts.at(samples, grid, 0.5), Vector2.ZERO, "na beira da estrada, relva")
	assert_true(WheatTufts.samples_in(Vector2.ZERO, _terrain.clearing, 0).is_empty())
	assert_true(WheatTufts.samples_in(corner, _terrain.clearing, 1).is_empty(), "só no andar 1")


func test_baskets_pass_the_gallery_and_the_crack_level() -> void:
	var low: Vector3 = Westfold.HUB + MillSails.pin_at(-PI * 0.5)
	var side: Vector3 = Westfold.HUB + MillSails.pin_at(0.0)
	var sails: MillSails = MillSails.new(Westfold.MODELS)

	add_child_autofree(sails)
	assert_almost_eq(low.y - MillSails.FLOOR_DROP, 14.2, 0.1, "o piso raspa a galeria")
	assert_almost_eq(side.y - MillSails.FLOOR_DROP, 26.4, 1.0, "e chega à altura da fenda")
	sails.turn_to(1.1)

	for basket in sails.baskets:
		assert_eq(basket.rotation, Vector3.ZERO, "o cesto não inclina")


func test_the_way_to_the_crown_has_floor_and_room_all_along() -> void:
	var farm: Westfold = Westfold.new(_terrain.height_at, null, autofree(Node3D.new()))
	var trouble: Array[String] = []

	add_child_autofree(farm)
	await wait_physics_frames(3)

	for piece: String in ["mill", "link_stair"]:
		for spot in _steps_of(farm._plan[piece]["way"]):
			var problem: String = _problem_at(farm, spot)

			if not problem.is_empty():
				trouble.append("%s %s %s" % [piece, spot.snappedf(0.1), problem])

	assert_eq(str(trouble.slice(0, 12)), "[]", "%d pontos" % trouble.size())


func test_the_hero_rides_a_basket_up() -> void:
	var sails: MillSails = MillSails.new(Westfold.MODELS)
	var rider: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	rider.add_child(shape)
	add_child_autofree(sails)
	add_child_autofree(rider)
	sails.turn_to(-PI * 0.25)
	rider.position = sails.baskets[0].position + Vector3.DOWN * (MillSails.FLOOR_DROP - 0.05)

	var start: float = rider.position.y

	for _tick in 240:
		await get_tree().physics_frame
		rider.velocity.y = 0.0 if rider.is_on_floor() else rider.velocity.y - 9.8 * STEP
		rider.move_and_slide()

	var floor_height: float = sails.baskets[0].position.y - MillSails.FLOOR_DROP

	assert_almost_eq(rider.position.y, floor_height, 0.25, "sobe em cima do cesto")
	assert_gt(rider.position.y - start, 2.0, "e subiu de verdade")
	assert_almost_eq(rider.position.x, sails.baskets[0].position.x, 0.4, "sem escorregar dele")


func test_a_scarecrow_is_straw_by_day_and_sees_far_by_night() -> void:
	var tactics: ThresherTactics = ArmorTactics.of_role(ThresherTactics.ROLE) as ThresherTactics
	var sky: DayNightCycle = autofree(DayNightCycle.new())

	assert_not_null(tactics)
	tactics.sky = sky
	sky._lamp_amount = 0.0
	assert_eq(tactics.sight(Creature.Species.THRESHER), 0.0)
	sky._lamp_amount = 1.0
	assert_eq(tactics.sight(Creature.Species.THRESHER), ThresherTactics.SIGHT)


func test_a_thresher_walks_only_unseen_and_fights_up_close() -> void:
	var camera: Camera3D = Camera3D.new()
	var prey: Node3D = Node3D.new()
	var thresher: Creature = _beast(Creature.Species.THRESHER, ThresherTactics.ROLE)
	var tactics: ThresherTactics = thresher.tactics as ThresherTactics
	var sky: DayNightCycle = autofree(DayNightCycle.new())

	sky._lamp_amount = 1.0
	tactics.sky = sky
	add_child_autofree(camera)
	add_child_autofree(prey)
	add_child_autofree(thresher)
	thresher.prey = prey
	thresher.global_position = Vector3(0.0, 0.0, 14.0)
	thresher._mood = Creature.Mood.HUNT
	camera.make_current()
	camera.look_at_from_position(Vector3(0.0, 1.6, -2.0), Vector3(0.0, 1.2, 14.0))
	_run(thresher, 60)
	assert_eq(thresher.global_position.z, 14.0, "olhado, não dá um passo")

	camera.look_at_from_position(Vector3(0.0, 1.6, -2.0), Vector3(0.0, 1.2, -20.0))
	_run(thresher, 60)
	assert_lt(thresher.global_position.z, 11.0, "sem ninguém olhando, vem")

	camera.look_at_from_position(Vector3(0.0, 1.6, -2.0), Vector3(0.0, 1.2, 14.0))
	thresher.global_position = Vector3(0.0, 0.0, 3.0)
	_run(thresher, 5)
	assert_true(tactics.is_fighting(), "perto, larga o disfarce mesmo olhado")


func test_a_linkmite_that_rolls_into_iron_lies_on_its_back() -> void:
	await _roll_into_iron(0.0)


## O herói que sai de lado o faz bater torto: ele escorregava pelo ferro e nunca virava.
func test_a_linkmite_that_grazes_the_iron_lies_on_its_back_too() -> void:
	await _roll_into_iron(deg_to_rad(35.0))


func _roll_into_iron(slant: float) -> void:
	var prey: Node3D = Node3D.new()
	var mite: Creature = _beast(Creature.Species.LINKMITE, LinkmiteTactics.ROLE)
	var tactics: LinkmiteTactics = mite.tactics as LinkmiteTactics
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = Vector3(12.0, 6.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0.0, 1.0, 6.0)
	wall.rotation.y = slant
	add_child_autofree(wall)
	add_child_autofree(prey)
	add_child_autofree(mite)
	mite.prey = prey
	prey.global_position = Vector3(0.0, 0.0, 9.0)
	mite._mood = Creature.Mood.HUNT
	tactics._wait = 0.0
	assert_true(tactics.has_shield(), "de pé, a casca segura")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_run(mite, 1)
	assert_true(tactics.is_balled(), "de longe, fecha-se em roda")
	_run(mite, 150)
	assert_true(tactics.is_flipped(mite), "bateu no ferro e virou")
	assert_true(mite.is_stunned())
	assert_false(tactics.has_shield(), "de barriga para cima não tem casca")


func test_the_miller_asks_for_the_late_harvest() -> void:
	var farm: Westfold = Westfold.new(_terrain.height_at, null, autofree(Node3D.new()))

	add_child_autofree(farm)
	assert_not_null(farm.get_node_or_null(^"Miller"))
	assert_true(QuestCatalog.counts(QuestCatalog.Quest.HARVEST, Creature.Species.THRESHER))
	assert_eq(farm.beast_pens(_terrain.height_at).size(), ThresherField.COUNT + 1)


func test_wheat_reads_as_gold_and_the_yard_as_earth() -> void:
	var post: Vector2 = ThresherField.posts()[0]
	var gold: Color = WestfoldSite.painted(post.x, post.y, Color(0.3, 0.45, 0.15))
	var yard: Color = WestfoldSite.painted(WestfoldSite.MILL.x, WestfoldSite.MILL.y, Color.GREEN)

	assert_gt(gold.r, gold.g)
	assert_gt(yard.a, 0.5, "terra batida")


func _beast(species: Creature.Species, role: String) -> Creature:
	var beast: Creature = Creature.new()

	beast.species = species
	beast.tactics = ArmorTactics.of_role(role)
	beast.is_varied = false
	beast.set_physics_process(false)

	return beast


func _run(beast: Creature, ticks: int) -> void:
	beast.set_physics_process(false)

	for _tick in ticks:
		beast._physics_process(STEP)


func test_a_piece_is_never_hidden_between_its_near_and_far_models() -> void:
	for row: Array in [[Westfold.MODELS, "link"], [Glasshaven.MODEL_PATH, "arch_house"]]:
		var piece: Node3D = add_child_autofree(BuiltPiece.raise(row[0], row[1], true, 220.0))
		var far: MeshInstance3D = piece.get_node("Far")
		var near: MeshInstance3D = piece.find_children("*", "MeshInstance3D", true, false)[0]
		var shade: MeshInstance3D = piece.get_node("Shade")
		var size: Vector3 = near.get_aabb().size
		var reach: float = BuiltPiece.NEAR + Vector2(size.x, size.z).length() * 0.5

		_check_handoff(near, far, reach)
		assert_gt(far.visibility_range_end, reach)
		assert_eq(shade.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
		assert_true(shade.visibility_parent.is_empty(), "a sombra não pisca na troca de modelo")


func test_batched_bridges_and_fences_use_one_distance_decision_per_pair() -> void:
	var run: RoadsidePlan.Run = RoadsidePlan.runs()[0]
	var fence: Node3D = add_child_autofree(
		RoadsideRun.new(run, _terrain.height_at, Roadsides.RUN_SEEN)
	)
	var bridge: Node3D = add_child_autofree(ArchesBridge.new())

	for site: Node3D in [bridge, fence]:
		var batches: Array[Node] = site.find_children("*", "MultiMeshInstance3D", true, false)
		var reach: float = RoadsideRun.NEAR + run.reach

		if site == bridge:
			var span: float = ArchesGround.BRIDGE[0].distance_to(ArchesGround.BRIDGE[1])
			reach = ArchesSection.NEAR + roundf(span / ArchesBridge.SPAN) * ArchesBridge.SPAN * 0.5

		assert_gte(batches.size(), 6)
		assert_eq(batches.size() % 3, 0)

		for i in range(0, batches.size(), 3):
			var near: MultiMeshInstance3D = batches[i]
			var far: MultiMeshInstance3D = batches[i + 1]
			var shade: MultiMeshInstance3D = batches[i + 2]

			_check_handoff(near, far, reach)
			assert_eq(near.multimesh.instance_count, far.multimesh.instance_count)
			assert_eq(shade.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
			assert_true(shade.visibility_parent.is_empty())


func _check_handoff(near: GeometryInstance3D, far: GeometryInstance3D, reach: float) -> void:
	assert_eq(near.get_node_or_null(near.visibility_parent), far, "um único centro de distância")
	assert_eq(near.visibility_range_end, 0.0, "não há um segundo limite que possa abrir um buraco")
	assert_eq(far.visibility_range_fade_mode, GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED)
	assert_gt(far.visibility_range_begin_margin, 0.0)
	assert_almost_eq(far.visibility_range_begin + far.visibility_range_begin_margin, reach, 0.001)
	assert_almost_eq(
		far.visibility_range_begin - far.visibility_range_begin_margin, reach - 2.0, 0.001
	)


## O caminho gravado pelo construtor, de meio em meio metro, sem os dois pontos na terra.
func _steps_of(way: Array) -> Array[Vector3]:
	var curve: Curve3D = Curve3D.new()
	var found: Array[Vector3] = []

	for at: Array in way:
		if at[1] > 0.0:
			curve.add_point(Vector3(at[0], at[1], at[2]))

	for index in int(curve.get_baked_length() / 0.5):
		found.append(curve.sample_baked(index * 0.5))

	return found


func _problem_at(farm: Westfold, spot: Vector3) -> String:
	var space: PhysicsDirectSpaceState3D = farm.get_world_3d().direct_space_state
	var from: Vector3 = farm.to_global(spot + Vector3.UP * 0.9)
	var hit: Dictionary = space.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.8, 1)
	)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()

	if hit.is_empty():
		return "sem chão"

	body.radius = 0.3
	body.height = 1.3
	query.shape = body
	query.collision_mask = 1
	query.transform.origin = hit["position"] + Vector3.UP * 1.15

	return "" if space.intersect_shape(query, 1).is_empty() else "não cabe"
