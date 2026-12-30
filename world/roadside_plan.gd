class_name RoadsidePlan
extends RefCounted
## O que acompanha as estradas do andar 1: cercas, muros de pedra solta e postes com corrente, em
## trechos de vãos de 3 m; e, um a um, os lampiões, marcos, estandartes, medas e arcos partidos. O
## traçado sai de tools_src/plan_roadside.gd; aqui se lê. Os números são do Claude.

const PATH: String = "res://world/floors/floor1_roadside.json"
const SPAN: float = 3.0
## Da beira da pista ao pé da cerca.
const ASIDE: float = 1.9
## Na pista larga os viajantes e as carroças vão por fora das patas da Old Barrow: mais folga.
const WIDE_ASIDE: float = 3.6
const CELL: float = 48.0
## Raio do chão de cada peça que fica sozinha.
const ROOM: Dictionary[StringName, float] = {
	&"road_lamp": 0.5,
	&"milestone": 0.6,
	&"road_banner": 0.8,
	&"barrow_pole": 0.7,
	&"rick": 2.2,
	&"road_arch": 8.0,
}


class Run:
	extends RefCounted

	var kind: StringName
	var number: int
	## Os pés, vão a vão, no mapa; a frente de cada vão olha para a estrada.
	var feet: PackedVector2Array
	var middle: Vector2
	var reach: float


class Single:
	extends RefCounted

	var kind: StringName
	var number: int
	var at: Vector2
	var turn: float


static var _runs: Array[Run] = []
static var _singles: Array[Single] = []
## Casa -> pontos ocupados: (leste, sul, raio).
static var _by_cell: Dictionary[Vector2i, PackedVector3Array] = {}
static var _is_read: bool = false


static func aside_of(line: RoadLine) -> float:
	return WIDE_ASIDE if line.half >= WildsTrails.BARROW_HALF else ASIDE


static func runs() -> Array[Run]:
	_read()

	return _runs


static func singles() -> Array[Single]:
	_read()

	return _singles


## Há cerca, muro ou outra peça da beira da estrada a menos de margin metros dali?
static func is_near(spot: Vector2, margin: float) -> bool:
	var cell: Vector2i = Vector2i((spot / CELL).floor())

	_read()

	for index in 9:
		@warning_ignore("integer_division")
		var there: Vector2i = cell + Vector2i(index % 3 - 1, index / 3 - 1)

		for taken in _by_cell.get(there, PackedVector3Array()):
			if Vector2(taken.x, taken.y).distance_to(spot) < taken.z + margin:
				return true

	return false


## Os pés de um trecho: count vãos ao lado da linha, a partir de from metros dela. side: 1 à
## direita de quem a segue. Saem na ordem em que a frente (+z do vão) olha para a estrada.
static func feet_of(line: RoadLine, side: float, from: float, count: int) -> PackedVector2Array:
	var feet: PackedVector2Array = PackedVector2Array()

	for index in count + 1:
		feet.append(line.beside(from + index * SPAN, side * (line.half + aside_of(line))))

	if side > 0.0:
		feet.reverse()

	return feet


static func _read() -> void:
	if _is_read:
		return

	_is_read = true

	if not FileAccess.file_exists(PATH):
		return

	var document: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var lines: Array[RoadLine] = RoadLine.all_of(WildsTrails.of_floor(1, Wilds.DEFAULT_SEED))

	for entry: Array in document["runs"]:
		var run: Run = Run.new()

		run.kind = StringName(entry[0] as String)
		run.number = _runs.size()
		run.feet = feet_of(lines[int(entry[1])], entry[2], entry[3], int(entry[4]))
		@warning_ignore("integer_division")
		run.middle = run.feet[run.feet.size() / 2]
		run.reach = maxf(run.middle.distance_to(run.feet[0]), run.middle.distance_to(run.feet[-1]))
		_runs.append(run)

		for foot in run.feet:
			_take(foot, SPAN * 0.5)

	for entry: Array in document["singles"]:
		var single: Single = Single.new()

		single.kind = StringName(entry[0] as String)
		single.number = _singles.size()
		single.at = Vector2(entry[1], entry[2])
		single.turn = deg_to_rad(entry[3])
		_singles.append(single)
		_take(single.at, ROOM[single.kind])


static func _take(spot: Vector2, room: float) -> void:
	var cell: Vector2i = Vector2i((spot / CELL).floor())
	var taken: PackedVector3Array = _by_cell.get(cell, PackedVector3Array())

	taken.append(Vector3(spot.x, spot.y, room))
	_by_cell[cell] = taken
