class_name GlasshouseFolk
extends HavenCrowd
## Who is at the Great Glasshouse: gardeners on their knees in the beds, people who came to see the
## Skyseed, walk round its water and down the wings, and couples talking on the terrace. Only while
## the player is near. Who and where: Claude's numbers.

const WAKES: float = 70.0
const SLEEPS: float = 90.0
## Round the pool, between its rim and the benches.
const ROUND: float = 6.4
const ROUND_POINTS: int = 14
const PORCH: Vector2 = Vector2(0.0, 24.0)
## Local x and z of each gardener and of what they tend.
const GARDENERS: Array[Array] = [
	[Vector2(-5.2, -11.8), Vector2(-7.0, -14.0)],
	[Vector2(24.0, -4.2), Vector2(24.0, -1.0)],
	[Vector2(-24.0, -7.8), Vector2(-24.0, -11.0)],
	[Vector2(1.9, -31.0), Vector2(5.0, -31.0)],
]
const TASKS: Array[StringName] = [&"ual2/Farm_Harvest", &"ual2/Farm_PlantSeed"]
## Who stands looking: where, and at what.
const LOOKERS: Array[Array] = [
	[Vector2(6.3, -9.0), Vector2(0.0, -6.0)],
	[Vector2(-3.0, 0.2), Vector2(0.0, -6.0)],
	[Vector2(38.0, 27.0), Vector2(39.0, 40.0)],
	[Vector2(-22.0, 27.5), Vector2(-22.0, 40.0)],
]
const COUPLES: Array[Vector2] = [Vector2(15.0, 24.0), Vector2(-14.0, 21.0), Vector2(40.0, -6.0)]
## Ways walked there and back.
const WALKS: Array[Array] = [
	[Vector2(0.9, 52.0), Vector2(0.9, 29.0), Vector2(0.9, 14.0), Vector2(0.9, 2.0)],
	[Vector2(7.5, -5.2), Vector2(33.0, -5.2), Vector2(42.0, -5.2), Vector2(42.0, 24.0)],
	[Vector2(-0.8, -14.0), Vector2(-0.8, -39.0), Vector2(-0.8, -44.0), Vector2(-30.0, -44.0)],
	[Vector2(-42.0, 27.8), Vector2(-10.0, 27.8)],
	[Vector2(10.5, 25.8), Vector2(43.0, 25.8)],
]

var middle: Vector2


func _init(city: WildsPlace, who_looks: Node3D) -> void:
	super(city, who_looks)
	local_manner = &"glass"
	name = "GlasshouseFolk"
	middle = GlasshouseSite.lot(city).get_center()
	stretches = []
	gather_distance = WAKES
	part_distance = SLEEPS


func group_count() -> int:
	return 1


func away_from(_index: int, here: Vector3) -> float:
	return maxf(
		Vector2(here.x, here.z).distance_to(middle) - GlasshouseSite.TERRACE.size.x * 0.5, 0
	)


func _floor_under(x: float, z: float) -> float:
	var over: float = GlasshouseSite.floor_over(Vector2(x, z) - middle)

	return _place.floor_at(middle.x, middle.y) + over if over > 0.0 else super(x, z)


func _gather(index: int) -> void:
	_open_crew(index)

	for number in GARDENERS.size():
		_recruits.append(_garden.bind(index, number))

	for number in LOOKERS.size():
		_recruits.append(_look_on.bind(index, number))

	for spot in COUPLES:
		_recruits.append(_talk.bind(index, spot, 1.0))
		_recruits.append(_talk.bind(index, spot, -1.0))

	for number in WALKS.size():
		_recruits.append(_walk.bind(index, number))

	_recruits.append(_go_round.bind(index, 0))
	_recruits.append(_go_round.bind(index, floori(ROUND_POINTS * 0.5)))


func _garden(index: int, number: int) -> void:
	var worker: HavenWorker = _new_walker(index, HavenWorker) as HavenWorker

	worker.tasks = TASKS
	_enlist(
		_crews[index], worker, _place, middle + GARDENERS[number][0], middle + GARDENERS[number][1]
	)


func _look_on(index: int, number: int) -> void:
	var walker: BeatWalker = _new_walker(index)

	walker.idle_animation = LOOKING[number % LOOKING.size()]
	_enlist(_crews[index], walker, _place, middle + LOOKERS[number][0], middle + LOOKERS[number][1])


func _talk(index: int, spot: Vector2, side: float) -> void:
	var walker: BeatWalker = _new_walker(index)
	var here: Vector2 = middle + spot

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


func _walk(index: int, number: int) -> void:
	var walker: BeatWalker = _new_walker(index)
	var way: PackedVector2Array = PackedVector2Array()
	var back: PackedVector2Array

	for spot in WALKS[number]:
		way.append(middle + spot)

	back = way.duplicate()
	back.reverse()
	walker.beat = way.slice(1) + back.slice(1)
	walker.stops = [way.size() - 2, walker.beat.size() - 1]
	walker.walk_speed = PACES[number % PACES.size()]
	_enlist(_crews[index], walker, _place, way[0], way[1])


## Round the water, all the same way.
func _go_round(index: int, first: int) -> void:
	var walker: BeatWalker = _new_walker(index)

	for step in ROUND_POINTS:
		walker.beat.append(
			(
				middle
				+ GlasshouseSite.HALL
				+ Vector2.from_angle(TAU * (first + step + 1) / ROUND_POINTS) * ROUND
			)
		)

	walker.stops = [floori(ROUND_POINTS * 0.3)]
	walker.walk_speed = PACES[3]
	_enlist(_crews[index], walker, _place, walker.beat[-1], walker.beat[0])
