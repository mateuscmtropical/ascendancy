class_name HallPilot
extends RefCounted
## Quem joga pelo herói contra um bando de armaduras (KeepHallsFilm): trava na mais perto, corre até
## ela, corta em sequência, rola de lado quando um golpe vai chegar e solta as magias que lhe pedem.

const SLASH: StringName = &"attack_punch"
const SLASH_EVERY_SECONDS: float = 0.3
const CUT_REACH: float = 2.4
const LOCK_REACH: float = 15.0
const SPRINT_FROM: float = 6.0
const FACING_COSINE: float = 0.8
## Quanto antes do acerto ele rola, e de que distância o golpe ainda o alcança.
const REACTION: Vector2 = Vector2(0.1, 0.28)
const THREAT_REACH: float = 4.4
const ROLL_EVERY_SECONDS: float = 1.1
const AIM_HEIGHT: float = 1.1
const TURN_SPEED: float = 4.5
const HELD: Array[StringName] = [&"move_forward", &"sprint", SLASH]

var _player: PlayerController
var _model: Node3D
var _dodge: PlayerDodge
var _wheel: SpellWheel
var _lock: TargetLock
var _camera: PlayerCamera
var _slash_wait: float = 0.0
var _roll_wait: float = 0.0
var _charge_left: float = -1.0
var _reaction: float = 0.2
var _side: float = 1.0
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

	foe = alive.reduce(_nearer)
	_look_at(foe, delta)

	if _charge_left >= 0.0:
		_keep_charging(delta)

		return

	if _roll_wait <= 0.0 and alive.any(_is_threat):
		_roll_from(foe)

		return

	_close_in(foe)


## Carrega a magia index por seconds e a solta em quem está na mira.
func cast(index: int, seconds: float) -> void:
	var slice: Vector2 = Vector2.UP.rotated(TAU * index / _wheel.spells.size())

	let_go()
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.point(slice * SpellWheel.AIM_REACH)
	_wheel.press_cast()
	_charge_left = seconds if _wheel.charging_spell != null else -1.0


## Nada fica apertado depois (o Input é global).
func let_go() -> void:
	HELD.map(func(action: StringName) -> void: Input.action_release(action))


func _keep_charging(delta: float) -> void:
	_charge_left -= delta

	if _charge_left <= 0.0:
		_wheel.release_cast()
		_charge_left = -1.0


func _close_in(foe: Creature) -> void:
	var way: Vector3 = foe.global_position - _player.global_position
	var away: float = Vector2(way.x, way.z).length()
	var is_facing: bool = _model.global_basis.z.dot(way.normalized()) >= FACING_COSINE

	_hold(&"move_forward", away > CUT_REACH * 0.8 or not is_facing)
	_hold(&"sprint", away > SPRINT_FROM)

	if away <= CUT_REACH and is_facing and _slash_wait <= 0.0:
		_slash_wait = SLASH_EVERY_SECONDS
		_press(SLASH, true)
		_press(SLASH, false)


func _look_at(foe: Creature, delta: float) -> void:
	var is_near: bool = _away(foe) < LOCK_REACH

	if _lock.target() == null and is_near and _slash_wait <= 0.0:
		_press(TargetLock.ACTION, true)
		_press(TargetLock.ACTION, false)

	if _lock.target() == null:
		_camera.look_toward(
			foe.global_position + Vector3.UP * AIM_HEIGHT, -0.12, -0.35, TURN_SPEED * delta
		)


func _roll_from(foe: Creature) -> void:
	var way: Vector3 = (foe.global_position - _player.global_position).slide(Vector3.UP)

	_roll_wait = ROLL_EVERY_SECONDS
	_reaction = _random.randf_range(REACTION.x, REACTION.y)
	_side = -_side
	_dodge.start((Vector3.UP.cross(way).normalized() * _side + way.normalized() * 0.2).normalized())


func _is_threat(foe: Creature) -> bool:
	var artist: CreatureArtist = foe._artist
	var left: float = artist.seconds_to_strike() if artist.is_striking() else INF

	return left > 0.0 and left <= _reaction and _away(foe) < THREAT_REACH


func _nearer(one: Creature, other: Creature) -> Creature:
	return one if _away(one) <= _away(other) else other


func _away(foe: Creature) -> float:
	return foe.global_position.distance_to(_player.global_position)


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
