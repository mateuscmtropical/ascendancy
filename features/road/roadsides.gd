class_name Roadsides
extends Node3D
## O que acompanha as estradas (RoadsidePlan), montado perto do herói e desfeito longe, um por vez:
## os trechos de cerca, muro e corrente (RoadsideRun) e as peças que ficam sozinhas.

const LOOK_SECONDS: float = 0.12
const WAKE_ROOM: float = 30.0
const SLEEP_ROOM: float = 90.0
## A lista curta cobre também os próximos 128 m de caminhada, em qualquer direção.
const LOOK_AHEAD: float = 128.0
const RUN_SEEN: float = 250.0
## Meio lado do chão em que as vacas de um pasto andam.
const GRAZED: float = 15.0
## Até onde se vê cada peça.
const SEEN: Dictionary[StringName, float] = {
	&"road_lamp": 250.0,
	&"milestone": 130.0,
	&"road_banner": 460.0,
	&"barrow_pole": 380.0,
	&"rick": 360.0,
	&"road_arch": 800.0,
}
const LAMP_COLOR: Color = Color(1.0, 0.72, 0.4)
const LAMP_ENERGY: float = 2.6
const LAMP_RANGE: float = 10.0

var ground: Callable
## Os trechos da estrada e as cercas dos pastos (FarmBelts).
var runs: Array[RoadsidePlan.Run] = []

var _day_night: DayNightCycle
var _listener: Node3D
var _runs: Dictionary[int, RoadsideRun] = {}
var _singles: Dictionary[int, Node3D] = {}
var _left: float = 0.0
var _last_search: Vector2 = Vector2.INF
var _near_runs: Array[RoadsidePlan.Run] = []
var _near_singles: Array[RoadsidePlan.Single] = []


func _init(world_ground: Callable, day_night: DayNightCycle, listener: Node3D) -> void:
	name = "Roadsides"
	ground = world_ground
	_day_night = day_night
	_listener = listener
	runs.append_array(RoadsidePlan.runs())
	runs.append_array(FarmPastures.fences(runs.size()))


## As vacas dos pastos, para CreatureRings. walked: o chão com as crateras.
func beast_pens(walked: Callable) -> Array[CreaturePen]:
	var found: Array[CreaturePen] = []

	for pasture in FarmPastures.pastures():
		var pen: Waysides.FieldPen = Waysides.FieldPen.new()
		var middle: Vector2 = pasture[1]

		pen.name = "Pasture%d" % found.size()
		pen.ground = walked
		pen.species = Creature.Species.COW
		pen.area = Rect2(middle - Vector2.ONE * GRAZED, Vector2.ONE * GRAZED * 2.0)
		pen.spots.append_array(pasture[2])
		add_child(pen)
		found.append(pen)

	return found


func _process(delta: float) -> void:
	_left -= delta

	if _left <= 0.0 and not WildsStreamer.is_underworld(_listener.global_position):
		_left = LOOK_SECONDS
		look_around(Vector2(_listener.global_position.x, _listener.global_position.z))


## Desfaz o que ficou longe e monta um trecho e uma peça: os mais perto dos que faltam.
func look_around(here: Vector2) -> void:
	var next_run: RoadsidePlan.Run = null
	var next_single: RoadsidePlan.Single = null
	var least: float = INF

	if here.distance_squared_to(_last_search) >= LOOK_AHEAD * LOOK_AHEAD:
		_gather_near(here)

	for run in _near_runs:
		var away: float = run.middle.distance_to(here) - run.reach - RUN_SEEN

		if _runs.has(run.number):
			if away > SLEEP_ROOM:
				_runs[run.number].queue_free()
				_runs.erase(run.number)
		elif away < WAKE_ROOM and away < least:
			least = away
			next_run = run

	least = INF

	for single in _near_singles:
		var distance: float = single.at.distance_to(here)
		var away: float = distance - SEEN[single.kind]

		if _singles.has(single.number):
			if away > SLEEP_ROOM:
				_singles[single.number].queue_free()
				_singles.erase(single.number)
		elif away < WAKE_ROOM and distance < least:
			least = distance
			next_single = single

	if next_run != null:
		_runs[next_run.number] = RoadsideRun.new(next_run, ground, RUN_SEEN)
		add_child(_runs[next_run.number])

	if next_single != null:
		_singles[next_single.number] = _raise(next_single)
		add_child(_singles[next_single.number])


## Mesmo critério e ordem do plano. Quem estava na cena continua na lista mesmo depois de um
## teletransporte: look_around o solta no próprio passo. A margem só afeta esta busca larga.
func _gather_near(here: Vector2) -> void:
	_last_search = here
	_near_runs.clear()
	_near_singles.clear()

	for run in runs:
		var reach: float = run.reach + RUN_SEEN + WAKE_ROOM + LOOK_AHEAD + 1.0

		if _runs.has(run.number) or run.middle.distance_squared_to(here) <= reach * reach:
			_near_runs.append(run)

	for single in RoadsidePlan.singles():
		var reach: float = SEEN[single.kind] + WAKE_ROOM + LOOK_AHEAD + 1.0

		if _singles.has(single.number) or single.at.distance_squared_to(here) <= reach * reach:
			_near_singles.append(single)


func _raise(single: RoadsidePlan.Single) -> Node3D:
	var goods: String = String(single.kind)
	var piece: Node3D = BuiltPiece.raise(WaysideRecipes.OWN, goods, true, SEEN[single.kind])
	var lamps: Array[OmniLight3D] = []

	piece.transform = Transform3D(
		Basis(Vector3.UP, single.turn),
		Vector3(single.at.x, float(ground.call(single.at.x, single.at.y)), single.at.y)
	)

	for at: Array in Wayside.marks_of(goods, "lamps"):
		lamps.append(
			BuiltPiece.lamp(Vector3(at[0], at[1], at[2]), LAMP_COLOR, LAMP_ENERGY, LAMP_RANGE)
		)

	if not lamps.is_empty():
		piece.add_child(LampRow.new(lamps, _day_night))

	return piece
