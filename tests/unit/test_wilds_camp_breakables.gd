extends GutTest
## The bandits' camp comes down with blows and magic (the owner, 21/12), stays down when its chunk
## comes back, and stands up again with the restored world.

const TENT: int = WildsOutlawParts.Part.TENT_RIDGE
const PALISADE: int = WildsOutlawParts.Part.PALISADE
const ROCK: int = WildsOutlawParts.Part.ROCK_LONG
const VIEW_RADIUS: int = 2
const SETTLE_SECONDS: float = 40.0

var _streamer: WildsStreamer
var _camp: WildsPlace


func before_each() -> void:
	_streamer = add_child_autoqfree(WildsStreamer.new())
	_streamer.view_radius = VIEW_RADIUS
	_streamer.open_world(Wilds.DEFAULT_SEED)
	await _go_to(WildsPlace.Kind.CAMP)


func after_each() -> void:
	Destruction.restore_world(get_tree())


func _go_to(kind: WildsPlace.Kind) -> void:
	var focus: Node3D = add_child_autoqfree(Node3D.new())
	var ground: Vector3

	_camp = WildsPlaceProbe.place_of(_streamer.terrain, kind)
	ground = Vector3(
		_camp.center.x, _streamer.terrain.height_at(_camp.center.x, _camp.center.y), _camp.center.y
	)
	focus.global_position = ground
	_streamer.focus = focus
	_streamer.load_around(ground)
	await wait_until(_streamer.is_settled, SETTLE_SECONDS)


func test_a_fireball_brings_down_the_tent_it_hits_in_pieces_of_its_own() -> void:
	var view: WildsChunkView = _view_with(TENT)
	var loose_before: int = Destruction.loose_piece_count()

	_strike(view, TENT, 400.0)

	assert_gt(_streamer.camp_breakables.gone_count(view.chunk.coords), 0)
	assert_false(_stands(view, TENT, 0), "its model left the scene")
	assert_gt(Destruction.loose_piece_count(), loose_before + 3, "planks and cloth fly")


func test_the_palisade_that_falls_no_longer_stops_the_hero() -> void:
	var view: WildsChunkView = _view_with(PALISADE)
	var boxes: int = view.places().box_count()

	_strike(view, PALISADE, 600.0)

	assert_lt(view.places().box_count(), boxes)


func test_a_weak_blow_brings_nothing_down() -> void:
	var view: WildsChunkView = _view_with(PALISADE)

	_strike(view, PALISADE, 30.0)

	assert_eq(_streamer.camp_breakables.gone_count(view.chunk.coords), 0)


func test_what_fell_is_still_down_when_the_chunk_comes_back() -> void:
	var view: WildsChunkView = _view_with(TENT)
	var again: WildsChunkView

	_strike(view, TENT, 400.0)
	again = autofree(WildsChunkView.build(view.chunk))
	_streamer.camp_breakables._on_chunk_loaded(view.chunk, again)

	assert_false(_stands(again, TENT, 0))


func test_the_restored_world_stands_the_camp_up_again() -> void:
	var view: WildsChunkView = _view_with(PALISADE)
	var boxes: int = view.places().box_count()

	_strike(view, PALISADE, 600.0)
	Destruction.restore_world(get_tree())
	_streamer.camp_breakables.flush_jobs()

	assert_eq(_streamer.camp_breakables.gone_count(view.chunk.coords), 0)
	assert_eq(view.places().box_count(), boxes)


func test_a_beast_or_a_bandit_never_wrecks_the_camp() -> void:
	var view: WildsChunkView = _view_with(TENT)
	var wolf: Creature = autofree(Creature.new())

	_strike(view, TENT, 400.0, wolf)

	assert_eq(_streamer.camp_breakables.gone_count(view.chunk.coords), 0)


func test_a_blow_that_brings_down_a_lot_throws_fewer_shards_of_each() -> void:
	var blow: WildsCampBreakables.Blow = WildsCampBreakables.Blow.new()

	blow.felled = 1
	assert_eq(blow.shards_each(), WildsCampWreck.MAX_SHARDS)
	blow.felled = 60
	assert_eq(blow.shards_each(), WildsCampBreakables.MIN_SHARDS)


## The post the bandits took is made of the parts every place uses, and nothing there fell.
func test_the_tents_of_the_taken_post_fall_with_their_collision() -> void:
	var view: WildsChunkView
	var boxes: int
	var tent: int

	await _go_to(WildsPlace.Kind.POST_TAKEN)
	view = _view_with(WildsPlaceParts.Part.TENT_A)
	boxes = view.places().box_count()
	tent = (
		view
		. places()
		. copies_at(
			WildsPlaceParts.Part.COLLIDER,
			view.places().place_of(WildsPlaceParts.Part.TENT_A, 0).origin,
			WildsCampBreakables.SAME_SPOT
		)[0]
		. y
	)

	_strike(view, WildsPlaceParts.Part.TENT_A, 200.0)

	assert_true(
		_streamer.camp_breakables.is_gone(
			view.chunk.coords, Vector2i(WildsPlaceParts.Part.TENT_A, 0)
		)
	)
	assert_true(
		_streamer.camp_breakables.is_gone(
			view.chunk.coords, Vector2i(WildsPlaceParts.Part.COLLIDER, tent)
		)
	)
	assert_lt(view.places().box_count(), boxes, "nothing invisible is left in the way")


## The barrels of a city are not the bandits'.
func test_what_the_cities_share_with_the_taken_post_stays_up_there() -> void:
	var city: WildsPlace = WildsPlaceProbe.place_of(_streamer.terrain, WildsPlace.Kind.CITY_BIG)
	var post: WildsPlace = WildsPlaceProbe.place_of(_streamer.terrain, WildsPlace.Kind.POST_TAKEN)
	var barrel: int = WildsPlaceParts.Part.BARREL

	assert_false(
		_streamer.camp_breakables._is_theirs(barrel, Vector3(city.center.x, 0.0, city.center.y))
	)
	assert_true(
		_streamer.camp_breakables._is_theirs(barrel, Vector3(post.center.x, 0.0, post.center.y))
	)


func test_every_camp_part_comes_apart_in_a_few_shards_that_cover_it() -> void:
	for part in WildsCampBreakables.RESISTANCE_BY_PART:
		if part in WildsCampBreakables.WITHOUT_WRECKAGE:
			continue

		var wreck: WildsCampWreck = WildsCampWreck.of(part)
		var covered: AABB = wreck.shards()[0].box

		for shard in wreck.shards():
			covered = covered.merge(shard.box)

		assert_between(wreck.shards().size(), 1, WildsCampWreck.MAX_SHARDS)
		assert_almost_eq(covered.size, wreck.bounds.size, Vector3.ONE * 0.1)
		assert_gt(wreck.shards()[0].mesh().get_surface_count(), 0)


func test_every_outlaw_part_can_come_down() -> void:
	for part: int in WildsOutlawParts.Part.values():
		assert_has(WildsCampBreakables.RESISTANCE_BY_PART, part)


func _view_with(part: int) -> WildsChunkView:
	for view in _streamer.views_in(Rect2(_camp.center, Vector2.ZERO).grow(_camp.core_half)):
		if view.places() != null and view.chunk.places.has(part) and view.is_solid():
			return view

	return null


func _strike(view: WildsChunkView, part: int, energy: float, author: Node3D = _streamer) -> void:
	var spot: Vector3 = (
		view.global_transform * view.places().place_of(part, 0) * Vector3(0.0, 1.0, 0.0)
	)
	var impact: Impact = Impact.new(spot, Vector3.FORWARD, 2.5, energy)

	_streamer.camp_breakables.take_world_impact(impact, author)
	_streamer.camp_breakables.flush_jobs()


func _stands(view: WildsChunkView, part: int, index: int) -> bool:
	return view.places().draws().any(
		func(shown: Node) -> bool:
			return shown.get_meta(&"part", -1) == part and shown.get_meta(&"index", -1) == index
	)
