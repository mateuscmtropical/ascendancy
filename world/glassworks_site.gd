class_name GlassworksSite
extends RefCounted
## Where Glasshaven's own landmarks stand on its great square (tools_src/build_glassworks.py): the
## Great Cone and the long hall behind it to the north, the Still Fountain to the south and the
## Glass Exchange beyond it, over the south avenue. Spots are metres east and south of the middle of
## the square. Only read, so any thread may call it. Numbers are Claude's, the owner chose none.

const PLAN_PATH: String = "res://art/glassworks/plan.json"
const CONE: Vector2 = Vector2(0.0, -17.0)
const CONE_REACH: float = 15.8
## The long hall, from the middle of the cone.
const HALL: Rect2 = Rect2(-5.9, -29.2, 11.8, 16.4)
const FOUNTAIN: Vector2 = Vector2(0.0, 28.0)
const FOUNTAIN_REACH: float = 5.7
## From the edge of the square to the front of the exchange, which looks north.
const EXCHANGE_BACK: float = 17.0
const EXCHANGE_HALF: Vector2 = Vector2(42.5, 8.5)

static var _document: Dictionary = {}
static var _lock: Mutex = Mutex.new()


static func middle_of(city: WildsPlace) -> Vector2:
	return WildsPlaceTown.square_rect(city).get_center()


## The middle of the front of the exchange.
static func exchange_of(city: WildsPlace) -> Vector2:
	var square: Rect2 = WildsPlaceTown.square_rect(city)

	return Vector2(square.get_center().x, square.end.y + EXCHANGE_BACK)


## A spot of the square (from its middle) under the cone, the hall or the fountain.
static func is_built(spot: Vector2, margin: float = 0.0) -> bool:
	return (
		spot.distance_to(CONE) < CONE_REACH + margin
		or Rect2(HALL.position + CONE, HALL.size).grow(margin).has_point(spot)
		or spot.distance_to(FOUNTAIN) < FOUNTAIN_REACH + margin
	)


## The points the generator left for a piece ("lamps", "mouths", "benches"...), in its own axes.
static func spots_of(piece: String, kind: String) -> Array[Vector3]:
	var found: Array[Vector3] = []

	_lock.lock()

	if _document.is_empty():
		_document = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))

	_lock.unlock()

	for spot: Array in (_document[piece] as Dictionary).get(kind, []):
		found.append(Vector3(spot[0], spot[1], spot[2]))

	return found
