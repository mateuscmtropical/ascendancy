class_name IdleGestures
extends RefCounted
## Quando e qual trejeito um corpo parado faz: olhar em volta, trocar o peso de perna, rolar os
## ombros, espreguiçar. Sorteio com semente própria (cada morador no seu ritmo, a multidão nunca
## em coro) e nunca o mesmo trejeito duas vezes seguidas. Mexeu, o trejeito sai na hora (em
## RELEASE_SECONDS, sem estalo) e a contagem recomeça. Só tempo e escolha; a pose é do
## BodyAccents.

enum Gesture { NONE, LOOK_AROUND, SHIFT_WEIGHT, ROLL_SHOULDERS, STRETCH }

const GESTURES: Array[Gesture] = [
	Gesture.LOOK_AROUND,
	Gesture.SHIFT_WEIGHT,
	Gesture.ROLL_SHOULDERS,
	Gesture.STRETCH,
]
const SECONDS_BY_GESTURE: Dictionary[Gesture, float] = {
	Gesture.LOOK_AROUND: 3.6,
	Gesture.SHIFT_WEIGHT: 3.4,
	Gesture.ROLL_SHOULDERS: 2.2,
	Gesture.STRETCH: 3.0,
}
const RELEASE_SECONDS: float = 0.12
## Cada espera sai entre (1 - x) e (1 + x) vezes a pedida.
const WAIT_SPREAD: float = 0.3
## Amplitude própria de cada corpo: uns gesticulam largo, outros contidos.
const MIN_VIGOR: float = 0.8
const MAX_VIGOR: float = 1.2

var gesture: Gesture = Gesture.NONE
## Os trejeitos que entram no sorteio (quem segura algo encostado no chão não mexe os braços).
var choices: Array[Gesture] = GESTURES
## Onde o trejeito está, de 0 a 1.
var progress: float = 0.0
## Para que lado o trejeito começa (1 = esquerda do corpo, -1 = direita).
var side: float = 1.0
## Força do trejeito: 1 tocando, cai a 0 quando o corpo mexe.
var weight: float = 0.0
var vigor: float = 1.0

var _first_wait_seconds: float
var _gap_seconds: Vector2
var _wait_left: float = 0.0
var _last_index: int = -1
var _was_still: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## first_wait_seconds: parado há quanto tempo vem o primeiro; gap_seconds: entre um e outro
## (mínimo, máximo).
func _init(seed_value: int, first_wait_seconds: float, gap_seconds: Vector2) -> void:
	_rng.seed = seed_value
	_first_wait_seconds = first_wait_seconds
	_gap_seconds = gap_seconds
	vigor = _rng.randf_range(MIN_VIGOR, MAX_VIGOR)
	_wait_left = _spread(_first_wait_seconds)


## Valor da curva keys (x crescente de 0 a 1, y = valor) em t, macio entre as chaves.
static func curve_value(keys: Array[Vector2], t: float) -> float:
	for index in range(1, keys.size()):
		var from: Vector2 = keys[index - 1]
		var to: Vector2 = keys[index]

		if t <= to.x:
			return lerpf(from.y, to.y, smoothstep(from.x, to.x, t))

	return keys[-1].y


func advance(delta: float, is_still: bool) -> void:
	if not is_still:
		_release(delta)

		return

	_was_still = true

	if gesture == Gesture.NONE:
		_count_down(delta)

		return

	weight = move_toward(weight, 1.0, delta / RELEASE_SECONDS)
	progress += delta / SECONDS_BY_GESTURE[gesture]

	if progress >= 1.0:
		gesture = Gesture.NONE
		_wait_left = _spread(_rng.randf_range(_gap_seconds.x, _gap_seconds.y))


## Volta ao descanso já, sem soltar devagar (corpo que reaparece perto da câmera).
func rest() -> void:
	gesture = Gesture.NONE
	weight = 0.0
	_wait_left = _spread(_first_wait_seconds)


func is_resting() -> bool:
	return gesture == Gesture.NONE


## Começa gesture agora para o lado side (prints e testes; o sorteio passa por aqui).
func start(new_gesture: Gesture, new_side: float) -> void:
	gesture = new_gesture
	side = new_side
	progress = 0.0
	weight = 1.0


func _count_down(delta: float) -> void:
	var offset: int
	var new_side: float

	_wait_left -= delta

	if _wait_left > 0.0:
		return

	# Do último, anda de 1 a n-1 casas: nunca repete. O primeiro sai de qualquer um.
	offset = _rng.randi_range(1, choices.size() - 1) if _last_index >= 0 else _rng.randi()
	new_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_last_index = posmod(_last_index + offset, choices.size())
	start(choices[_last_index], new_side)


func _release(delta: float) -> void:
	if _was_still:
		_wait_left = _spread(_first_wait_seconds)

	_was_still = false
	weight = move_toward(weight, 0.0, delta / RELEASE_SECONDS)

	if weight == 0.0:
		gesture = Gesture.NONE


func _spread(seconds: float) -> float:
	return seconds * _rng.randf_range(1.0 - WAIT_SPREAD, 1.0 + WAIT_SPREAD)
