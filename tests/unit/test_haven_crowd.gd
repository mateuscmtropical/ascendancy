extends GutTest
## A gente das avenidas de Glasshaven (features/town/haven_crowd.gd): anda por faixas livres de
## postes e de fregueses, pisa no chão, e só existe perto de quem olha.

const MUSTER_SECONDS: float = 20.0
const BODY: float = 0.35
const NEAR_SQUARE: float = 60.0

var _place: WildsPlace
var _terrain: WildsTerrain
var _plan: WildsHavenPlan
var _listener: Node3D
var _crowd: HavenCrowd


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	_place = GlasshavenSite.place_among(_terrain.clearing.pads.places)
	_plan = WildsHavenPlan.of(_place)


func before_each() -> void:
	_listener = add_child_autofree(Node3D.new())
	_listener.position = Vector3(_place.center.x + NEAR_SQUARE, 0.0, _place.center.y)
	_crowd = HavenCrowd.new(_place, _listener)
	add_child_autofree(_crowd)


func test_every_stretch_has_its_lanes_clear_of_lamps_and_shoppers() -> void:
	var clashes: Array[String] = []
	var shoppers: int = 0

	assert_gt(_crowd.stretches.size(), 12)

	for index in _crowd.stretches.size():
		var street: WildsHavenStreets.Street = _crowd.stretches[index]
		var way: Vector2 = street.from.direction_to(street.to)

		for counter in _crowd.counters_of(index):
			shoppers += 1

			for across: float in [-HavenCrowd.CHAT_HALF, 0.0, HavenCrowd.CHAT_HALF]:
				_check_spot(HavenCrowd.before(counter, across), clashes)

		for lamp in _plan.avenue_lamps:
			var side: float = (lamp - street.from).dot(way.orthogonal())

			for lane: float in HavenCrowd.LANES:
				if absf(side) < street.half and absf(side - lane) < BODY * 2.0:
					clashes.append("lane %s lamp %s" % [lane, lamp])

	assert_eq(shoppers, _plan.counters.size(), "each counter in one stretch")
	assert_eq(clashes.size(), 0, "\n".join(clashes.slice(0, 8)))


func _check_spot(spot: Vector2, clashes: Array[String]) -> void:
	if _plan.house_distance(spot) < BODY:
		clashes.append("house %s" % spot)

	for lamp in _plan.avenue_lamps:
		if lamp.distance_to(spot) < BODY * 1.5:
			clashes.append("lamp %s" % spot)

	for street in _crowd.stretches:
		var away: float = absf(
			(spot - street.from).dot(street.from.direction_to(street.to).orthogonal())
		)

		if away < absf(HavenCrowd.LANES[0]) + BODY * 2.0 and street.rect().has_point(spot):
			clashes.append("lane %s" % spot)


func test_people_gather_near_walk_on_the_ground_and_part_far_away() -> void:
	var people: Array[Node]
	var floating: Array[String] = []
	var starts: Dictionary[Node, Vector3] = {}
	var walked: int = 0

	await wait_until(func() -> bool: return _crowd._recruits.is_empty(), MUSTER_SECONDS)
	people = _crowd.members()
	assert_gt(people.size(), 12)
	assert_lt(people.size(), 60)

	for person: BeatWalker in people:
		starts[person] = person.global_position

	await wait_seconds(1.0)

	for person: BeatWalker in people:
		var here: Vector3 = person.global_position

		walked += int(here.distance_to(starts[person]) > 0.4)

		if absf(_terrain.height_at(here.x, here.z) - here.y) > 0.12:
			floating.append("%s" % here)

	assert_gt(walked, 6)
	assert_eq(floating.size(), 0, "\n".join(floating))

	_listener.position += Vector3(5000.0, 0.0, 0.0)
	_crowd.look_around()
	await wait_process_frames(2)
	assert_eq(_crowd.members().size(), 0)


func test_who_waits_to_come_in_leaves_with_the_stretch() -> void:
	assert_gt(_crowd._recruits.size(), 0)
	_listener.position += Vector3(5000.0, 0.0, 0.0)
	_crowd.look_around()
	assert_eq(_crowd._recruits.size(), 0)
