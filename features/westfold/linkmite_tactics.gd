class_name LinkmiteTactics
extends ArmorTactics
## O Linkmite: de frente a casca segura o golpe de mão; de longe ele se fecha, avisa, e rola em
## linha reta. Quem sai da frente com ferro ou pedra atrás o vê bater e virar de barriga para cima,
## sem casca, por uns segundos. Referência: o Konchu de Monster Hunter Rise (rola, e bater nele de
## lado o vira) e o Rolling Goron. Distâncias e tempos: números do Claude.

enum Step { WALK, CURL, ROLL }

const ROLE: String = "linkmite"
const SIGHT: float = 13.0
const HILL: float = 6.0
## Rola de entre estas distâncias; mais perto morde.
const ROLL_FROM: Vector2 = Vector2(4.0, 12.0)
const CURL_SECONDS: float = 0.8
const ROLL_SECONDS: float = 1.7
const ROLL_SPEED: float = 10.5
const ROLL_EVERY: float = 5.0
const HIT_REACH: float = 1.35
## O acerto da roda (segundo, parte da energia, alcance, arco) e a espera depois dele.
const ROLL_STRIKE: Vector4 = Vector4(0.0, 1.0, 1.8, 360.0)
const AFTER_ROLL: float = 0.6
const FLIP_SECONDS: float = 4.0
## Avançou no rumo dele menos que esta parte do passo: bateu em alguma coisa, até 45 graus de lado.
const BLOCKED_SHARE: float = 0.5

var _step: Step = Step.WALK
var _left: float = 0.0
var _wait: float = 1.5
var _way: Vector3 = Vector3.ZERO
var _usual: Callable
var _flipped_until: float = -1.0
var _steps: Dictionary[Step, Callable] = {
	Step.WALK: _walk,
	Step.CURL: _curl,
	Step.ROLL: _roll,
}


func _init() -> void:
	role = ROLE
	storey = HILL


func hunt_of(creature: Creature, usual: Callable) -> Callable:
	_usual = usual

	return _go.bind(creature)


func sight(_species: Creature.Species) -> float:
	return SIGHT


## A casca, menos de barriga para cima e enquanto se fecha.
func has_shield() -> bool:
	return _step == Step.WALK and _flipped_until < 0.0


func is_balled() -> bool:
	return _step != Step.WALK


func is_flipped(creature: Creature) -> bool:
	return _flipped_until > creature._seconds


func _go(delta: float, creature: Creature) -> void:
	_wait = maxf(_wait - delta, 0.0)
	_flipped_until = -1.0
	_steps[_step].call(delta, creature)


func _walk(delta: float, creature: Creature) -> void:
	var distance: float = creature._distance_to_prey()

	if _wait <= 0.0 and distance >= ROLL_FROM.x and distance <= ROLL_FROM.y:
		_step = Step.CURL
		_left = CURL_SECONDS
		creature._voice.sound(CreatureVoice.Phase.WINDUP)

		return

	_usual.call(delta)


func _curl(delta: float, creature: Creature) -> void:
	var to_prey: Vector3 = creature._flat(creature.prey.global_position - creature.global_position)

	creature._face(to_prey, delta)
	_left -= delta

	if _left <= 0.0:
		_step = Step.ROLL
		_left = ROLL_SECONDS
		_way = to_prey.normalized()


func _roll(delta: float, creature: Creature) -> void:
	var before: Vector3 = creature.global_position

	_left -= delta
	creature._face(_way, delta)
	creature._move_along(_way, ROLL_SPEED, delta, false)

	if creature._distance_to_prey() < HIT_REACH * creature.size:
		ArtStrike.land(creature, {}, ROLL_STRIKE, 1)
		creature._cooldown = AFTER_ROLL
		_uncurl()
	elif (creature.global_position - before).dot(_way) < ROLL_SPEED * delta * BLOCKED_SHARE:
		_uncurl()
		_flipped_until = creature._seconds + FLIP_SECONDS
		creature._stun = FLIP_SECONDS
		creature._voice.sound(CreatureVoice.Phase.STRIKE)
	elif _left <= 0.0:
		_uncurl()


func _uncurl() -> void:
	_step = Step.WALK
	_wait = ROLL_EVERY
