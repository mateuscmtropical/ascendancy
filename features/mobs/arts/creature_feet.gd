class_name CreatureFeet
extends RefCounted
## Os pés de quem luta em duas pernas (bandido, armadura viva, goblin, chefes) presos no chão
## enquanto ele golpeia: o avanço do golpe vira passo em vez de corpo deslizando, como no herói
## (Footwork). Fora do golpe as pernas são do clipe de andar. No salto ou no giro do corpo inteiro
## (ArtBody) os pés saem com ele.

## O corpo inteiro acima disto (m) está no ar.
const AIRBORNE: float = 0.04
const VELOCITY_FOLLOW: float = 20.0
## Os dois pés saem para a posição do acerto isto (s) antes dele, e chegam junto com ele.
const ARRIVAL_SECONDS: float = 0.13
## O passo do bicho no golpe, contra o do herói: mais curto e mais rente ao chão.
const HASTE: float = 0.75
const LIFT: float = 0.6
## Andou mais que isto (m) num quadro: foi posto em outro lugar, e os pés recomeçam lá.
const MOVED_AWAY: float = 1.0
## Abaixo disto (m/s) o corpo está parado (RootedStance, no golpe); assim, ou a menos disto (rad)
## da frente dele, o quadril não vira.
const MIN_SPEED: float = 0.3
const AHEAD: float = 0.35
## O corpo respira parado e se junta na pose armada até isto (s) antes do acerto: o quadril já
## voltou quando os pés saem para a posição do golpe (ARRIVAL_SECONDS). O aviso dele dura pouco
## mais que um passo de física, então morto ele para.
const LET_GO_SECONDS: float = 0.24
const BREATH_KEPT: float = 0.06
const EFFORT: float = 0.55

var _is_knight: bool = false
var _creature: Creature
var _feet: Footwork
var _last_position: Vector3
var _velocity: Vector3 = Vector3.ZERO
var _is_arriving: bool = false
var _stride: StrideTurn = null
var _breath: BattleBreath = null
var _last_walked: Vector3
var _pace: Vector3 = Vector3.ZERO


func _init(creature: Creature) -> void:
	var skeletons: Array[Node] = creature._body.find_children("*", "Skeleton3D", true, false)

	_creature = creature

	_last_walked = creature.global_position

	if skeletons.is_empty():
		return

	if Footwork.fits(skeletons[0]):
		_put_on_feet(skeletons[0])
	elif not StrideTurn.is_beast(skeletons[0]):
		return

	_stride = StrideTurn.new()
	_stride.name = "StrideTurn"
	_is_knight = creature._body._model is KnightModel

	# O chefe rodeia a presa sem virar o corpo como o herói (StrideTurn.facing).
	if _is_knight:
		_stride.hip_limit = StrideTurn.BACKWARD_ANGLE

	skeletons[0].add_child(_stride)
	skeletons[0].move_child(_stride, 0)


func _put_on_feet(skeleton: Skeleton3D) -> void:
	_feet = Footwork.new()
	_feet.name = "Footwork"
	_feet.follows_lifted = true
	# Perna comprida anda mais devagar, como um pêndulo.
	_feet.haste = HASTE * maxf(sqrt(_creature.size), 1.0)
	_feet.lift = LIFT
	skeleton.add_child(_feet)
	skeleton.move_child(_feet, 0)
	_breath = BattleBreath.new()
	_breath.name = "BattleBreath"
	_breath.effort = EFFORT
	_breath.size = _feet.own_size()
	skeleton.add_child(_breath)
	skeleton.move_child(_breath, 0)


## O golpe começou: os pés ficam onde estão.
func plant() -> void:
	_last_position = _creature.global_position
	_velocity = Vector3.ZERO


## A cada passo do golpe, depois de o corpo andar; to_strike: segundos até o próximo acerto.
func follow(delta: float, to_strike: float) -> void:
	var lift: Node3D = _creature._body._lift
	var travelled: Vector3 = _creature.global_position - _last_position

	if _feet == null or delta <= 0.0:
		return

	if travelled.length() > MOVED_AWAY:
		_feet.stand_again()
		travelled = Vector3.ZERO

	_velocity = _velocity.lerp(travelled / delta, 1.0 - exp(-VELOCITY_FOLLOW * delta))

	# Parou de avançar: o próximo passo não vai adiante do corpo.
	if travelled.is_zero_approx():
		_velocity = Vector3.ZERO

	_last_position = _creature.global_position
	_feet.velocity = Vector3(_velocity.x, 0.0, _velocity.z)
	_feet.is_spinning = absf(lift.rotation.y) > 0.0
	_feet.rooted.is_on = (
		is_finite(to_strike) and _feet.velocity.length() < MIN_SPEED and not _feet.is_spinning
	)
	_feet.rooted.is_striking = _feet.rooted.is_on and to_strike < ARRIVAL_SECONDS

	# Prender os pés custa mais que o resto do corpo: só de quem está à vista.
	if lift.position.y > AIRBORNE or not _creature._ease.is_watched():
		_feet.release()
	else:
		_feet.hold()

		if to_strike > LET_GO_SECONDS and is_finite(to_strike):
			_breath.keep(BREATH_KEPT, 1.0)

	if to_strike < ARRIVAL_SECONDS and not _is_arriving:
		# Na troca de apoio do cavaleiro, um pé segura o peso até o outro chegar.
		_feet.arrive(to_strike, _is_knight)

	_is_arriving = to_strike < ARRIVAL_SECONDS


## Andando entre os golpes: rodeando ou recuando de frente para a presa, o quadril vira para onde
## ele vai (StrideTurn) em vez de o passo para a frente deslizar de lado. Devolve o sentido do
## clipe: -1, a passada corre para trás.
func walk(delta: float, ground_speed: float) -> float:
	var travelled: Vector3
	var way: float = 0.0
	var is_free: bool = _feet == null or not _feet.is_held()

	if _stride == null or delta <= 0.0:
		return 1.0

	travelled = (_creature.global_position - _last_walked) / delta
	_last_walked = _creature.global_position
	_pace = _pace.lerp(Vector3(travelled.x, 0.0, travelled.z), 1.0 - exp(-VELOCITY_FOLLOW * delta))

	if ground_speed > MIN_SPEED and _pace.length() > MIN_SPEED and is_free:
		way = StrideTurn.angle_from(_creature.global_basis.z, _pace)

	if ground_speed < MIN_SPEED and is_free and _breath != null:
		_breath.keep(BREATH_KEPT, 0.0)

	_stride.travel(way if _is_knight or absf(way) > AHEAD else 0.0)

	return -1.0 if _stride.is_backward else 1.0


func release() -> void:
	if _feet != null:
		_feet.release()
