extends GutTest
## Os três postos de vigia: a muralha fecha e dá para andar a volta toda em cima dela, o tomado tem
## brechas, a escada leva ao farol, o fogo aceso fica guardado e conta para a missão, e ninguém da
## guarnição está dentro de uma parede.

const SEED: int = 7
const SAVE: String = "user://test_watch_post.cfg"
## A escada da torre por fora, do pé ao alto, nos eixos dela (tools_src/post_works.py, keep).
const STAIR: Array[Vector3] = [
	Vector3(5.775, 0.0, 4.6),
	Vector3(5.775, 5.67, -5.775),
	Vector3(-5.775, 11.33, -5.775),
	Vector3(-5.775, 17.0, 3.2),
]
const STEP: float = 0.5
## O meio do passeio do muro.
const WALKWAY: float = 56.1

var _terrain: WildsTerrain
var _kept_path: String


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED, 0, null)


func before_each() -> void:
	_kept_path = BossLedger.path
	BossLedger.path = SAVE
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	BossLedger.path = _kept_path


func test_the_wall_leaves_no_gap_between_its_pieces() -> void:
	var held: Array[Array] = WatchPost.runs(false)

	for side in 4:
		var out: Vector3 = Vector3(0.0, 0.0, WildsPostLayout.WALL).rotated(
			Vector3.UP, PI * 0.5 * side
		)
		var covered: float = 0.0

		for run in held:
			var where: Transform3D = run[1]
			var is_here: bool = absf((where.origin - out).dot(out.normalized())) < 0.1

			if is_here and run[0] in ["post_wall", "post_wall_open"]:
				covered += WatchPost.RUN * where.basis.x.length()
			elif is_here and (run[0] as String).begins_with("post_gate"):
				covered += WatchPost.GATE_HALF * 2.0

		assert_almost_eq(covered, WatchPost.REACH * 2.0, 0.05, "side %d" % side)

	assert_eq(held.filter(_is.bind("post_tower")).size(), 4)
	assert_eq(held.filter(_is.bind("post_stair")).size(), WatchPost.STAIRS.size())
	assert_eq(held.filter(_is.bind("post_wall_broken")).size(), 0)
	assert_eq(
		WatchPost.runs(true).filter(_is.bind("post_wall_broken")).size(), WatchPost.FALLEN.size()
	)


func test_the_whole_wall_can_be_walked_and_the_stair_reaches_the_beacon() -> void:
	var post: WatchPost = await _stand(WildsPlace.Kind.POST)
	var last: float = 0.2

	for side in 4:
		for meter in range(-52, 53, 2):
			var at: Vector3 = Vector3(meter, 0.0, WALKWAY).rotated(Vector3.UP, PI * 0.5 * side)

			assert_almost_eq(
				_floor_under(post, at, 6.4), WatchPost.WALK, 0.15, "%d:%d" % [side, meter]
			)

	for index in range(1, STAIR.size()):
		for share in range(1, 21):
			var at: Vector3 = STAIR[index - 1].lerp(STAIR[index], share / 20.0)
			var height: float = _floor_under(post, at + _keep(), at.y + 1.8)

			assert_between(height - last, -0.35, STEP, "%d:%d" % [index, share])
			last = height

	assert_almost_eq(last, WatchPost.TOP, 0.1)


func test_a_lit_beacon_stays_lit_and_is_kept() -> void:
	var post: WatchPost = await _stand(WildsPlace.Kind.POST)
	var log_book: QuestLog = add_child_autofree(QuestLog.new())

	assert_false(post.beacon.is_lit)
	log_book.accept(QuestCatalog.Quest.FIRES)
	post.beacon.give.used.emit()
	assert_true(post.beacon.is_lit)
	assert_eq(log_book.progress_of(QuestCatalog.Quest.FIRES), 1)
	post.beacon.light()
	assert_eq(log_book.progress_of(QuestCatalog.Quest.FIRES), 1, "only once")
	assert_true(PostBeacon.was_lit(post.place.name.to_snake_case()))
	assert_true((await _stand(WildsPlace.Kind.POST)).beacon.is_lit, "after loading the game")


func test_the_three_posts_have_a_beacon_and_different_names() -> void:
	var names: Dictionary = {}

	for place in WatchPost.posts_among(_terrain.clearing.pads.places):
		names[place.name] = true
		assert_eq(place.levels.size(), 1, "one flat floor")
		assert_true(place.layout is WildsPostLayout)

	assert_eq(names.size(), 3)


func test_no_soldier_stands_inside_a_building() -> void:
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.POST)
	var layout: WildsPostLayout = place.layout as WildsPostLayout
	var gate: Vector2 = WildsPlacePlan.side_toward(place, Vector2.ZERO)
	var spots: Array[Vector2] = PostGarrison.SENTRIES + PostGarrison.DRILL

	spots.append(PostGarrison.OFFICER)
	spots.append(Vector2(WatchPost.CAPTAIN_AT.z, WatchPost.CAPTAIN_AT.x))

	for half in PostGarrison.BEATS:
		for meter in range(-46, 47, 2):
			(
				spots
				. append_array(
					[
						Vector2(half, meter),
						Vector2(-half, meter),
						Vector2(meter, half),
						Vector2(meter, -half),
					]
				)
			)

	for spot in spots:
		assert_eq(
			layout.spot(spot.y, spot.x).round(), PostGarrison.spot_at(place, gate, spot).round()
		)
		assert_gt(layout.house_distance(layout.spot(spot.y, spot.x)), 0.2, str(spot))


func test_nothing_loose_stands_in_a_building_or_on_the_road() -> void:
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.POST)
	var layout: WildsPostLayout = place.layout as WildsPostLayout

	for piece in layout.pieces:
		assert_gt(layout.house_distance(piece[1]), 0.2, str(piece))
		assert_gt(absf((piece[1] - place.center).dot(layout.spot(1.0, 0.0) - place.center)), 2.6)


func test_the_captain_asks_for_the_fires() -> void:
	var post: WatchPost = await _stand(WildsPlace.Kind.POST)

	post.post_captain(null)
	assert_not_null(post.get_node_or_null(QuestCatalog.QUESTS[QuestCatalog.Quest.FIRES]["npc"]))


func _stand(kind: WildsPlace.Kind) -> WatchPost:
	var post: WatchPost = WatchPost.new(WildsPlaceProbe.place_of(_terrain, kind), null)

	add_child_autofree(post)
	await wait_physics_frames(2)

	return post


static func _keep() -> Vector3:
	return Vector3(WildsPostLayout.KEEP.x, 0.0, WildsPostLayout.KEEP.y)


## A altura do piso debaixo de `at` (nos eixos do posto), olhando de `from` metros para baixo.
func _floor_under(post: WatchPost, at: Vector3, from: float) -> float:
	var top: Vector3 = post.to_global(Vector3(at.x, from, at.z))
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		top, top + Vector3.DOWN * (from + 2.0)
	)
	var hit: Dictionary = post.get_world_3d().direct_space_state.intersect_ray(query)

	return -INF if hit.is_empty() else post.to_local(hit["position"]).y


static func _is(run: Array, piece: String) -> bool:
	return run[0] == piece
