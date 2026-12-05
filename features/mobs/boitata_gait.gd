class_name BoitataGait
extends RefCounted
## Rastejar do Boitatá: um ponto-guia anda em arcos suaves até o alvo (raio de curva mínimo, como
## um bicho comprido de verdade) e o peito serpenteia de um lado para o outro dele. A onda é
## função da distância percorrida, não do tempo: parado, o peito não mexe, e o corpo que vem atrás
## pelo mesmo caminho nunca patina de lado.

const MIN_TURN_RADIUS: float = 3.4
const ACCELERATION: float = 5.5
const BRAKING: float = 11.0
## Virando muito, anda mais devagar (curva mais fechada, sem rodear o alvo para sempre).
const SHARP_TURN_SPEED_SHARE: float = 0.45
## Metros de caminho por onda inteira do serpentear.
## Curva mais fechada da onda = WEAVE_LENGTH² / (4π² · largura) ≈ 2,3 m: o corpo de 1 m não amassa.
const WEAVE_LENGTH: float = 8.5
## Largura da onda para cada lado: devagar (x) e na velocidade de caça (y).
const WEAVE_REACH: Vector2 = Vector2(0.8, 0.45)
const WEAVE_SPEEDS: Vector2 = Vector2(2.2, 7.2)
## A largura muda aos poucos ao longo do caminho (metros até ~63% do novo valor).
const WEAVE_SETTLE_METERS: float = 3.0
const STOPPED_SPEED: float = 0.02
## Folga do ponto-guia a tronco e pedra, além do raio deles: meio corpo (0,5 m) mais a largura
## máxima da onda do peito (0,8 m). O peito, que serpenteia em volta do guia, não entra neles.
const BLOCKER_CLEARANCE: float = 1.3
## Folga quando dois bloqueios apertam o guia ao mesmo tempo: só a esfera de 0,25 m do peito mais
## folga, para passar por um vão de uns 2,5 m entre troncos em vez de ficar preso.
const SQUEEZE_CLEARANCE: float = 0.6

## Ponto-guia no chão (y não é usado) e rumo deitado dele.
var position: Vector3 = Vector3.ZERO
var heading: Vector3 = Vector3.FORWARD
var speed: float = 0.0
var travelled: float = 0.0
## (posição) -> troncos e pedras em volta, cada um (x, z, raio) no mundo; vazio = anda livre.
var blockers: Callable

var _weave_reach: float = WEAVE_REACH.x


func _init(start: Vector3, start_heading: Vector3) -> void:
	position = start
	heading = Vector3(start_heading.x, 0.0, start_heading.z).normalized()


## Anda um quadro na direção de `target` tentando chegar a `wanted_speed`.
func advance(delta: float, target: Vector3, wanted_speed: float) -> void:
	var to_target: Vector3 = Vector3(target.x - position.x, 0.0, target.z - position.z)
	var turn_needed: float = heading.signed_angle_to(to_target, Vector3.UP)
	var turn_share: float = absf(turn_needed) / PI
	var cornering_speed: float = wanted_speed * lerpf(1.0, SHARP_TURN_SPEED_SHARE, turn_share)
	var pace: float = ACCELERATION if cornering_speed > speed else BRAKING
	var step: float
	var turn_limit: float
	var weave_goal: float

	speed = move_toward(speed, cornering_speed, pace * delta)
	step = speed * delta

	if speed < STOPPED_SPEED or to_target.length_squared() < 0.0001:
		return

	turn_limit = step / MIN_TURN_RADIUS
	heading = heading.rotated(Vector3.UP, clampf(turn_needed, -turn_limit, turn_limit))
	position += heading * step
	travelled += step
	_slide_around_blockers()
	weave_goal = lerpf(
		WEAVE_REACH.x, WEAVE_REACH.y, smoothstep(WEAVE_SPEEDS.x, WEAVE_SPEEDS.y, speed)
	)
	_weave_reach = lerpf(_weave_reach, weave_goal, 1.0 - exp(-step / WEAVE_SETTLE_METERS))


## Lado direito do rumo (deitado).
func side() -> Vector3:
	return heading.cross(Vector3.UP)


## Onde o peito toca o chão agora (x, z; a altura é de quem conhece o relevo).
func chest() -> Vector3:
	return position + side() * (_weave_reach * sin(travelled / WEAVE_LENGTH * TAU))


## Tronco ou pedra no caminho: o guia sai para a borda deles e o rumo passa a escorregar rente a
## ela, em vez de atravessar. De frente, contorna pela direita. Entre dois ao mesmo tempo (vão
## estreito) a folga cai para SQUEEZE_CLEARANCE: com a folga cheia os dois círculos se empurrariam
## e o bicho ficaria preso na boca do vão.
func _slide_around_blockers() -> void:
	var nearby: PackedVector3Array = (
		blockers.call(position) if blockers.is_valid() else PackedVector3Array()
	)
	var touching: Array[Vector3] = []
	var clearance: float

	for blocker in nearby:
		if _flat_distance_to(blocker) < blocker.z + BLOCKER_CLEARANCE:
			touching.append(blocker)

	clearance = BLOCKER_CLEARANCE if touching.size() == 1 else SQUEEZE_CLEARANCE

	for blocker in touching:
		_slide_around(blocker, clearance)


func _flat_distance_to(blocker: Vector3) -> float:
	return Vector2(position.x - blocker.x, position.z - blocker.y).length()


func _slide_around(blocker: Vector3, clearance: float) -> void:
	var center: Vector3 = Vector3(blocker.x, position.y, blocker.y)
	var away: Vector3 = Vector3(position.x - center.x, 0.0, position.z - center.z)
	var reach: float = blocker.z + clearance
	var normal: Vector3
	var sliding: Vector3

	if away.length() >= reach:
		return

	normal = away.normalized() if away.length_squared() > 0.0001 else -heading
	position = center + normal * reach
	sliding = heading - normal * minf(heading.dot(normal), 0.0)
	heading = (
		sliding.normalized() if sliding.length_squared() > 0.0001 else normal.cross(Vector3.UP)
	)
