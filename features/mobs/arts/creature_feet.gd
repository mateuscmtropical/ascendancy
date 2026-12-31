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
## Enquanto o quadril ainda vira para o novo rumo (de x a y rad por virar), o corpo anda só esta
## parte: trocar de lado leva um tempo dos pés, e correndo nele o corpo patinava.
const UNSETTLED: Vector2 = Vector2(0.3, 1.5)
const UNSETTLED_SHARE: float = 0.6
## The clips that take their own steps (KnightModel.steps_by_clip) say where both feet go.
const BOTH_FEET: Array[int] = [0, 1]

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
## Os pés pisam por conta própria debaixo do corpo empurrado, fora dos golpes dele.
var _is_recoiling: bool = false


func _init(creature: Creature) -> void:
	var skeletons: Array[Node] = creature._body.find_children("*", "Skeleton3D", true, false)

	_creature = creature

	_last_walked = creature._body.global_position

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
	_feet.clip_steps.is_on = true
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


## Quem tem duas pernas que dão passo sozinhas (Footwork).
static func can_step(feet: CreatureFeet) -> bool:
	return feet != null and feet._feet != null


## A parte da velocidade que as pernas dão no rumo de agora.
static func settled_share(feet: CreatureFeet) -> float:
	if feet == null or feet._stride == null:
		return 1.0

	return lerpf(
		1.0, UNSETTLED_SHARE, smoothstep(UNSETTLED.x, UNSETTLED.y, feet._stride.left_to_turn())
	)


## O golpe começou: os pés ficam onde estão.
func plant() -> void:
	_is_recoiling = false
	_last_position = _creature._body.global_position
	_velocity = Vector3.ZERO


## A cada passo do golpe, depois de o corpo andar; to_strike: segundos até o próximo acerto.
func follow(delta: float, to_strike: float) -> void:
	var lift: Node3D = _creature._body._lift
	# O corpo que se vê: empurrado, o bicho já está no fim do empurrão e o corpo ainda vai.
	var travelled: Vector3 = _creature._body.global_position - _last_position

	if _feet == null or delta <= 0.0:
		return

	if travelled.length() > MOVED_AWAY:
		_feet.stand_again()
		travelled = Vector3.ZERO

	_velocity = _velocity.lerp(travelled / delta, 1.0 - exp(-VELOCITY_FOLLOW * delta))

	# Parou de avançar: o próximo passo não vai adiante do corpo.
	if travelled.is_zero_approx():
		_velocity = Vector3.ZERO

	_last_position = _creature._body.global_position
	_feet.velocity = Vector3(_velocity.x, 0.0, _velocity.z)
	# Driving_Thrust already shifts the hips over the leading foot. The extra backward
	# carry from the rear foot would pull the front leg out of reach before advancing.
	_feet.uses_rooted_carry = not (
		_creature.species == Creature.Species.BANDIT and _creature._artist.current() == &"lunge"
	)
	_feet.is_spinning = absf(lift.rotation.y) > 0.0
	_go_by_clip()
	_feet.rooted.is_on = (
		is_finite(to_strike)
		and _feet.velocity.length() < MIN_SPEED
		and not _feet.is_spinning
		and not _feet.lunge.is_on
	)
	_feet.rooted.is_striking = _feet.rooted.is_on and to_strike < ARRIVAL_SECONDS

	# Prender os pés custa mais que o resto do corpo: só de quem está à vista.
	if lift.position.y > AIRBORNE or not _creature._ease.is_watched():
		_feet.release()
	else:
		_feet.hold()

		if to_strike > LET_GO_SECONDS and is_finite(to_strike):
			_breath.keep(BREATH_KEPT, 1.0)

	if to_strike < ARRIVAL_SECONDS and not _is_arriving and not _feet.lunge.is_on:
		# Na troca de apoio do cavaleiro, um pé segura o peso até o outro chegar.
		_feet.arrive(to_strike, _is_knight)

	_is_arriving = to_strike < ARRIVAL_SECONDS


## In the clips of the great sword his feet are the clip's while they are off the ground and stay
## where they came down, as the hero's in his sword combos (HeroFeet).
func _go_by_clip() -> void:
	var knight: KnightModel = _creature._body._model as KnightModel
	var is_on: bool = _is_knight and knight.steps_by_clip()

	_feet.lunge.is_on = is_on
	_feet.lunge.own = BOTH_FEET
	_feet.clip_steps.lifted = HeroFeet.STEPS_OVER if is_on else ClipSteps.LIFTED
	_feet.clip_steps.follow = HeroFeet.STEPS_FOLLOW if is_on else ClipSteps.FOLLOW
	_feet.clip_steps.fastest = HeroFeet.STEPS_FASTEST * _creature.size if is_on else INF
	_feet.deepest = HeroFeet.STEPS_SINK if is_on else Footwork.MAX_SINK
	_feet.is_spinning = _feet.is_spinning or is_on and knight.turns_by_clip()


## Andando entre os golpes: rodeando ou recuando de frente para a presa, o quadril vira para onde
## ele vai (StrideTurn) em vez de o passo para a frente deslizar de lado. Devolve o sentido do
## clipe: -1, a passada corre para trás.
func walk(delta: float, ground_speed: float) -> float:
	var travelled: Vector3
	var way: float = 0.0
	var is_free: bool

	if _stride == null or delta <= 0.0:
		return 1.0

	travelled = _creature._body.global_position - _last_walked
	_last_walked = _creature._body.global_position

	if travelled.length() > MOVED_AWAY:
		travelled = Vector3.ZERO

	travelled /= delta
	_pace = _pace.lerp(Vector3(travelled.x, 0.0, travelled.z), 1.0 - exp(-VELOCITY_FOLLOW * delta))
	_recoil()
	is_free = _feet == null or not _feet.is_held()

	if ground_speed > MIN_SPEED and _pace.length() > MIN_SPEED and is_free:
		way = StrideTurn.angle_from(_creature.global_basis.z, _pace)

	if ground_speed < MIN_SPEED and is_free and _breath != null:
		_breath.keep(BREATH_KEPT, 0.0)

	_stride.travel(way if _is_knight or absf(way) > AHEAD else 0.0)

	return -1.0 if _stride.is_backward else 1.0


## Apanhando, o corpo vai para trás e os pés vão com ele, um passo de cada vez, em vez de o clipe do
## golpe deslizar de pé no chão.
func _recoil() -> void:
	var player: AnimationPlayer = _creature._body._animation_player
	var is_struck: bool = CreatureFlinch.is_reacting(player) or CreatureFlinch.is_guarding(player)

	if _feet == null or _creature._artist.is_busy():
		return

	if is_struck and _creature._ease.is_watched():
		_is_recoiling = true
		_feet.is_spinning = false
		_feet.rooted.is_on = false
		_feet.rooted.is_striking = false
		_feet.velocity = _pace
		_feet.hold()
	elif _is_recoiling:
		_is_recoiling = false
		_feet.release()


func release() -> void:
	if _feet != null:
		_feet.uses_rooted_carry = true
		_feet.release()
