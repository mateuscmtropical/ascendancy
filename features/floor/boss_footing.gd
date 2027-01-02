class_name BossFooting
extends RefCounted
## Entre golpes o chefe rodeia o herói, recua de frente ou avança devagar. Depois de uma
## sequência de golpes do herói, pode responder assim que a abertura termina, com o aviso inteiro.

enum Way { CIRCLE, BACK, PRESS }

## Quanto pesa cada jeito.
const WEIGHTS: Dictionary[Way, float] = {Way.CIRCLE: 1.0, Way.BACK: 0.45, Way.PRESS: 0.35}
## Parte do passo e da corrida dele (speed no BossCatalog) que cada jeito toma: do passo, x; do que
## falta até a corrida, y. Quem corre muito mais do que anda tem outro par para isto (stalk): com a
## corrida dele, rodeando ele passava do passo e tocava a corrida, de lado e de costas.
const PACES: Dictionary[Way, Vector2] = {
	Way.CIRCLE: Vector2(1.0, 0.22), Way.BACK: Vector2(1.0, 0.12), Way.PRESS: Vector2(0.9, 0.0)
}
## Rodeando, puxa para esta distância do herói (m), por quanto da distância que falta.
const RING: float = 3.4
const PULL: float = 0.5
## Mais perto que isto não avança; mais longe que isto não recua (m).
const NEAR: float = 2.2
const FAR: float = 5.0
## Tempo para terminar o impacto ou a freada antes do passo, no máximo um quarto da abertura.
const FOLLOW_THROUGH: float = 0.22
## Out of the last blow of a chain, for who has the way back of each (returns in the BossCatalog):
## what of its clip he is still in goes by this many times faster, and the way back at this pace.
const STILL_PACE: float = 6.0
const BACK_PACE: float = 1.35
## Golpes levados na mesma abertura que ele atura, e a chance de cada um a mais provocar o troco.
const GREED: int = 2
const TEMPER: float = 0.45

var way: Way = Way.CIRCLE
var _is_stepping: bool = false

var _side: float = 1.0
var _blows: int = 0
var _is_fed_up: bool = false


## Uma abertura ou uma espera começa: sorteia o jeito de andar.
func begin(random: RandomNumberGenerator) -> void:
	way = Way.values()[random.rand_weighted(PackedFloat32Array(WEIGHTS.values()))]
	_side = -1.0 if random.randf() < 0.5 else 1.0
	_blows = 0
	_is_fed_up = false
	_is_stepping = false


## Um golpe do herói entrou com ele aberto.
func take_blow(boss: Boss) -> void:
	if boss.state() != Boss.State.OPEN:
		return

	_blows += 1
	_is_fed_up = _is_fed_up or (_blows > GREED and boss._random.randf() < TEMPER)


## Deu um passo neste quadro (o corpo troca o passo pelo de guarda).
func steps() -> bool:
	var has_stepped: bool = _is_stepping

	_is_stepping = false

	return has_stepped


## Um passo do chefe sem dar as costas ao herói. Quem avançou até perto dele passa a rodeá-lo:
## parado ali ele parecia esperar a vez.
func shift(boss: Boss, delta: float) -> void:
	var to_prey: Vector3 = boss._flat(boss.prey.global_position - boss.global_position)
	var speed: Vector2 = boss._info.get("stalk", boss._info["speed"])

	if boss.state() == Boss.State.OPEN and not boss._info.has("stalk"):
		speed.y = speed.x

	var step: Vector3 = pace(to_prey, speed)

	if step.is_zero_approx():
		way = Way.CIRCLE
		step = pace(to_prey, speed)

	boss._track(delta)
	_is_stepping = true
	boss._move_along(step, step.length(), delta, false)


## A abertura inteira é do herói. No fim, quem apanhou muito pode responder sem esperar
## outra pausa, salvo no berserk. Quem tem retorno próprio (returns) anda ao concluir o clipe.
func leaves(boss: Boss, delta: float) -> bool:
	var is_raging: bool = not BossCatalog.rage_of(boss.boss_id, boss.phase).is_empty()
	var move: StringName = &""

	if _is_fed_up and not is_raging and boss._clock >= boss._open_seconds:
		move = boss.pick_move(boss._distance_to_prey())

	if move != &"":
		boss._start_move(move)

		return true

	if _is_on_guard(boss):
		boss._boss_body().settle(boss._info.has("returns"))
		shift(boss, delta)

	return false


func _is_on_guard(boss: Boss) -> bool:
	var body: BossBody = boss._boss_body()
	var back: Vector2 = boss._info.get("returns", {}).get(boss._clip, Vector2.INF)
	var second: float

	if back == Vector2.INF:
		return boss._clock >= minf(FOLLOW_THROUGH, boss._open_seconds * 0.25)

	if not body._is_busy or body._animation_player == null:
		return true

	second = body._animation_player.current_animation_position
	body.keep_pace(STILL_PACE if second < back.x else BACK_PACE)

	return second >= back.y


## O passo deste instante, em metros por segundo, com o herói a to_prey dele. speed é o passo e a
## corrida do chefe.
func pace(to_prey: Vector3, speed: Vector2) -> Vector3:
	var ahead: Vector3 = to_prey.normalized()
	var distance: float = to_prey.length()
	var share: Vector2 = PACES[way]
	var swift: float = speed.x * share.x + (speed.y - speed.x) * share.y

	match way:
		Way.PRESS:
			return ahead * swift if distance > NEAR else Vector3.ZERO
		Way.BACK when distance < FAR:
			return -ahead * swift

	return (
		(
			(ahead.cross(Vector3.UP) * _side + ahead * clampf((distance - RING) * PULL, -1.0, 1.0))
			. normalized()
		)
		* swift
	)
