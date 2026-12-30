class_name GlasshouseSite
extends RefCounted
## Where the Great Glasshouse of Glasshaven stands (tools_src/build_conservatory.py): the four
## blocks of houses it takes on the high east side of the city, one street from the middle avenue.
## Local points are x east and z south of the middle of the lot, metres above its ground. Only read,
## so any thread may call it. The place and the sizes are Claude's numbers, the owner chose none.

const FIRST_BLOCK: Vector2i = Vector2i(10, 4)
const LAST_BLOCK: Vector2i = Vector2i(11, 5)
const PLAN_PATH: String = "res://art/conservatory/plan.json"
## The terrace (x, z) and its height, the stair to the south and the middle of the round hall.
const TERRACE: Rect2 = Rect2(-46.0, -46.0, 92.0, 76.0)
const TOP: float = 5.4
const STAIR: Rect2 = Rect2(-8.0, 30.0, 16.0, 14.4)
const HALL: Vector2 = Vector2(0.0, -6.0)

static var _document: Dictionary = {}
static var _lock: Mutex = Mutex.new()


## The ground of the four blocks and of the streets between them.
static func lot(city: WildsPlace) -> Rect2:
	return WildsPlaceTown.block_rect(city, FIRST_BLOCK).merge(
		WildsPlaceTown.block_rect(city, LAST_BLOCK)
	)


static func has_block(block: Vector2i) -> bool:
	return Rect2i(FIRST_BLOCK, LAST_BLOCK - FIRST_BLOCK + Vector2i.ONE).has_point(block)


## The points the generator left for a piece ("lamps", "blossoms", "clock"...), in its own axes.
static func spots_of(piece: String, kind: String) -> Array[Vector3]:
	var found: Array[Vector3] = []

	_lock.lock()

	if _document.is_empty():
		_document = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))

	_lock.unlock()

	for spot: Array in (_document[piece] as Dictionary).get(kind, []):
		found.append(Vector3(spot[0], spot[1], spot[2]))

	return found


## Metres above the lot's ground on which one walks at a local point: terrace, stair or ground.
static func floor_over(spot: Vector2) -> float:
	if TERRACE.has_point(spot):
		return TOP

	if STAIR.has_point(spot):
		return TOP * (STAIR.end.y - spot.y) / STAIR.size.y

	return 0.0
