class_name ArmorPress
extends RefCounted
## A caça do guerreiro vivo. Ele corre até o herói, toma um lugar em volta dele atrás do escudo
## erguido e espera ali a vez de entrar com os outros (ArmorBand); nunca recua. Acabada a cadeia,
## anda devagar em volta dele, de escudo baixo, estudando-o: é a hora de bater. Medido, com o herói
## correndo ele golpeava uma vez por minuto; e o dono viu as armaduras "fugindo" (01/01), porque as
## que esperavam a vez andavam para trás quando ele avançava. Números do Claude.

## Perto assim (m) do lugar dele, o passo; de RUN_FROM.y em diante, a corrida inteira, mais
## depressa que o herói (5,2 m/s).
const RUN_FROM: Vector2 = Vector2(1.5, 5.0)
const RUN_SPEED: float = 5.7
## O cerco: a que distância dele espera a vez, e a que velocidade anda em volta. Mais longe que
## RUNS_FROM dele, corre.
const RING: float = 2.9
const RING_SPEED: float = 1.9
const RUNS_FROM: float = 4.4
## Depois da cadeia: mais perto e mais devagar, ao alcance da espada dele.
const STUDY: float = 2.4
const STUDY_SPEED: float = 1.3
## De que distância ele abre a cadeia, sorteada a cada investida: uma vez arrasta a espada de longe,
## outra chega até o corpo.
const OPENS_FROM: Vector2 = Vector2(2.6, 7.4)
## Quantos golpes liga com ninguém, um e dois ou mais ao lado: juntos, cada um bate menos vezes.
const CHAINS: Array[int] = [4, 3, 2]

var _creature: Creature
## Há quanto tempo está pronto, à espera dos outros.
var _ready_for: float = 0.0


func _init(creature: Creature) -> void:
	_creature = creature


func hunt(delta: float) -> void:
	var band: ArmorBand = ArmorBand.of(_creature)

	if _creature._is_closing and not ArmorBand.has_missed_turn(_creature):
		_creature._hunt_close(delta)

		return

	_creature._is_closing = false

	if _creature.tactics.guard.is_open():
		_surround(delta, STUDY, STUDY_SPEED)

		return

	if _creature._cooldown <= 0.0:
		_ready_for += delta

		if band.lets_in(_creature, _ready_for):
			_go_in(band, delta)

			return

	_surround(delta, RING, RING_SPEED)


## A que velocidade ele vai até um lugar a gap metros.
static func speed_to(gap: float, near: float) -> float:
	return lerpf(near, RUN_SPEED, smoothstep(RUN_FROM.x, RUN_FROM.y, gap))


func _go_in(band: ArmorBand, delta: float) -> void:
	var beside: int = _creature.group.filter(ArmorBand.is_blade).size() - 1

	_ready_for = 0.0
	band.join(_creature)
	_creature._artist.longest = CHAINS[clampi(beside, 0, CHAINS.size() - 1)]
	_creature._artist.opens_from = _creature._random.randf_range(OPENS_FROM.x, OPENS_FROM.y)
	_creature._hunt_close(delta)


## Corre até perto dele e anda em volta, para o lado que está vazio.
func _surround(delta: float, radius: float, speed: float) -> void:
	var to_prey: Vector3 = ArmorPost.way_to(_creature, _creature.prey.global_position)

	if not ArmorPost.is_on_other_floor(_creature) and to_prey.length() <= RUNS_FROM:
		ArmorBand.go_round(_creature, radius, speed, delta)

		return

	_creature._move_along(PackSpread.way_in(_creature, to_prey), RUN_SPEED, delta)
