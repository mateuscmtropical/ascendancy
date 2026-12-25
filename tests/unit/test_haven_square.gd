extends GutTest
## The great square of Glasshaven (world/wilds_haven_square.gd): the fair, the grove and the ring of
## the fountain leave the two avenues and the doors of the cathedral open, nothing stands on
## anything, and its people have free ground and come and go by quarters.

const BODY: float = 0.35
const AVENUE: float = 7.0
## Half of the cathedral and of the manor (WildsPlaceTown._fill_square), east and south.
const CATHEDRAL: Rect2 = Rect2(-15.0, -44.0, 30.0, 51.0)

var _place: WildsPlace
var _plan: WildsHavenPlan
var _listener: Node3D
var _folk: HavenSquareFolk


func before_all() -> void:
	_place = GlasshavenSite.place_among(
		WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null).clearing.pads.places
	)
	_plan = WildsHavenPlan.of(_place)


func before_each() -> void:
	_listener = add_child_autofree(Node3D.new())
	_listener.position = Vector3(_plan.square.middle.x - 30.0, 0.0, _plan.square.middle.y + 25.0)
	_folk = HavenSquareFolk.new(_place, _listener)
	add_child_autofree(_folk)


func test_the_square_has_a_fair_and_leaves_the_avenues_open() -> void:
	var things: Array[Vector2] = []

	for stall in _plan.square.stalls:
		things.append(Vector2(stall.x, stall.y) - _plan.square.middle)

	for bench: Array in _plan.square.benches:
		things.append((bench[1] as Vector2) - _plan.square.middle)

	assert_gt(_plan.square.stalls.size(), 25)

	for index in things.size():
		var spot: Vector2 = things[index]

		assert_gt(absf(spot.y), AVENUE, "on the east-west avenue: %s" % spot)
		assert_false(CATHEDRAL.has_point(spot), "in the cathedral: %s" % spot)
		assert_gt(_plan.house_distance(spot + _plan.square.middle), 1.5, "a house at %s" % spot)

		for other in range(index + 1, things.size()):
			assert_gt(spot.distance_to(things[other]), 1.6, "%s on %s" % [spot, things[other]])


func test_the_people_of_the_square_stand_on_free_ground() -> void:
	var folk: Array[Node]

	await wait_until(func() -> bool: return _folk._recruits.is_empty(), 15.0)
	folk = _folk.members()
	gut.p("%d people round one corner of the square" % folk.size())
	assert_between(folk.size(), 12, 60)

	for walker: BeatWalker in folk:
		var spot: Vector2 = Vector2(walker.global_position.x, walker.global_position.z)

		assert_almost_eq(walker.global_position.y, _place.floor_at(spot.x, spot.y), 0.8)

		for stall in _plan.square.stalls:
			assert_gt(spot.distance_to(Vector2(stall.x, stall.y)), 0.5 + BODY, "in a stall")

	_listener.position.x += 400.0
	_folk.look_around()
	assert_eq(_folk._crews.size(), 0, "all gone home")
