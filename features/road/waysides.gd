class_name Waysides
extends Node3D
## Os lugares da beira das estradas do andar 1 (WaysidePlan): cada um é montado quando o herói chega
## a uma distância em que já se vê e desfeito depois que ele se afasta, um por vez. A fumaça e os
## cercados existem desde o começo: quem cuida deles (ChimneySmoke, CreatureRings) olha uma vez só.
## Números do Claude.

const LOOK_SECONDS: float = 0.25
## Metros a mais do que se vê para montar, e para desfazer.
const WAKE_ROOM: float = 40.0
const SLEEP_ROOM: float = 110.0
## Os bichos do cercado do pastor: onde (à direita, à frente), dentro de que meio lado.
const PEN_AT: Vector2 = Vector2(3.0, -0.8)
const PEN_HALF: float = 1.5
const PEN_SPOTS: Array[Vector2] = [Vector2(-0.8, -0.8), Vector2(0.9, 0.5), Vector2(-0.6, 1.1)]
const PEN_SPECIES: Array[Creature.Species] = [Creature.Species.PIG, Creature.Species.COW]
const PEN_COUNTS: Array[int] = [3, 2]


## Um cercado no campo: o chão é o do mundo.
class FieldPen:
	extends CreaturePen

	var ground: Callable

	func floor_at(x: float, z: float) -> float:
		return ground.call(x, z)


var ground: Callable

var _day_night: DayNightCycle
var _listener: Node3D
var _raised: Dictionary[int, Wayside] = {}
var _left: float = 0.0
var _settled_at: Vector2 = Vector2.INF


func _init(world_ground: Callable, day_night: DayNightCycle, listener: Node3D) -> void:
	name = "Waysides"
	ground = world_ground
	_day_night = day_night
	_listener = listener

	for place in WaysidePlan.spots():
		_smoke(place)


func _process(delta: float) -> void:
	_left -= delta

	if _left <= 0.0:
		_left = LOOK_SECONDS
		var focus: Vector3 = _listener.global_position
		var flat: Vector2 = Vector2(focus.x, focus.z)

		if flat != _settled_at:
			look_around(flat)


## Desfaz os de longe e monta um: o mais perto dos que faltam.
func look_around(here: Vector2) -> void:
	var nearest: WaysidePlan.Spot = null
	var nearest_distance: float = INF

	for place in WaysidePlan.spots():
		var away: float = place.at.distance_to(here)
		var reach: float = Wayside.reach_of(place.kind)

		if _raised.has(place.number):
			if away > reach + SLEEP_ROOM:
				_raised[place.number].queue_free()
				_raised.erase(place.number)
		elif away < reach + WAKE_ROOM:
			if away < nearest_distance:
				nearest = place
				nearest_distance = away

	if nearest != null:
		_raised[nearest.number] = Wayside.new(nearest, ground, _day_night, _listener)
		add_child(_raised[nearest.number])
		_settled_at = Vector2.INF  # Ainda pode faltar outro lugar na próxima batida.
	else:
		_settled_at = here


## Falta montar algum que daqui já se veria?
func is_settled(here: Vector2) -> bool:
	return WaysidePlan.spots().all(
		func(place: WaysidePlan.Spot) -> bool:
			return (
				_raised.has(place.number)
				or place.at.distance_to(here) >= Wayside.reach_of(place.kind) + WAKE_ROOM
			)
	)


func raised() -> Array[Wayside]:
	return _raised.values()


## Os bichos dos pastores, para CreatureRings. walked: o chão com as crateras.
func beast_pens(walked: Callable) -> Array[CreaturePen]:
	var found: Array[CreaturePen] = []

	for place in WaysidePlan.spots():
		if place.kind != &"hut":
			continue

		var pen: FieldPen = FieldPen.new()
		var middle: Vector2 = place.beside(PEN_AT.x, PEN_AT.y)
		var kind: int = found.size() % PEN_SPECIES.size()

		pen.name = "WaysidePen%d" % place.number
		pen.ground = walked
		pen.species = PEN_SPECIES[kind]
		pen.area = Rect2(middle - Vector2.ONE * PEN_HALF, Vector2.ONE * PEN_HALF * 2.0)

		for index in PEN_COUNTS[kind]:
			pen.spots.append(middle + PEN_SPOTS[index])

		add_child(pen)
		found.append(pen)

	return found


func _smoke(place: WaysidePlan.Spot) -> void:
	var frame: Transform3D = Wayside.frame_of(place, ground)

	for entry: Array in WaysideRecipes.PIECES[place.kind]:
		if place.kind in Wayside.UNLIT:
			continue

		for at: Array in Wayside.marks_of(entry[1], "smoke", entry[0]):
			var mouth: Marker3D = Marker3D.new()
			var turned: Vector3 = Vector3(at[0], at[1], at[2]).rotated(
				Vector3.UP, deg_to_rad(entry[4])
			)

			mouth.position = frame * (Vector3(entry[2], 0.0, entry[3]) + turned)
			mouth.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
			add_child(mouth)
