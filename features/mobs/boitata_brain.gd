class_name BoitataBrain
extends RefCounted
## Cabeça do Boitatá: em que estado ele está e o que quer fazer neste quadro (para onde rastejar,
## a que velocidade, que postura). Sem nós nem relógio próprio: quem chama dá o tempo e as
## posições, então roda igual em teste. Ronda perto de casa; viu o jogador, ergue-se e sibila,
## ruge (o aviso), persegue, dá o bote (recolhe antes) ou sopra fogo; se o jogador some ou o leva
## para longe de casa, volta. Golpe de magia o atordoa por um tempo que cresce com a energia.

signal state_changed(previous: State, next: State)

enum State {
	REST,
	WANDER,
	ALERT,
	ROAR,
	CHASE,
	COIL,
	STRIKE,
	INHALE,
	BREATH,
	RECOVER,
	STAGGER,
	RETURN,
}

## Estados que duram um tempo certo e passam sozinhos ao seguinte.
const SECONDS_BY_STATE: Dictionary[State, float] = {
	State.ALERT: 1.3,
	State.ROAR: 1.5,
	State.COIL: 0.6,
	State.STRIKE: 0.3,
	State.INHALE: 0.85,
	State.BREATH: 1.9,
	State.RECOVER: 0.8,
}
const NEXT_BY_STATE: Dictionary[State, State] = {
	State.ALERT: State.ROAR,
	State.ROAR: State.CHASE,
	State.COIL: State.STRIKE,
	State.STRIKE: State.RECOVER,
	State.INHALE: State.BREATH,
	State.BREATH: State.RECOVER,
	State.RECOVER: State.CHASE,
	State.STAGGER: State.CHASE,
}
const SPEED_BY_STATE: Dictionary[State, float] = {
	State.WANDER: 2.2,
	State.CHASE: 7.2,
	State.COIL: 0.6,
	State.STRIKE: 5.0,
	State.RETURN: 4.2,
}
## Estados em que ele já está em luta: o jogador sair de perto não o faz esquecer na hora.
const FIGHTING_STATES: Array[State] = [
	State.CHASE,
	State.COIL,
	State.STRIKE,
	State.INHALE,
	State.BREATH,
	State.RECOVER,
	State.STAGGER,
]
const NOTICE_DISTANCE: float = 38.0
const RENOTICE_DISTANCE: float = 20.0
const FORGET_DISTANCE: float = 62.0
## Ferido por magia, persegue quem lançou de bem mais longe.
const ENRAGED_FORGET_DISTANCE: float = 150.0
const DEFAULT_LEASH: float = 110.0
const HOME_REACH: float = 6.0
const DEFAULT_WANDER_REACH: float = 28.0
const WANDER_ARRIVE: float = 3.0
const REST_SECONDS: Vector2 = Vector2(3.0, 7.0)
## Distância do peito ao jogador para o bote (o pescoço e a cabeça alcançam ~5,5 m).
const BITE_DISTANCE: float = 6.2
## Caçando, o peito para a esta distância do alvo (o bote é do pescoço, não do corpo por cima).
const STAND_OFF_DISTANCE: float = 4.8
const BREATH_DISTANCE: Vector2 = Vector2(7.0, 15.0)
const BREATH_COOLDOWN_SECONDS: float = 11.0
const BITE_COOLDOWN_SECONDS: float = 1.2
## Energia do golpe (Impact.energy_at no corpo) -> segundos atordoado, entre estes limites.
const STAGGER_ENERGY: Vector2 = Vector2(25.0, 1500.0)
const STAGGER_SECONDS: Vector2 = Vector2(0.7, 3.0)

var state: State = State.REST
var seconds_in_state: float = 0.0
var home: Vector3 = Vector3.ZERO
## Até onde de casa ele ronda sem ninguém por perto (m).
var wander_reach: float = DEFAULT_WANDER_REACH
## Corda: perseguindo além disto de casa, desiste e volta (m).
var leash: float = DEFAULT_LEASH
## Para onde o peito quer ir e a que velocidade (0 = parado).
var travel_target: Vector3 = Vector3.ZERO
var travel_speed: float = 0.0
## Onde estava o alvo quando o bote ou o sopro foi decidido (a cabeça mira ali).
var attack_point: Vector3 = Vector3.ZERO
## De onde veio o último golpe que o atordoou.
var hit_origin: Vector3 = Vector3.ZERO

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _state_seconds: float = 0.0
var _seconds_to_breath: float = 0.0
var _seconds_to_bite: float = 0.0
var _forget_distance: float = FORGET_DISTANCE
var _think_by_state: Dictionary[State, Callable] = {
	State.REST: _think_rest,
	State.WANDER: _think_wander,
	State.ALERT: _think_timed,
	State.ROAR: _think_timed,
	State.CHASE: _think_chase,
	State.COIL: _think_coil,
	State.STRIKE: _think_strike,
	State.INHALE: _think_timed,
	State.BREATH: _think_timed,
	State.RECOVER: _think_timed,
	State.STAGGER: _think_timed,
	State.RETURN: _think_return,
}


func _init(home_position: Vector3, wander_seed: int) -> void:
	home = home_position
	travel_target = home_position
	_random.seed = wander_seed
	_state_seconds = _random.randf_range(REST_SECONDS.x, REST_SECONDS.y)


## Um quadro de decisão: `chest` é onde o peito está; `prey` o jogador (ignorado sem has_prey).
func think(delta: float, chest: Vector3, prey: Vector3, has_prey: bool) -> void:
	var prey_distance: float = _flat_distance(chest, prey) if has_prey else INF

	seconds_in_state += delta
	_seconds_to_breath -= delta
	_seconds_to_bite -= delta
	travel_speed = SPEED_BY_STATE.get(state, 0.0)
	_think_by_state[state].call(chest, prey, prey_distance)


## Levou um golpe com `energy` chegando ao corpo, vindo de `origin`. Fraco demais, ignora.
func take_hit(energy: float, origin: Vector3) -> void:
	var strength: float = inverse_lerp(STAGGER_ENERGY.x, STAGGER_ENERGY.y, energy)

	if energy < STAGGER_ENERGY.x:
		return

	hit_origin = origin
	_forget_distance = ENRAGED_FORGET_DISTANCE
	_enter(State.STAGGER)
	_state_seconds = lerpf(STAGGER_SECONDS.x, STAGGER_SECONDS.y, clampf(strength, 0.0, 1.0))


func is_fighting() -> bool:
	return FIGHTING_STATES.has(state)


## Quanto do estado atual já passou, 0 a 1 (estados sem duração: 0).
func state_progress() -> float:
	if _state_seconds <= 0.0:
		return 0.0

	return clampf(seconds_in_state / _state_seconds, 0.0, 1.0)


func _enter(next: State) -> void:
	var previous: State = state

	state = next
	seconds_in_state = 0.0
	_state_seconds = SECONDS_BY_STATE.get(next, 0.0)
	travel_speed = SPEED_BY_STATE.get(next, 0.0)
	state_changed.emit(previous, next)


func _think_timed(_chest: Vector3, _prey: Vector3, _prey_distance: float) -> void:
	if seconds_in_state >= _state_seconds:
		_enter(NEXT_BY_STATE[state])


func _think_rest(_chest: Vector3, _prey: Vector3, prey_distance: float) -> void:
	var away: Vector2 = Vector2.from_angle(_random.randf() * TAU) * wander_reach

	if prey_distance < NOTICE_DISTANCE:
		_enter(State.ALERT)

		return

	if seconds_in_state < _state_seconds:
		return

	travel_target = home + Vector3(away.x, 0.0, away.y) * sqrt(_random.randf())
	_enter(State.WANDER)


func _think_wander(chest: Vector3, _prey: Vector3, prey_distance: float) -> void:
	if prey_distance < NOTICE_DISTANCE:
		_enter(State.ALERT)

		return

	if _flat_distance(chest, travel_target) < WANDER_ARRIVE:
		_enter(State.REST)
		_state_seconds = _random.randf_range(REST_SECONDS.x, REST_SECONDS.y)


func _think_chase(chest: Vector3, prey: Vector3, prey_distance: float) -> void:
	var is_too_far_from_home: bool = _flat_distance(chest, home) > leash
	var is_in_breath_range: bool = (
		prey_distance > BREATH_DISTANCE.x and prey_distance < BREATH_DISTANCE.y
	)

	if prey_distance > _forget_distance or is_too_far_from_home:
		_forget_distance = FORGET_DISTANCE
		_enter(State.RETURN)

		return

	travel_target = prey

	if prey_distance < STAND_OFF_DISTANCE:
		travel_speed = 0.0

	if is_in_breath_range and _seconds_to_breath <= 0.0:
		attack_point = prey
		_seconds_to_breath = BREATH_COOLDOWN_SECONDS
		_enter(State.INHALE)

		return

	if prey_distance < BITE_DISTANCE and _seconds_to_bite <= 0.0:
		attack_point = prey
		_enter(State.COIL)


## Recolhendo para o bote ainda acompanha o alvo; o ponto do bote trava quando ele sai.
func _think_coil(chest: Vector3, prey: Vector3, prey_distance: float) -> void:
	if prey_distance < INF:
		attack_point = prey

	travel_target = attack_point
	_think_timed(chest, prey, prey_distance)


func _think_strike(chest: Vector3, prey: Vector3, prey_distance: float) -> void:
	travel_target = attack_point
	_seconds_to_bite = BITE_COOLDOWN_SECONDS
	_think_timed(chest, prey, prey_distance)


func _think_return(chest: Vector3, _prey: Vector3, prey_distance: float) -> void:
	travel_target = home

	if prey_distance < RENOTICE_DISTANCE and _flat_distance(chest, home) < leash * 0.5:
		_enter(State.ALERT)

		return

	if _flat_distance(chest, home) < HOME_REACH:
		_enter(State.REST)
		_state_seconds = _random.randf_range(REST_SECONDS.x, REST_SECONDS.y)


static func _flat_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()
