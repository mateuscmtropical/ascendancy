class_name BossTempo
extends RefCounted
## O ritmo do golpe de um chefe (Boss): o relógio do golpe e o clipe correm juntos no pace da fase
## (BossCatalog), um pouco diferentes a cada vez, e às vezes a arma espera no alto antes de cair.
## Os números dos golpes (acertos, avanços) ficam escritos no tempo do clipe. Quem solta coisa que
## voa no tempo dela (steady no golpe) não muda de ritmo. Referências: o golpe atrasado da Margit e
## o compasso quebrado de Sekiro. Números do Claude.

const SPREAD: float = 0.08
const HOLD_CHANCE: float = 0.16
const HOLD_SECONDS: Vector2 = Vector2(0.16, 0.34)
## A espera começa a isto (segundos) do primeiro acerto.
const HOLD_AHEAD: float = 0.2
const HOLD_SPEED: float = 0.06

var pace: float = 1.0
## Quanto o relógio do golpe andou neste quadro.
var step: float = 0.0

var _hold_left: float = 0.0


func start(info: Dictionary, phase: int, move: Dictionary, random: RandomNumberGenerator) -> void:
	var usual: float = info.get("pace", {}).get(phase, 1.0)
	var is_blow: bool = move["strikes"][0].y > 0.0

	pace = 1.0
	_hold_left = 0.0

	if move.get("steady", false):
		return

	pace = usual * move.get("pace", 1.0) * random.randf_range(1.0 - SPREAD, 1.0 + SPREAD)

	if is_blow and random.randf() < HOLD_CHANCE:
		_hold_left = random.randf_range(HOLD_SECONDS.x, HOLD_SECONDS.y)


func rest() -> void:
	pace = 1.0
	_hold_left = 0.0


## Quanto o relógio do golpe de boss anda em delta; a espera no alto é antes do primeiro acerto.
func advance(boss: Boss, delta: float) -> float:
	var body: BossBody = boss._boss_body()
	var until_first: float = boss.seconds_to_strike() if boss._strikes_done == 0 else INF
	var is_holding: bool = _hold_left > 0.0 and until_first <= HOLD_AHEAD

	if is_holding:
		_hold_left -= delta

	body.keep_time(boss._clock)
	body.keep_pace(HOLD_SPEED if is_holding else pace)
	step = 0.0 if is_holding else delta * pace

	return step
