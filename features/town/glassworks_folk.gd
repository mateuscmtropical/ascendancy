class_name GlassworksFolk
extends HavenCrowd
## Who works at the Great Cone of Glasshaven and who comes to see it: a blower at each bench before
## the fire, one who rolls glass at each iron table, bearers who take what is done down the long
## hall to cool, visitors, and merchants talking under the arcade of the exchange. Only while the
## player is near. Who and where: Claude's numbers.

const WAKES: float = 64.0
const SLEEPS: float = 82.0
const BLOWING: Array[StringName] = [&"ual1/Interact", &"ual1/Fixing_Kneeling"]
const ROLLING: Array[StringName] = [&"ual1/PickUp_Table", &"ual1/Interact"]
const BEARING: StringName = &"ual2/Walk_Carry"
## Ways walked there and back, from the middle of the cone.
const BEARERS: Array[Array] = [
	[Vector2(4.9, -3.4), Vector2(3.6, -10.2), Vector2(1.5, -12.0), Vector2(1.6, -25.0)],
	[Vector2(-4.9, -3.4), Vector2(-3.6, -10.2), Vector2(-1.5, -12.0), Vector2(-1.6, -25.0)],
]
const VISITORS: Array[Array] = [
	[Vector2(1.2, 25.0), Vector2(1.2, 9.4), Vector2(9.2, 4.0), Vector2(24.0, 1.0)],
	[Vector2(-24.0, 0.8), Vector2(-9.4, 1.6), Vector2(-7.4, 6.8), Vector2(-1.4, 20.0)],
]
const LOOKERS: Array[Vector2] = [Vector2(-1.6, 9.6), Vector2(2.4, 10.0)]
## Along the arcade, from the middle of the exchange, and into it.
const MERCHANTS: Array[Vector2] = [Vector2(-29.0, 2.1), Vector2(-13.0, 1.6), Vector2(17.0, 2.0)]

var middle: Vector2


func _init(city: WildsPlace, who_looks: Node3D) -> void:
	super(city, who_looks)
	local_manner = &"glass"
	name = "GlassworksFolk"
	middle = GlassworksSite.middle_of(city) + GlassworksSite.CONE
	stretches = []
	gather_distance = WAKES
	part_distance = SLEEPS


## The cone, and the exchange.
func group_count() -> int:
	return 2


func away_from(index: int, here: Vector3) -> float:
	var spot: Vector2 = Vector2(here.x, here.z)

	if index == 0:
		return maxf(spot.distance_to(middle) - GlassworksSite.CONE_REACH, 0.0)

	return maxf(
		spot.distance_to(GlassworksSite.exchange_of(_place)) - GlassworksSite.EXCHANGE_HALF.x * 0.6,
		0.0
	)


func _gather(index: int) -> void:
	_open_crew(index)

	if index == 1:
		for spot in MERCHANTS:
			_recruits.append(_deal.bind(index, spot, 1.0))
			_recruits.append(_deal.bind(index, spot, -1.0))

		return

	for spot in GlassworksSite.spots_of("cone", "benches"):
		_recruits.append(_work.bind(index, Vector2(spot.x, spot.z), BLOWING))

	for spot in GlassworksSite.spots_of("cone", "marvers"):
		_recruits.append(_work.bind(index, Vector2(spot.x, spot.z), ROLLING))

	for number in BEARERS.size():
		_recruits.append(_go.bind(index, BEARERS[number], number, true))

	for number in VISITORS.size():
		_recruits.append(_go.bind(index, VISITORS[number], number, false))

	for spot in LOOKERS:
		_recruits.append(_look_on.bind(index, spot))


func _work(index: int, spot: Vector2, tasks: Array[StringName]) -> void:
	var worker: HavenWorker = _new_walker(index, HavenWorker) as HavenWorker

	worker.tasks = tasks
	_enlist(_crews[index], worker, _place, middle + spot, middle)


func _look_on(index: int, spot: Vector2) -> void:
	var walker: BeatWalker = _new_walker(index)

	walker.idle_animation = LOOKING[0]
	_enlist(_crews[index], walker, _place, middle + spot, middle)


func _go(index: int, spots: Array, number: int, is_bearer: bool) -> void:
	var walker: BeatWalker = _new_walker(index)
	var way: PackedVector2Array = PackedVector2Array()
	var back: PackedVector2Array

	for spot: Vector2 in spots:
		way.append(middle + spot)

	back = way.duplicate()
	back.reverse()
	walker.beat = way.slice(1) + back.slice(1)
	walker.stops = [way.size() - 2, walker.beat.size() - 1]
	walker.walk_speed = PACES[number % PACES.size()]

	if is_bearer:
		walker.walk_animation = BEARING

	_enlist(_crews[index], walker, _place, way[0], way[1])


## Two merchants face to face. The exchange looks north: its right is the west.
func _deal(index: int, spot: Vector2, side: float) -> void:
	var walker: BeatWalker = _new_walker(index)
	var here: Vector2 = GlassworksSite.exchange_of(_place) + spot

	walker.idle_animation = WalkingNpc.CHAT_ANIMATION
	walker.talk_turn_seconds = GlasshavenFolk.TALK_TURN_SECONDS
	walker.talks_first = side > 0.0
	_enlist(
		_crews[index],
		walker,
		_place,
		here + Vector2.RIGHT * CHAT_HALF * side,
		here - Vector2.RIGHT * CHAT_HALF * side
	)
