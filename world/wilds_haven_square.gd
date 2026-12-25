class_name WildsHavenSquare
extends RefCounted
## What stands on the great square of Glasshaven round the cathedral: to the west the glass fair,
## a double row of stalls and a single one with lanes between them; to the east a grove of eight
## trees with benches; and benches and flowers in a ring round the fountain. The two avenues and
## the way to the cathedral's doors stay open. Drawn once by WildsHavenPlan. Numbers are Claude's.

const TREE: int = WildsAlleyParts.Part.YARD_TREE
## Metres north and south of the middle of the square at which the stalls and the trees stand.
const STALL_ROWS: Array[float] = [12.0, 19.0, 26.0, 33.0, 40.0]
## East of the middle and the side each row of stalls looks to.
const STALL_COLUMNS: Array[Vector2] = [
	Vector2(-20.2, 1.0), Vector2(-23.8, -1.0), Vector2(-41.0, 1.0)
]
const STALL_BOX: Vector3 = Vector3(2.0, 1.1, 1.0)
const TREE_ROWS: Array[float] = [15.0, 35.0]
const TREE_COLUMNS: Array[float] = [22.0, 40.0]
const BENCH_OUT: float = 1.9
## Of the middle of the fountain (WildsPlaceTown), and of the ring round it.
const FOUNTAIN: Vector2 = Vector2(0.0, 28.0)
const RING: float = 9.5
const RING_PARTS: int = 12
const GOODS_BESIDE: Array[int] = [
	WildsPlaceParts.Part.BARREL_APPLES, WildsPlaceParts.Part.CRATE, WildsPlaceParts.Part.BARREL
]
const LAMP_LINES: Array[Vector2] = [
	Vector2(-32.0, 15.5), Vector2(-32.0, 36.5), Vector2(31.0, 25.0), Vector2(14.0, 12.0)
]

## The counters of the fair (east, south, turn), and the benches as pieces of the plan.
var stalls: PackedVector3Array = PackedVector3Array()
var benches: Array[Array] = []
var middle: Vector2


func _init(plan: WildsHavenPlan) -> void:
	middle = WildsPlaceTown.square_rect(plan.place).get_center()

	for side: float in [-1.0, 1.0]:
		_open_fair(plan, side)
		_plant_grove(plan, side)

		for spot in LAMP_LINES:
			_light(plan, Vector2(spot.x, spot.y * side))

	_ring_the_fountain(plan)


func _open_fair(plan: WildsHavenPlan, side: float) -> void:
	for column in STALL_COLUMNS.size():
		for row in STALL_ROWS.size():
			var facing: Vector2 = Vector2(STALL_COLUMNS[column].y, 0.0)
			var spot: Vector2 = middle + Vector2(STALL_COLUMNS[column].x, STALL_ROWS[row] * side)
			var yaw: float = WildsPlaceSink.yaw_toward(facing)
			var kind: int = column + row + int(side > 0.0)

			for part: int in WildsHavenPlan.STALLS[kind % WildsHavenPlan.STALLS.size()]:
				plan.put(part, spot, yaw)

			plan.put(WildsPlaceParts.Part.COLLIDER, spot, yaw, STALL_BOX)
			plan.put(GOODS_BESIDE[kind % GOODS_BESIDE.size()], spot + Vector2(0.0, 1.9 * side), yaw)
			stalls.append(Vector3(spot.x, spot.y, yaw))


func _plant_grove(plan: WildsHavenPlan, side: float) -> void:
	for x in TREE_COLUMNS:
		for z in TREE_ROWS:
			var spot: Vector2 = middle + Vector2(x, z * side)

			plan.put(TREE, spot, x + z * side)

			for quarter in 4:
				var out: Vector2 = Vector2.from_angle(TAU * quarter / 4.0)
				var corner: Vector2 = out.rotated(PI / 4.0) * BENCH_OUT * 1.25

				_put_bench(plan, spot + out * BENCH_OUT, out)
				plan.put(
					WildsPlaceParts.Part.FLOWER_TUB,
					spot + corner,
					WildsPlaceSink.yaw_toward(corner)
				)


func _ring_the_fountain(plan: WildsHavenPlan) -> void:
	for part in RING_PARTS:
		var out: Vector2 = Vector2.from_angle(TAU * (part + 0.5) / RING_PARTS)
		var spot: Vector2 = middle + FOUNTAIN + out * RING

		if part % 2 == 0:
			_put_bench(plan, spot, -out)
		else:
			plan.put(WildsPlaceParts.Part.FLOWER_BED, spot, WildsPlaceSink.yaw_toward(-out))


func _put_bench(plan: WildsHavenPlan, spot: Vector2, facing: Vector2) -> void:
	var yaw: float = WildsPlaceSink.yaw_toward(facing)

	plan.put(WildsPlaceParts.Part.BENCH, spot, yaw)
	benches.append([WildsPlaceParts.Part.BENCH, spot, yaw, Vector3.ONE, 0.0])


## A post with a light of its own at night (HavenAlleyLights).
func _light(plan: WildsHavenPlan, spot: Vector2) -> void:
	var at: Vector2 = middle + spot

	plan.put(WildsPlaceParts.Part.LAMP_POST, at, 0.0)
	plan.lanterns.append(Vector3(at.x, WildsHavenPlan.LAMP_GLOW, at.y))
