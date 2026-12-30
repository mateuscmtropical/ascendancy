class_name HavenSquareFolk
extends HavenBackFolk
## The people of the great square of Glasshaven (WildsHavenSquare): sellers at every other stall of
## the fair and buyers before them, people on the benches of the grove and of the fountain, and
## some who walk the lanes. Each quarter of the square wakes on its own. Numbers are Claude's.

const QUARTERS: int = 4
const WAKES: float = 46.0
const SLEEPS: float = 62.0
const BUYER_STEP: int = 3
const BENCH_STEP: int = 5
const REACH: Vector2 = Vector2(48.0, 44.0)
## Lanes walked there and back in each quarter: from and to, east and south of the middle, for the
## south-east quarter and mirrored for the others.
const LANES_IN_FAIR: Array[Array] = [
	[Vector2(16.2, 8.0), Vector2(16.2, 43.0)],
	[Vector2(30.0, 43.0), Vector2(30.0, 8.0)],
	[Vector2(35.0, 8.0), Vector2(35.0, 43.0)],
]

var _square: WildsHavenSquare


func _init(city: WildsPlace, who_looks: Node3D) -> void:
	super(city, who_looks)
	name = "SquareFolk"
	_square = _plan.square
	gather_distance = WAKES
	part_distance = SLEEPS


func group_count() -> int:
	return QUARTERS


func away_from(index: int, here: Vector3) -> float:
	var corner: Vector2 = _square.middle + _way_out(index) * REACH

	return WildsPlace.distance_to_rect(
		Rect2(_square.middle, Vector2.ZERO).expand(corner), here.x, here.z
	)


static func _way_out(index: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(1.0 if index % 2 == 0 else -1.0, 1.0 if index / 2 == 0 else -1.0)


func _is_in(index: int, spot: Vector2) -> bool:
	var out: Vector2 = (spot - _square.middle) * _way_out(index)

	return out.x > 0.0 and out.y > 0.0


func _gather(index: int) -> void:
	var stalls: Array[Vector3] = []
	var benches: Array[Array] = _square.benches.filter(
		func(bench: Array) -> bool: return _is_in(index, bench[1])
	)

	for stall in _square.stalls:
		if _is_in(index, Vector2(stall.x, stall.y)):
			stalls.append(stall)

	_open_crew(index)

	for number in stalls.size():
		if number % 2 == index % 2:
			_recruits.append(_vend.bind(index, stalls[number], number))

		if number % 2 == index % 2 and number % BUYER_STEP == 0:
			_recruits.append(_buy.bind(index, stalls[number]))

	for number in range(index % 2, benches.size(), BENCH_STEP):
		_recruits.append(
			_work.bind(
				index,
				HavenYardWork.station_at(
					benches[number], HavenYardWork.STATIONS[WildsPlaceParts.Part.BENCH][0]
				)
			)
		)

	for lane in LANES_IN_FAIR.size():
		_recruits.append(_walk_lane.bind(index, lane))


func _walk_lane(index: int, lane: int) -> void:
	var walker: BeatWalker = _new_walker(index)
	var from: Vector2 = _square.middle + LANES_IN_FAIR[lane][0] * _way_out(index)
	var to: Vector2 = _square.middle + LANES_IN_FAIR[lane][1] * _way_out(index)

	walker.beat = PackedVector2Array([to, from])
	walker.walk_speed = PACES[(lane + index) % PACES.size()]
	_equip(walker, index, lane)
	_enlist(_crews[index], walker, _place, from.lerp(to, 0.3 * lane), to)
