class_name HallPilot
extends RefCounted
## Quem joga pelo herói contra um bando de armaduras (KeepHallsFilm), como a guarda delas pede
## (ArmorGuard): trava na mais perto, de preferência uma que nada protege, e corre até ela (pela
## escada, se ela está num piso mais alto); no meio da cadeia dela não bate, anda em volta e rola do
## golpe que vai chegar, e do virote ou do orbe também; acabada a cadeia, corta em sequência. Atrás
## de quem foge, dispara. Solta as magias que lhe pedem, levando a mira das de área até o inimigo.

const SLASH: StringName = &"attack_punch"
const SLASH_EVERY_SECONDS: float = 0.3
const CUT_REACH: float = 2.4
const LOCK_REACH: float = 15.0
const SPRINT_FROM: float = 6.0
const FACING_COSINE: float = 0.8
## Quanto antes do acerto ele rola, e de que distância o golpe ainda o alcança.
const REACTION: Vector2 = Vector2(0.1, 0.26)
const THREAT_REACH: float = 4.4
## A quanto (m) do peito dele passa o tiro que pega.
const SHOT_WIDTH: float = 0.7
const ROLL_EVERY_SECONDS: float = 0.5
const ROLL_REACH: Vector2 = Vector2(2.6, 8.0)
## De que distância (m) ele espera, andando em volta, a cadeia dela acabar.
const WAIT_REACH: float = 3.6
## Uma aberta vale a corrida: é como se estivesse isto (m) mais perto. A que ele já enfrentava
## também vale: trocando de alvo a cada passo, corria entre duas sem bater em nenhuma.
const OPEN_WORTH: float = 3.5
const KEEP_WORTH: float = 3.0
const AIM_HEIGHT: float = 1.1
const TURN_SPEED: float = 4.5
const HELD: Array[StringName] = [&"move_forward", &"move_left", &"move_right", &"sprint", SLASH]
## Mais alto que isto (m) acima dele, o inimigo está em outro piso; a que distância do pé da escada
## ele começa a subir.
const CLIMB: float = 1.4
const FOOT_REACH: float = 1.8
## Preso atrás de uma pilastra (devagar por STUCK_SECONDS), anda de lado por DETOUR_SECONDS.
const STUCK_SPEED: float = 0.8
const STUCK_SECONDS: float = 0.3
const DETOUR_SECONDS: float = 0.7
## Rolando ele entra no vão de uma porta, e ela não o segue: sem ver ninguém por isto (s), volta ao
## lugar de onde a viu por último.
const LOST_SECONDS: float = 1.5
const BACK_THERE: float = 0.8
## Rolou para fora da escada: está no piso de baixo (a menos disto, m) e longe do pé dela.
const OFF_STAIR: Vector2 = Vector2(0.3, 3.3)
## Quanto por segundo (m) a mira de uma magia de área anda até o inimigo.
const AIM_SPEED: float = 14.0

## O pé e o alto da escada para o piso de cima; vazio, não há outro piso.
var stair: Array[Vector3] = []
## De que parte dos golpes ele se esquiva a tempo; os outros ele leva, como quem joga de verdade.
var care: float = 1.0

var _player: PlayerController
var _model: Node3D
var _foe: Creature
var _dodge: PlayerDodge
var _wheel: SpellWheel
var _lock: TargetLock
var _camera: PlayerCamera
var _slash_wait: float = 0.0
var _roll_wait: float = 0.0
var _charge_left: float = -1.0
var _reaction: float = 0.2
var _side: float = 1.0
var _is_climbing: bool = false
var _still_seconds: float = 0.0
var _seen_from: Vector3 = Vector3.ZERO
var _lost_seconds: float = 0.0
var _detour_left: float = 0.0
var _detour_side: StringName = &"move_left"
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(player: PlayerController, pilot_seed: int) -> void:
	_player = player
	_model = player.get_node(^"CharacterModel")
	_dodge = player.get_node(^"PlayerDodge")
	_wheel = player.get_node(^"SpellWheel")
	_lock = player.get_node(^"TargetLock")
	_camera = player.get_node(^"CameraYaw")
	_random.seed = pilot_seed


## Um passo de física contra quem ainda está de pé.
func play(band: Array, delta: float) -> void:
	var alive: Array = band.filter(_stands)
	var foe: Creature

	_slash_wait = maxf(_slash_wait - delta, 0.0)
	_roll_wait = maxf(_roll_wait - delta, 0.0)

	if alive.is_empty():
		let_go()

		return

	_foe = _foe if is_instance_valid(_foe) else null
	foe = alive.reduce(_nearer)
	_foe = foe
	_keep_sight(foe, delta)
	_look_at(foe, delta)

	if _charge_left >= 0.0:
		_keep_charging(foe, delta)

		return

	if _roll_wait <= 0.0 and (alive.any(_is_threat) or _is_shot_at(foe)) and not _is_caught():
		_roll_from(foe, alive)

		return

	if _is_chaining(foe) and _away(foe) < WAIT_REACH:
		_circle()

		return

	_close_in(foe, delta)


## Dá para acertar com uma magia: sem parede entre ele e o inimigo mais perto.
func sees(band: Array) -> bool:
	var alive: Array = band.filter(_stands)
	var query: PhysicsRayQueryParameters3D

	if alive.is_empty():
		return false

	query = PhysicsRayQueryParameters3D.create(
		_player.global_position + Vector3.UP * AIM_HEIGHT,
		(alive.reduce(_nearer) as Creature).global_position + Vector3.UP * AIM_HEIGHT,
		Destruction.WORLD_LAYER
	)

	return _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Uma magia de cada vez: pedir outra com esta na mão a deixava presa na mira.
func is_casting() -> bool:
	return _charge_left >= 0.0


## Carrega a magia index por seconds e a solta em quem está na mira.
func cast(index: int, seconds: float) -> void:
	var slice: Vector2 = Vector2.UP.rotated(TAU * index / _wheel.spells.size())

	let_go()
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.point(slice * SpellWheel.AIM_REACH)
	_wheel.press_cast()
	# No meio de um golpe ela espera a vez (SpellWheel): esquecê-la deixava-o plantado, a carregar.
	_charge_left = seconds if _wheel.is_busy() else -1.0


## Nada fica apertado depois (o Input é global).
func let_go() -> void:
	HELD.map(func(action: StringName) -> void: Input.action_release(action))


func _keep_charging(foe: Creature, delta: float) -> void:
	var spell: AreaSpell = _wheel.charging_spell as AreaSpell

	_charge_left -= delta

	if spell != null:
		var way: Vector3 = foe.global_position - spell.target_now()

		spell.move_aim(Vector2(way.x, way.z).limit_length(AIM_SPEED * delta))

	if _charge_left > 0.0 and _wheel.is_busy():
		return

	_charge_left = -1.0

	if _wheel.is_busy():
		_wheel.release_cast()


## No meio da cadeia dela o golpe dele só bate no ferro.
func _is_chaining(foe: Creature) -> bool:
	return (
		ArmorGuard.held_by(foe) != null
		and not foe.is_stunned()
		and (foe._artist.is_striking() or foe._artist.holds_turn())
	)


func _circle() -> void:
	_hold(&"move_forward", false)
	_hold(&"sprint", false)
	_hold(&"move_left", _side < 0.0)
	_hold(&"move_right", _side > 0.0)


func _close_in(foe: Creature, delta: float) -> void:
	var stop: Vector3 = _next_stop(foe)
	var way: Vector3 = stop - _player.global_position
	var away: float = Vector2(way.x, way.z).length()
	var is_facing: bool = _model.global_basis.z.dot(way.normalized()) >= FACING_COSINE
	var is_walking: bool = away > CUT_REACH * 0.8 or not is_facing or stop != foe.global_position

	_hold(&"move_forward", is_walking)
	_hold(&"sprint", away > (CUT_REACH if ArmorGuard.held_by(foe) == null else SPRINT_FROM))
	_go_around(is_walking, delta)

	if away <= CUT_REACH and is_facing and not _is_upstairs(foe) and _slash_wait <= 0.0:
		_slash_wait = SLASH_EVERY_SECONDS
		_press(SLASH, true)
		_press(SLASH, false)


## Para onde ele corre: até foe ou, com foe no piso de cima, ao pé da escada e por ela; sem a ver,
## até onde a viu por último.
func _next_stop(foe: Creature) -> Vector3:
	if not _is_upstairs(foe):
		_is_climbing = false

		return _seen_from if _lost_seconds > LOST_SECONDS else foe.global_position

	if _flat_away(stair[0]) < FOOT_REACH:
		_is_climbing = true
	elif (
		_player.global_position.y - stair[0].y < OFF_STAIR.x and _flat_away(stair[0]) > OFF_STAIR.y
	):
		_is_climbing = false

	return stair[1] if _is_climbing else stair[0]


func _keep_sight(foe: Creature, delta: float) -> void:
	_lost_seconds += delta

	if sees([foe]):
		_seen_from = _player.global_position
		_lost_seconds = 0.0
	elif _flat_away(_seen_from) < BACK_THERE:
		_lost_seconds = 0.0


func _is_upstairs(foe: Creature) -> bool:
	return not stair.is_empty() and foe.global_position.y - _player.global_position.y > CLIMB


## Encostado numa pilastra ou num muro baixo, passa pelo lado dele.
func _go_around(is_walking: bool, delta: float) -> void:
	var is_still: bool = is_walking and _player.velocity.slide(Vector3.UP).length() < STUCK_SPEED

	_still_seconds = _still_seconds + delta if is_still else 0.0
	_detour_left = maxf(_detour_left - delta, 0.0)

	if _still_seconds > STUCK_SECONDS and _detour_left <= 0.0:
		_detour_left = DETOUR_SECONDS
		_detour_side = &"move_right" if _detour_side == &"move_left" else &"move_left"

	_hold(&"move_left", _detour_left > 0.0 and _detour_side == &"move_left")
	_hold(&"move_right", _detour_left > 0.0 and _detour_side == &"move_right")


func _look_at(foe: Creature, delta: float) -> void:
	var is_near: bool = _away(foe) < LOCK_REACH
	var stop: Vector3 = _next_stop(foe)

	if stop != foe.global_position and _charge_left < 0.0:
		_lock.release()
		_camera.look_toward(stop + Vector3.UP * AIM_HEIGHT, -0.12, -0.35, TURN_SPEED * delta)

		return

	if _lock.target() != foe._body and is_near:
		_lock.release()
		_lock._lock_on(foe._body)

	if _lock.target() == null:
		_camera.look_toward(
			foe.global_position + Vector3.UP * AIM_HEIGHT, -0.12, -0.35, TURN_SPEED * delta
		)


## Este ele não viu chegar.
func _is_caught() -> bool:
	if care >= 1.0 or _random.randf() < care:
		return false

	_roll_wait = ROLL_EVERY_SECONDS

	return true


## Rola de lado; havendo outra que nada protege ao alcance do rolamento, rola até ela.
func _roll_from(foe: Creature, alive: Array) -> void:
	var way: Vector3 = (foe.global_position - _player.global_position).slide(Vector3.UP)
	var bare: Array = alive.filter(_is_bare).filter(_is_a_roll_away)

	_roll_wait = ROLL_EVERY_SECONDS
	_reaction = _random.randf_range(REACTION.x, REACTION.y)
	_side = -_side

	if not bare.is_empty():
		_foe = bare.reduce(_nearer)
		_dodge.start(
			(_foe.global_position - _player.global_position).slide(Vector3.UP).normalized()
		)

		return

	_dodge.start((Vector3.UP.cross(way).normalized() * _side + way.normalized() * 0.2).normalized())


func _is_a_roll_away(foe: Creature) -> bool:
	return _away(foe) > ROLL_REACH.x and _away(foe) < ROLL_REACH.y


func _is_threat(foe: Creature) -> bool:
	var artist: CreatureArtist = foe._artist
	var left: float = artist.seconds_to_strike() if artist.is_striking() else INF

	return left > 0.0 and left <= _reaction and _away(foe) < THREAT_REACH


## Os tiros do bando voam ao lado dele na cena (CreatureArcher.let_fly).
func _is_shot_at(foe: Creature) -> bool:
	return foe.get_parent().get_children().any(_is_coming)


func _is_coming(shot: Node) -> bool:
	var chest: Vector3 = _player.global_position + Vector3.UP * AIM_HEIGHT
	var flight: Vector3 = Vector3.ZERO
	var left: float

	if shot is CreatureArrow and not (shot as CreatureArrow)._is_spent:
		flight = (shot as CreatureArrow)._velocity
	elif shot is ArmorSpells:
		var orb: ArmorSpells = shot

		flight = orb.global_position.direction_to(orb.target) * ArmorSpells.SPEED

	if flight.is_zero_approx():
		return false

	left = (chest - (shot as Node3D).global_position).dot(flight) / flight.length_squared()

	return (
		left > 0.0
		and left <= _reaction
		and ((shot as Node3D).global_position + flight * left).distance_to(chest) < SHOT_WIDTH
	)


func _nearer(one: Creature, other: Creature) -> Creature:
	return one if _cost(one) <= _cost(other) else other


func _cost(foe: Creature) -> float:
	return (
		_away(foe) - (OPEN_WORTH if _is_bare(foe) else 0.0) - (KEEP_WORTH if foe == _foe else 0.0)
	)


## Nada segura o golpe dele agora: ela está atordoada ou estudando-o, ou é a assassina que espera a
## vez dela.
static func _is_bare(foe: Creature) -> bool:
	var guard: ArmorGuard = ArmorGuard.held_by(foe)

	if foe.is_stunned() or foe.tactics.is_studying(foe):
		return true

	return guard != null and (guard.is_open() or not (guard.has_shield or foe._artist.is_busy()))


func _away(foe: Creature) -> float:
	return foe.global_position.distance_to(_player.global_position)


func _flat_away(spot: Vector3) -> float:
	var way: Vector3 = spot - _player.global_position

	return Vector2(way.x, way.z).length()


static func _stands(foe: Variant) -> bool:
	return is_instance_valid(foe) and not (foe as Creature).vitals.is_dead()


func _hold(action: StringName, is_held: bool) -> void:
	if is_held:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)
