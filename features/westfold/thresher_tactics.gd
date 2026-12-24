class_name ThresherTactics
extends ArmorTactics
## O espantalho de Westfold. De dia é palha: não vê, não anda e a trava de mira não o acha. De noite
## vem, mas só enquanto a câmera não olha para ele; olhado, para no meio do passo. Chegando perto,
## ou apanhando, larga o disfarce e luta de verdade por uns segundos. Referências: os Anjos
## Lamentadores de Doctor Who (e os Boos de Super Mario), que só andam sem ninguém olhando, e os
## espantalhos dos campos de Elden Ring. Distâncias e tempos: números do Claude.

const ROLE: String = "thresher"
const SIGHT: float = 34.0
## A encosta do trigal é íngreme: vê e segue com mais desnível que a armadura da masmorra.
const HILL: float = 14.0
## Noite a partir daqui (DayNightCycle.lamp_amount: 0 de dia, 1 na noite fechada).
const DUSK: float = 0.5
## Perto assim ele não espera mais.
const POUNCE: float = 3.4
const FIGHT_SECONDS: float = 7.0
## Fora da tela por esta folga ainda conta como visto (o canto do olho).
const EDGE: float = 1.2
const CHEST: float = 1.2

var is_watched: bool = false
## O céu que diz se é noite; o dos bichos do andar (CreatureRings), se ninguém der outro.
var sky: DayNightCycle

var _fight: float = 0.0
var _last_health: float = 0.0
var _usual: Callable


func _init() -> void:
	role = ROLE
	storey = HILL
	is_silent = true


func hunt_of(creature: Creature, usual: Callable) -> Callable:
	var rings: CreatureRings = creature.get_parent() as CreatureRings

	_usual = usual

	if sky == null and rings != null:
		sky = rings.day_night

	return _come.bind(creature)


func sight(_species: Creature.Species) -> float:
	return SIGHT if is_night() or is_fighting() else 0.0


func has_shield() -> bool:
	return false


## Está lutando às claras (nem parado nem escondendo o passo).
func is_fighting() -> bool:
	return _fight > 0.0


## Pegou fogo: larga o disfarce, de dia ou de noite, e corre (WheatFire).
func rage() -> void:
	_fight = FIGHT_SECONDS


func is_night() -> bool:
	return sky != null and sky.lamp_amount() > DUSK


func _come(delta: float, creature: Creature) -> void:
	var health: float = creature.vitals.share(Vitals.Pool.HEALTH)
	var is_hurt: bool = health < _last_health

	_last_health = health
	_fight = maxf(_fight - delta, 0.0)
	is_watched = _is_seen(creature)

	if is_hurt or creature._distance_to_prey() < POUNCE:
		_fight = FIGHT_SECONDS

	# Amanheceu e ninguém o machucou: volta para a cruz.
	if _fight <= 0.0 and not is_night():
		creature._mood = Creature.Mood.GO_HOME

		return

	if _fight > 0.0 or not is_watched:
		_usual.call(delta)


func _is_seen(creature: Creature) -> bool:
	var camera: Camera3D = creature.get_viewport().get_camera_3d()
	var chest: Vector3 = creature.global_position + Vector3.UP * CHEST

	if camera == null:
		return false

	return range(-1, 2).any(
		func(side: int) -> bool:
			return camera.is_position_in_frustum(chest + camera.global_basis.x * side * EDGE)
	)
