class_name BarrowHalts
extends Node3D
## As paradas da Old Barrow na beira da estrada: um poste com a placa que diz quando ela passa, um
## banco e uma lanterna. A placa conta o tempo de verdade (BarrowTimetable), para ninguém esperar
## à toa. Números do Claude, dono não escolheu.

## Do meio da estrada para o lado, fora da pista dela, e quanto atrás do meio dela: ao pé da cauda,
## por onde se embarca.
const ASIDE: float = 13.0
const BEHIND: float = 31.0
const SIGHT: float = 140.0
const READ_DISTANCE: float = 26.0
const TICK_SECONDS: float = 0.5
const HERE_TEXT: String = "%s\nOld Barrow is here\nleaves in %s"
const WAIT_TEXT: String = "%s\nOld Barrow calls\nin %s"

var barrow: OldBarrow

var _stops: Array[Node3D] = []
var _wait: float = 0.0


func _init(walker: OldBarrow) -> void:
	name = "Halts"
	barrow = walker


func _ready() -> void:
	for halt in barrow.road.halts:
		_stops.append(_stop(float(halt["travelled"]) - BEHIND))
		add_child(_stops.back())
		barrow.rhyme.add_to(_stops.back(), _stops.size() - 1)


func _process(delta: float) -> void:
	_wait -= delta

	if _wait > 0.0:
		return

	_wait = TICK_SECONDS

	for index in _stops.size():
		var away: float = _stops[index].position.distance_to(barrow.listener.global_position)
		var plate: Label3D = _stops[index].get_node("Plate")

		_stops[index].visible = away < SIGHT
		plate.visible = away < READ_DISTANCE

		if plate.visible:
			plate.text = text_of(index)


## O que a placa da parada diz agora.
func text_of(halt: int) -> String:
	var clock: float = barrow.clock.call()
	var moment: BarrowTimetable.Moment = barrow.timetable.moment_at(clock)
	var halt_name: String = barrow.road.halts[halt]["name"]

	if moment.halt == halt:
		return HERE_TEXT % [halt_name, clock_text(moment.seconds_left)]

	return WAIT_TEXT % [halt_name, clock_text(barrow.timetable.seconds_until(halt, clock))]


static func clock_text(seconds: float) -> String:
	var whole: int = maxi(ceili(seconds), 0)

	@warning_ignore("integer_division")
	return "%d:%02d" % [whole / 60, whole % 60]


func _stop(travelled: float) -> Node3D:
	var stop: Node3D = Node3D.new()
	var heading: Vector2 = barrow.road.heading_at(travelled, 9.0)
	var spot: Vector2 = barrow.road.point_at(travelled) + Vector2(heading.y, -heading.x) * ASIDE
	var plate: Label3D = Label3D.new()

	stop.position = Vector3(spot.x, barrow.ground.call(spot.x, spot.y), spot.y)
	stop.basis = Basis.looking_at(Vector3(-heading.y, 0.0, heading.x), Vector3.UP, true)
	_put(stop, "res://art/town/signpost.gltf", Vector3(0.0, 0.76, 0.0))
	_put(stop, "res://art/town/park_bench.gltf", Vector3(3.4, 0.87, -0.4))
	_put(stop, "res://art/old_barrow/lantern.gltf", Vector3(0.0, 2.75, 0.45))
	plate.name = "Plate"
	plate.position = Vector3(0.0, 4.4, 0.0)
	plate.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	plate.font_size = 44
	plate.outline_size = 12
	plate.pixel_size = 0.0055
	stop.add_child(plate)

	return stop


static func _put(stop: Node3D, path: String, at: Vector3) -> void:
	var item: Node3D = (load(path) as PackedScene).instantiate()

	item.position = at
	stop.add_child(item)
