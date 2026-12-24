class_name BarrowWelcome
extends Node3D
## O povo que espera a Old Barrow: um minuto antes de ela deitar numa parada, gente de perto vem
## com lanternas de vara e de papel, forma duas filas na beira da pista, acena quando ela chega e
## volta para casa quando ela parte. Números do Claude, dono não escolheu nenhum.

const COUNT: int = 12
const COMES_BEFORE: float = 65.0
## Só existe com o jogador a esta distância da parada.
const WAKE: float = 170.0
const SLEEP: float = 210.0
const LOOK_SECONDS: float = 0.5
const ASIDE: float = 14.5
const GAP: float = 2.7
const FROM: float = 42.0
const PACE: float = 1.3
const GOING_SECONDS: float = 45.0
const PAPER_SIZE: float = 1.7
const LIGHT: Color = Color(1.0, 0.68, 0.34)
const LIGHT_ENERGY: float = 1.6
const LIGHT_REACH: float = 7.0
const LIGHT_STEP: int = 4
const WAVE: StringName = &"ual2/Idle_Rail_Call"

var barrow: OldBarrow
var ground: RoadGround
var listener: Node3D
## A parada em que há gente agora (-1: nenhuma).
var halt: int = -1

var _people: Array[RoadWalker] = []
var _look_left: float = 0.0
var _going: float = 0.0


func _init(old_barrow: OldBarrow, road_ground: RoadGround, who_looks: Node3D) -> void:
	name = "Welcome"
	barrow = old_barrow
	ground = road_ground
	listener = who_looks


func _process(delta: float) -> void:
	_look_left -= delta

	if _look_left <= 0.0:
		_look_left = LOOK_SECONDS
		look_around(barrow.clock.call())

	if halt >= 0:
		_live(barrow.clock.call(), delta)


func look_around(clock: float) -> void:
	if halt >= 0 and (_hero_away(halt) > SLEEP or _going > GOING_SECONDS):
		_send_home()

	for index in barrow.road.halts.size():
		if halt < 0 and _hero_away(index) < WAKE and _is_expected(index, clock):
			_gather(index)


func people() -> Array[RoadWalker]:
	return _people


## Falta pouco para ela chegar à parada, ou já está deitada nela.
func _is_expected(index: int, clock: float) -> bool:
	return (
		barrow.timetable.seconds_until(index, clock) < COMES_BEFORE
		or barrow.timetable.moment_at(clock).halt == index
	)


## Lugar de cada um na fila, e o rumo de fora da pista.
func place_of(index: int, number: int) -> Array[Vector2]:
	var side: float = 1.0 if number % 2 == 0 else -1.0
	@warning_ignore("integer_division")
	var along: float = (number / 2 - (COUNT / 2 - 1) * 0.5) * GAP
	var travelled: float = barrow.road.halts[index]["travelled"] + along
	var out: Vector2 = barrow.road.heading_at(travelled).orthogonal() * side

	return [barrow.road.point_at(travelled) + out * (ASIDE + 0.5 * (number % 3)), out]


func _hero_away(index: int) -> float:
	var spot: Vector2 = barrow.road.point_at(barrow.road.halts[index]["travelled"])

	return spot.distance_to(Vector2(listener.global_position.x, listener.global_position.z))


func _gather(index: int) -> void:
	var is_late: bool = (
		barrow.timetable.seconds_until(index, barrow.clock.call()) < FROM / PACE
		or barrow.timetable.moment_at(barrow.clock.call()).halt == index
	)

	halt = index
	_going = 0.0

	for number in COUNT:
		var place: Array[Vector2] = place_of(index, number)
		var person: RoadWalker = BeatWalker.new_walker(RoadWalker) as RoadWalker
		var dyes: Array[Color] = VillageFolk.DYES

		person.body_scene = VillageFolk.BODIES[(number * 3 + index) % VillageFolk.BODIES.size()]
		person.hair_color = PlaceCrew.HAIR_COLORS[number % PlaceCrew.HAIR_COLORS.size()]
		person.ground = ground.height
		person.gives_way_to = listener
		# Quem chega em cima da hora já encontra as filas formadas.
		person.position = ground.at(place[0] if is_late else _home_of(place, number))
		person.ready.connect(VillageFolk._dress.bind(person, dyes[(number + 3) % dyes.size()]))
		add_child(person)
		_people.append(person)

	_hand_out.call_deferred()


## De onde cada um vem: de fora, cada qual de um lado.
func _home_of(place: Array[Vector2], number: int) -> Vector2:
	return place[0] + place[1].rotated(sin(number * 2.4) * 0.5) * (FROM + number % 4 * 3.0)


func _hand_out() -> void:
	for number in _people.size():
		var is_paper: bool = number % 3 == 2
		var held: Node3D = _people[number].carry(
			"paper_lantern" if is_paper else "lantern_pole",
			RoadWalker.HAND_BONE,
			Vector3(0.0, 0.0, 0.03),
			PI,
			PAPER_SIZE if is_paper else 1.0
		)

		if number % LIGHT_STEP == 0:
			var lamp: OmniLight3D = OmniLight3D.new()

			lamp.light_color = LIGHT
			lamp.light_energy = LIGHT_ENERGY
			lamp.omni_range = LIGHT_REACH
			lamp.position = Vector3(0.0, 0.7, -0.3)
			held.add_child(lamp)


func _live(clock: float, delta: float) -> void:
	var is_expected: bool = _is_expected(halt, clock)
	var barrow_at: Vector2 = barrow.whereabouts()

	_going = 0.0 if is_expected else _going + delta

	for number in _people.size():
		var place: Array[Vector2] = place_of(halt, number)
		var target: Vector2 = place[0] if is_expected else _home_of(place, number)
		var is_waving: bool = barrow_at.distance_to(place[0]) < 45.0 and number % 2 == 0
		var pose: StringName = WAVE if is_waving else _people[number].idle_animation

		_people[number].go(target, barrow_at, pose, PACE, delta)


func _send_home() -> void:
	halt = -1

	for person in _people:
		person.queue_free()

	_people.clear()
