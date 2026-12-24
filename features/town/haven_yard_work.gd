class_name HavenYardWork
extends RefCounted
## O que se faz em cada peça dos quintais de Glasshaven (WildsHavenYards): onde a pessoa fica, para
## onde olha e os gestos; e a volta de quem corta caminho pelo quintal. Só contas, sem nós.
## Lugares e quantidades são números do Claude.

const KNEEL: StringName = &"ual1/Fixing_Kneeling"
const REACH: StringName = &"ual1/Interact"
const LIFT: StringName = &"ual1/PickUp_Table"
const SIT: StringName = &"ual1/Sitting_Idle"
const SIT_AND_TALK: StringName = &"ual1/Sitting_Talking"
const PICK: StringName = &"ual2/Farm_Harvest"
const SOW: StringName = &"ual2/Farm_PlantSeed"
const WATCH: StringName = &"ual2/Idle_FoldArms"
## Peça -> lugares dela: [metros para o lado, metros à frente, olha para a peça, gestos]. Um clipe
## que se repete sozinho (sentar, olhar) vai só; os outros o HavenWorker repete.
const STATIONS: Dictionary[int, Array] = {
	WildsAlleyParts.Part.YARD_COOPER: [[0.3, 1.25, true, [KNEEL, REACH]]],
	WildsAlleyParts.Part.YARD_KILN: [[0.6, 2.3, true, [LIFT, REACH]]],
	WildsAlleyParts.Part.YARD_POTTER: [[0.0, 1.2, true, [REACH, LIFT]]],
	WildsAlleyParts.Part.YARD_VATS: [[-1.0, 1.3, true, [REACH]], [1.1, 1.3, true, [LIFT]]],
	WildsAlleyParts.Part.YARD_CLOTHS: [[1.0, 0.7, true, [REACH]]],
	WildsAlleyParts.Part.YARD_CART: [[0.8, 1.5, true, [KNEEL]]],
	WildsAlleyParts.Part.YARD_WHEELS: [[0.0, 1.2, true, [KNEEL, REACH]]],
	WildsAlleyParts.Part.YARD_MASON: [[0.0, 1.2, true, [KNEEL, REACH]]],
	WildsAlleyParts.Part.YARD_SAW: [[0.3, 1.05, true, [LIFT, REACH]]],
	WildsAlleyParts.Part.YARD_COPPER: [[0.0, 1.15, true, [REACH]]],
	WildsAlleyParts.Part.YARD_LINES: [[-0.8, 0.6, true, [REACH, LIFT]]],
	WildsAlleyParts.Part.YARD_BEDS: [[0.8, 1.6, true, [PICK, SOW]]],
	WildsAlleyParts.Part.YARD_BEANS: [[-0.6, 1.35, true, [PICK]]],
	WildsAlleyParts.Part.YARD_SKEPS: [[0.4, 1.5, true, [WATCH]]],
	WildsAlleyParts.Part.YARD_COOP: [[-1.7, 1.9, true, [SOW]]],
	WildsAlleyParts.Part.YARD_WELL: [[0.0, 1.45, true, [REACH, LIFT]]],
	WildsAlleyParts.Part.YARD_PERGOLA:
	[[-0.5, -0.46, false, [SIT_AND_TALK]], [0.6, 0.46, true, [SIT]]],
	WildsPlaceParts.Part.BENCH: [[0.0, TavernSeats.SITTER_FORWARD, false, [SIT]]],
}
## Estes se repetem sozinhos.
const STILL: Array[StringName] = [SIT, SIT_AND_TALK, WATCH]
const MOST_WORKERS: int = 4
## Quem corta caminho dá a volta no poço (ou na árvore) a estes metros do meio.
const ROUND: float = 2.9
const ROUND_STEP: float = 0.6


## Um lugar de trabalho no mundo.
class Station:
	var part: int
	var here: Vector2
	var facing: Vector2
	var tasks: Array[StringName] = []

	func is_still() -> bool:
		return HavenYardWork.STILL.has(tasks[0])


## Os lugares de um quintal: um do meio e os primeiros das oficinas, na ordem em que foram postas.
static func stations_of(yard: WildsHavenYards.Yard) -> Array[Station]:
	var found: Array[Station] = []
	var has_middle: bool = false

	for piece in yard.pieces:
		var is_middle: bool = (
			piece[0] in [WildsAlleyParts.Part.YARD_WELL, WildsPlaceParts.Part.BENCH]
		)

		if not STATIONS.has(piece[0]) or (is_middle and has_middle):
			continue

		has_middle = has_middle or is_middle

		for place: Array in STATIONS[piece[0]]:
			if found.size() < MOST_WORKERS:
				found.append(station_at(piece, place))

	return found


static func station_at(piece: Array, place: Array) -> Station:
	var station: Station = Station.new()
	var ahead: Vector2 = WildsPlaceSink.facing(piece[2])
	var turned: Vector3 = Basis(Vector3.UP, piece[2]) * Vector3(place[0], 0.0, place[1])

	station.part = piece[0]
	station.here = piece[1] + Vector2(turned.x, turned.z)
	station.facing = station.here + ahead * (-1.0 if place[2] else 1.0)
	station.tasks.assign(place[3])

	return station


## O caminho de quem entra por um beco e sai pelo outro (ou volta pelo mesmo), e volta: os cantos,
## em metros do mundo. Vazio se o quintal não tem beco.
static func round_of(yard: WildsHavenYards.Yard) -> PackedVector2Array:
	var there: PackedVector2Array = PackedVector2Array()
	var back: PackedVector2Array
	var first: PackedVector2Array
	var last: PackedVector2Array

	if yard.alleys.is_empty():
		return there

	first = _way_in(yard, 0)
	last = _way_in(yard, yard.alleys.size() - 1)
	there.append_array(first)

	if yard.alleys.size() > 1:
		last.reverse()
		there.append_array(_around(yard.middle, first[-1], last[0]))
		there.append_array(last)

	back = there.duplicate()
	back.reverse()

	return there + back.slice(1, -1)


## Da rua à roda do meio.
static func _way_in(yard: WildsHavenYards.Yard, index: int) -> PackedVector2Array:
	var alley: WildsHavenAlleys.Alley = yard.alleys[index]
	var turn: Vector2 = yard.paths[index][1]
	var aside: Vector2 = turn - yard.middle
	var way: PackedVector2Array = [alley.gate + alley.out * 1.2, alley.mouth()]

	if aside.length() > ROUND:
		way.append(turn)
		way.append(yard.middle + aside.normalized() * ROUND)
	else:
		way.append(yard.middle + aside + alley.out * sqrt(ROUND * ROUND - aside.length_squared()))

	return way


## Os cantos entre dois pontos da roda, pelo lado mais curto (sem os dois).
static func _around(middle: Vector2, from: Vector2, to: Vector2) -> PackedVector2Array:
	var start: float = (from - middle).angle()
	var turn: float = angle_difference(start, (to - middle).angle())
	var count: int = floori(absf(turn) / ROUND_STEP)
	var corners: PackedVector2Array = PackedVector2Array()

	for index in range(1, count + 1):
		corners.append(middle + Vector2.from_angle(start + turn * index / (count + 1.0)) * ROUND)

	return corners
