class_name BarrowTicks
extends Node
## Os Shellticks da barriga da Old Barrow: três, que ela pega em cada trecho entre paradas. Andar
## debaixo dela é atalho de quem não olha para cima. Limpa a barriga, ela agradece com um gemido
## manso. Números do Claude.

## No tronco dela: entre as patas, longe de onde elas pousam.
const SEATS: Array[Vector3] = [
	Vector3(3.2, BarrowRoom.BELLY_Y, 5.0),
	Vector3(-3.4, BarrowRoom.BELLY_Y, 0.5),
	Vector3(1.6, BarrowRoom.BELLY_Y, -5.5),
]
const NEAR: float = 170.0
const THANKS: AudioStream = preload("res://art/audio/creatures/cow_moo.tres")
const THANKS_PITCH: float = 0.42
const THANKS_LOUD: float = 90.0

## O tronco e a cabeça dela, quem ela carrega, e (x, z) -> chão: a Old Barrow os dá.
var hull: Node3D
var head: Node3D
var prey: Node3D
var ground: Callable
var riders: TickRiders

## O trecho (próxima parada) em que ela já pegou os dela.
var _leg: int = -1


func _init() -> void:
	name = "Ticks"


func follow(moment: BarrowTimetable.Moment, away: float) -> void:
	if moment.halt >= 0:
		_leg = -1

		return

	if _leg == moment.next_halt or away > NEAR or prey == null:
		return

	_leg = moment.next_halt

	if not is_instance_valid(riders):
		_catch()


func _catch() -> void:
	riders = TickRiders.new()
	riders.host = hull
	riders.prey = prey
	riders.ground = ground
	riders.is_water = func(_x: float, _z: float) -> bool: return false
	riders.top_level = true
	riders.cleared.connect(_thank)
	add_child(riders)
	SEATS.map(riders.seat)


func _thank() -> void:
	var hum: AudioStreamPlayer3D = Destruction.play_sound_at(
		THANKS, head.global_position, THANKS_LOUD, self
	)

	hum.pitch_scale = THANKS_PITCH
	hum.unit_size = 30.0
