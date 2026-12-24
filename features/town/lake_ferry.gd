class_name LakeFerry
extends AnimatableBody3D
## A barca do Grande Lago, entre o trapiche da Lakeside Halt e o da ilha. Espera no trapiche em que
## chegou; parte pouco depois de o herói subir, ou quando ele toca o sino do outro lado. Leva quem
## está em cima dela, como a Old Barrow. Referências: a barca de Leyndell e o elevador de Elden
## Ring, que se chamam dos dois lados. Números do Claude.

signal arrived(side: int)

## Velocidade no meio da água.
const SPEED: float = 6.5
## Metros em que ela ganha e perde velocidade, e a menor que tem encostando.
const EASE: float = 22.0
const SLOWEST: float = 0.7
## Tempo entre o herói pisar nela e ela soltar a corda.
const BOARDING_SECONDS: float = 2.5
## O convés: meia largura e meio comprimento em que alguém está a bordo, e até que altura.
const ABOARD: Vector3 = Vector3(2.2, 3.4, 5.4)
const BOB: Vector2 = Vector2(0.05, 0.9)
const LEAN: float = 0.012

## As duas paradas, no mundo (altura da água), e em qual ela está ou para qual vai.
var stops: Array[Vector3] = []
var side: int = 0
var is_moving: bool = false
var speed: float = SPEED
var deck: Vector3 = ABOARD
## Quanto o caminho cai no meio, como um cabo com peso (na água, nada).
var sag: float = 0.0
## Giro da peça em volta do rumo.
var facing: float = 0.0

var _listener: Node3D
var _travelled: float = 0.0
var _aboard: float = 0.0
var _clock: float = 0.0
## Só parte de novo depois de o herói descer: quem chegou não é levado de volta.
var _is_ready: bool = true


func _init(ends: Array[Vector3], listener: Node3D) -> void:
	name = "LakeFerry"
	sync_to_physics = false
	stops = ends
	_listener = listener
	position = ends[0]


func _physics_process(delta: float) -> void:
	_clock += delta

	if is_moving:
		_sail(delta)
	else:
		_wait(delta)

	var spot: Vector3 = spot_at(_travelled / length())
	var swing: float = sin(_clock * BOB.y)
	var way: Vector3 = stops[1] - stops[0]

	global_transform = Transform3D(
		Basis(Vector3.UP, atan2(way.x, way.z) + facing) * Basis(Vector3.BACK, LEAN * swing),
		spot + Vector3.UP * BOB.x * sin(_clock * BOB.y * 1.7)
	)


## O sino do trapiche `from`: a barca vem, se está do outro lado.
func call_to(from: int) -> void:
	if not is_moving and side != from:
		_cast_off()


func is_aboard(who: Node3D) -> bool:
	var here: Vector3 = to_local(who.global_position)

	return absf(here.x) < deck.x and absf(here.z) < deck.z and here.y > -0.1 and here.y < deck.y


func length() -> float:
	return stops[0].distance_to(stops[1])


## Onde ela está a essa parte do caminho.
func spot_at(share: float) -> Vector3:
	return stops[0].lerp(stops[1], share) + Vector3.DOWN * sag * 4.0 * share * (1.0 - share)


func _wait(delta: float) -> void:
	if not is_aboard(_listener):
		_is_ready = true
		_aboard = 0.0
	elif _is_ready:
		_aboard += delta

	if _aboard > BOARDING_SECONDS:
		_cast_off()


func _cast_off() -> void:
	is_moving = true
	side = 1 - side
	_aboard = 0.0


func _sail(delta: float) -> void:
	var goal: float = length() * side
	var to_end: float = minf(_travelled, length() - _travelled)
	var pace: float = lerpf(SLOWEST, speed, sqrt(clampf(to_end / EASE, 0.0, 1.0)))

	_travelled = move_toward(_travelled, goal, pace * delta)

	if is_equal_approx(_travelled, goal):
		_travelled = goal
		is_moving = false
		_is_ready = not is_aboard(_listener)
		arrived.emit(side)
