extends GutTest
## A vida das ruas de trás de Glasshaven: a gente (HavenBackFolk, HavenYardWork, HavenWorker), as
## luzes que andam (HavenAlleyLights) e as galinhas (HavenHens).

const BODY: float = 0.3
const MUSTER_SECONDS: float = 30.0
const STEP: float = 0.5
const SEATS: Array[int] = [
	WildsAlleyParts.Part.YARD_PERGOLA, WildsPlaceParts.Part.BENCH, WildsAlleyParts.Part.WALL_BENCH
]

var _place: WildsPlace
var _terrain: WildsTerrain
var _plan: WildsHavenPlan
var _solids: Array[WildsPlaceLot] = []
var _parts: Array[int] = []
var _listener: Node3D
var _folk: HavenBackFolk


class Night:
	extends DayNightCycle
	var amount: float = 1.0

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func lamp_amount() -> float:
		return amount


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	_place = GlasshavenSite.place_among(_terrain.clearing.pads.places)
	_plan = WildsHavenPlan.of(_place)

	for pieces: Array in _plan._pieces.values():
		for piece: Array in pieces:
			if WildsAlleyParts.BOXES.has(piece[0]):
				var box: Array = WildsAlleyParts.BOXES[piece[0]]
				var ahead: Vector2 = WildsPlaceSink.facing(piece[2])

				_parts.append(piece[0])
				_solids.append(
					WildsPlaceLot.new(
						piece[1] + ahead * box[1], ahead, Vector2(box[0].x, box[0].z) * 0.5
					)
				)


func before_each() -> void:
	_listener = add_child_autofree(Node3D.new())
	_folk = HavenBackFolk.new(_place, _listener)


func test_everyone_has_free_ground_to_stand_on() -> void:
	var stuck: Array[String] = []
	var places: int = 0
	var benches: int = 0

	autofree(_folk)

	for index in _folk.stretches.size():
		for counter in _folk.along(index, _plan.corner_counters):
			_check(HavenCrowd.before(counter, 0.0), "shopper", stuck)
			places += 1

		for stall in _folk.along(index, _plan.stalls):
			var out: Vector2 = WildsPlaceSink.facing(stall.z)
			var spot: Vector2 = Vector2(stall.x, stall.y)

			_check(spot - out * HavenBackFolk.VENDOR_BACK, "vendor", stuck)
			_check(spot + out * HavenBackFolk.BUYER_AHEAD, "buyer", stuck)
			places += 2

		for seat in _folk.along(index, _plan.seats):
			assert_gt(_plan.house_distance(HavenBackFolk.seat_on(seat)), 0.5)
			benches += 1

	for yard in _plan.yards:
		for station in HavenYardWork.stations_of(yard):
			if not SEATS.has(station.part):
				_check(station.here, WildsPlaceParts.name_of(station.part), stuck)

			places += 1

	assert_gt(places, 500)
	assert_gt(benches, 100)
	assert_eq(stuck.size(), 0, "%d\n" % stuck.size() + "\n".join(stuck.slice(0, 12)))


func test_every_yard_has_work_and_a_clear_way_through() -> void:
	var stuck: Array[String] = []
	var idle: int = 0

	autofree(_folk)

	for yard in _plan.yards:
		var beat: PackedVector2Array = HavenYardWork.round_of(yard)

		idle += int(HavenYardWork.stations_of(yard).size() < 2)

		for corner in beat.size():
			var from: Vector2 = beat[corner]
			var to: Vector2 = beat[(corner + 1) % beat.size()]

			for index in ceili(from.distance_to(to) / STEP):
				_check(from.move_toward(to, index * STEP), "walker", stuck)

	assert_eq(idle, 0, "yards with nobody working")
	assert_eq(stuck.size(), 0, "%d\n" % stuck.size() + "\n".join(stuck.slice(0, 12)))


func _check(spot: Vector2, who: String, stuck: Array[String]) -> void:
	if _plan.house_distance(spot) < BODY:
		stuck.append("%s in a house %s" % [who, spot])

	for index in _solids.size():
		var is_near: bool = _solids[index].center.distance_squared_to(spot) < 16.0

		if is_near and _solids[index].distance_to(spot) < BODY:
			stuck.append("%s in %s %s" % [who, WildsPlaceParts.name_of(_parts[index]), spot])


func test_the_street_fills_near_and_empties_far() -> void:
	var street: WildsHavenStreets.Street = _folk.stretches[_folk.stretches.size() / 2]
	var middle: Vector2 = street.from.lerp(street.to, 0.5)
	var floating: Array[String] = []
	var people: Array[Node]

	_listener.position = Vector3(middle.x, 0.0, middle.y)
	add_child_autofree(_folk)
	await wait_until(func() -> bool: return _folk._recruits.is_empty(), MUSTER_SECONDS)
	people = _folk.members()
	assert_between(people.size(), 6, 48)

	for person: BeatWalker in people:
		var here: Vector3 = person.global_position

		if absf(_terrain.height_at(here.x, here.z) - here.y) > 0.12:
			floating.append("%s" % here)

	assert_eq(floating.size(), 0, "\n".join(floating))
	_listener.position += Vector3(5000.0, 0.0, 0.0)
	_folk.look_around()
	await wait_process_frames(2)
	assert_eq(_folk.members().size(), 0)


func test_the_houses_hide_the_next_street_and_the_yard() -> void:
	var yard: WildsHavenYards.Yard = _plan.yards[0]
	var index: int = _folk.stretches.size()
	var inside: Vector3 = Vector3(yard.middle.x, 0.0, yard.middle.y)

	autofree(_folk)
	assert_eq(_folk.away_from(index, inside), 0.0)
	assert_gt(
		_folk.away_from(index, inside + Vector3(yard.ground.size.x, 0.0, 0.0)),
		HavenBackFolk.BEHIND_HOUSES
	)


func test_a_worker_repeats_the_gesture_and_takes_a_breather() -> void:
	var worker: HavenWorker = BeatWalker.new_walker(HavenWorker) as HavenWorker
	var seen: Dictionary[bool, bool] = {}

	autofree(_folk)
	worker.body_scene = VillageFolk.BODIES[0]
	worker.tasks = [HavenYardWork.REACH]
	add_child_autofree(worker)

	for index in 200:
		worker._physics_process(0.1)
		seen[worker.is_working()] = true

		if worker.is_working():
			assert_eq(worker.model().current_animation(), HavenYardWork.REACH)

	assert_eq(seen.size(), 2, "works and rests")


func test_the_lights_follow_who_walks_at_night() -> void:
	var night: Night = autofree(Night.new())
	var lights: HavenAlleyLights = HavenAlleyLights.lanterns(_place, _listener, night)
	var spot: Vector3 = _plan.lanterns[_plan.lanterns.size() / 2]

	autofree(_folk)
	add_child_autofree(lights)
	_listener.position = Vector3(spot.x, 0.0, spot.z)
	night.amount = 0.0
	lights._process(1.0)
	assert_eq(lights.lit_count(), 0, "by day")

	night.amount = 1.0
	lights._process(1.0)
	assert_between(lights.lit_count(), 4, HavenAlleyLights.LANTERN_COUNT)
	assert_almost_eq(lights._lights[0].position.x, spot.x, 0.01, "the nearest first")
	assert_gt(lights._lights[0].light_energy, 1.0)

	_listener.position += Vector3(5000.0, 0.0, 0.0)
	lights._process(1.0)
	lights._process(1.0)
	assert_eq(lights.lit_count(), 0, "far from town")


func test_the_yard_fires_burn_by_day_too() -> void:
	var fires: HavenAlleyLights = HavenAlleyLights.hearths(_place, _listener)
	var spot: Vector3 = _plan.hearths[0]

	autofree(_folk)
	add_child_autofree(fires)
	_listener.position = Vector3(spot.x, 0.0, spot.z)
	fires._process(1.0)
	assert_gt(fires.lit_count(), 0)


func test_the_hens_keep_to_their_ground_and_run_from_a_rush() -> void:
	var night: Night = autofree(Night.new())
	var hens: HavenHens = HavenHens.new(_place, _listener, night)
	var near: Vector2
	var before: float

	autofree(_folk)
	add_child_autofree(hens)
	hens.set_process(false)
	night.amount = 0.0
	assert_gt(hens.coops.size(), 8)
	_listener.position = Vector3(hens.coops[0].x, 0.0, hens.coops[0].y + 30.0)
	hens.look_around()
	assert_true(hens.visible)

	for index in 300:
		hens._live(0.1)

	for index in HavenHens.COUNT:
		assert_true(HavenHens.ground_of(index).grow(0.01).has_point(hens._hens[index].here))

	near = hens.spot_of(HavenHens.PENNED)
	_listener.position = Vector3(near.x, 0.0, near.y + 0.8)
	hens._live(0.1)
	_listener.position = Vector3(near.x, 0.0, near.y + 0.4)
	before = hens.spot_of(HavenHens.PENNED).distance_to(Vector2(near.x, near.y + 0.4))
	hens._live(0.1)
	assert_gt(hens._hens[HavenHens.PENNED].fright, 0.0)

	for index in 8:
		hens._live(0.1)

	assert_gt(hens.spot_of(HavenHens.PENNED).distance_to(Vector2(near.x, near.y + 0.4)), before)
	night.amount = 1.0
	hens.look_around()
	assert_false(hens.visible, "asleep")


func test_the_loose_goods_come_apart_and_the_workshops_stay() -> void:
	for part: int in WildsAlleyParts.HOLDS:
		assert_gt(WildsCampBreakables.resistance_of(part), 0.0)
		assert_gt(WildsCampWreck.of(part).shards().size(), 1, WildsPlaceParts.name_of(part))

	for part: int in [WildsAlleyParts.Part.YARD_KILN, WildsAlleyParts.Part.BACK_DOOR]:
		assert_eq(WildsCampBreakables.resistance_of(part), 0.0)
