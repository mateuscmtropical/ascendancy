class_name PlayerDodge
extends Node
## Dash (Alt) to where the player asks (ahead of the body with nothing asked), as in Genshin Impact
## and Devil May Cry, studied frame by frame: he drops, kicks off and is ELSEWHERE, in one long
## stride that he holds low over the floor (tools_src/hero_dash.py); out of it he is already
## sprinting, or nails the front foot and slides to a stop. DashTrail draws what stays in the air
## and CameraRush lets him get ahead of the lens. Nothing touches him in the first
## INVULNERABLE_SECONDS; it costs stamina. Runs before PlayerController (lower physics priority)
## and, dashing, holds its step and moves the body by itself; it gives it back at the end.

signal rolled

const ACTION: StringName = &"dodge"
## Owner, 30/12: "tipo dmc ou genshin", and nothing of a roll. He covers 5.2 m in the 0.36 s of the
## stride (the roll: 5 m in 1 s) and the rest sliding to a stop when nothing is asked.
const ROLL_DISTANCE: float = 5.8
const ROLL_SECONDS: float = 0.6
## Gathering himself he barely moves (Genshin: a tenth of a second); then he bursts at 25 m/s
## and slows down until STILL_SHARE, where the slide is over and he stands up.
const GATHER_SHARE: float = 0.14
const GATHER_WAY: float = 0.03
const STILL_SHARE: float = 0.84
## The whole stride: until he is out of it nothing touches him.
const INVULNERABLE_SECONDS: float = 0.36
const STAMINA_COST: float = 20.0
## From here on the dash is over for who asked for something: he runs on (at the speed asked, never
## slower), strikes or dashes again. Same second as RELEASES in tools_src/hero_dash.py.
const RELEASE_SHARE: float = 0.6
## With nothing asked, the body settles with this much of its speed.
const SETTLE_SPEED_SHARE: float = 0.3
## The front foot comes down to stop him.
const BRAKE_SHARE: float = 0.64
const FALL_GRAVITY: float = 20.0
const ROLL_ANIMATION: StringName = &"dash/Dash"
const SOUND: AudioStream = preload("res://art/audio/hero_dash.tres")
const SOUND_DB: float = -4.0
## The ground this near below (m) at the end of a roll is a slope or a step, not an edge.
const EDGE_DROP: float = 0.6

@export var player: PlayerController
@export var model: Node3D
@export var camera_yaw: Node3D
@export var fighter: UnarmedFighter
@export var vitals: Vitals

var _seconds_left: float = 0.0
var _direction: Vector3 = Vector3.ZERO
var _dash_left: float = 0.0
var _jump_left: float = 0.0
## O relógio do pulo acompanha a física mesmo enquanto a esquiva toma o corpo do jogador.
var _seconds_since_ground: float = INF
var _queued_direction: Vector3 = Vector3.ZERO
var _trail: DashTrail
var _sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _has_braked: bool = false


func _ready() -> void:
	process_physics_priority = player.process_physics_priority - 1
	_trail = DashTrail.new(model as CharacterModel)
	add_child(_trail)
	_sound.stream = SOUND
	_sound.volume_db = SOUND_DB
	_sound.bus = &"Effects"
	_sound.max_polyphony = 2
	model.add_child(_sound)


func _physics_process(delta: float) -> void:
	var elapsed: float = UnarmedFighter.AttackWindows.elapsed(delta)
	_track_ground_for_jump(delta)
	_dash_left = maxf(_dash_left - elapsed, 0.0)
	_jump_left = maxf(_jump_left - elapsed, 0.0)
	if not player.is_input_enabled or player.is_riding() or player.is_flying:
		_dash_left = 0.0
		_jump_left = 0.0
	else:
		if Input.is_action_just_pressed(&"jump"):
			_jump_left = fighter.windows.jump_buffer_seconds(player.is_on_floor())
		if Input.is_action_just_pressed(ACTION):
			_queue(_asked_direction())

	if is_rolling():
		fighter.advance(delta, true)
		if not HitFreeze.is_held(player):
			_roll(delta)

	take_dash()


## Called again after the fighter advances: a recovery that opens this tick must not wait for
## the next input poll, which could expire a press that is still within its 120 ms.
func take_dash() -> bool:
	if (
		_dash_left <= 0.0
		or not player.is_on_floor()
		or not fighter.windows.can_cancel_into_dash(fighter)
	):
		return false
	start(_queued_direction)
	return is_rolling()


## Coyote só vem de um contato real com o chão a pé, nas últimas frações de segundo.
func has_ground_grace() -> bool:
	return _seconds_since_ground <= HeroMotion.TUNING.coyote_seconds


func _track_ground_for_jump(delta: float) -> void:
	if player.is_flying or player.is_riding():
		_seconds_since_ground = INF
	elif player.is_on_floor():
		_seconds_since_ground = 0.0
	else:
		_seconds_since_ground += delta


func take_jump() -> bool:
	if _jump_left <= 0.0 or not fighter.windows.can_cancel_into_dash(fighter):
		return false
	_jump_left = 0.0
	_seconds_since_ground = INF
	return true


func _queue(direction: Vector3) -> void:
	_queued_direction = direction
	_dash_left = fighter.windows.buffer_seconds()


func is_rolling() -> bool:
	return _seconds_left > 0.0


## Nothing touches him in the stride.
func is_invulnerable() -> bool:
	return _seconds_left > ROLL_SECONDS - INVULNERABLE_SECONDS


## Dashes to direction (on the floor, in the world), if the stamina pays for it.
func start(direction: Vector3) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()

	if flat.is_zero_approx():
		return
	if not fighter.windows.can_cancel_into_dash(fighter):
		_queue(flat)
		return

	# Out of a fight it is free (Vitals.stamina_is_free).
	if not vitals.spend(Vitals.Pool.STAMINA, STAMINA_COST):
		return

	_dash_left = 0.0
	_direction = flat
	_seconds_left = ROLL_SECONDS
	_has_braked = false
	var stagger: PlayerStagger = player.get_node_or_null(^"PlayerStagger") as PlayerStagger
	if stagger != null:
		stagger.cut_short()
	fighter.cancel()
	fighter.is_rolling = true
	player.set_physics_process(false)
	_play_roll_animation()
	_trail.begin(flat, player.global_position)
	_sound.play()
	(camera_yaw as PlayerCamera).rush.start(camera_yaw.global_position)
	rolled.emit()


## Something else takes his body in the middle of the stride (LightPassage): it ends here, and what
## was left of it does not come out somewhere else.
func cut_short() -> void:
	_dash_left = 0.0
	_jump_left = 0.0

	if not is_rolling():
		return

	_seconds_left = 0.0
	fighter.is_rolling = false
	player.velocity = Vector3(0.0, player.velocity.y, 0.0)
	player.set_physics_process(true)


## Solta as camadas de passo/postura (Footwork, StrideTree, RunLean, SlopeFeet, flourish_yaw) e
## garante que o clipe da rolagem reinicie de 0,0 mesmo quando uma nova esquiva emenda na anterior
## antes de PlayerController trocar a animação (evitando clipe congelado no fim).
func _play_roll_animation() -> void:
	var character: CharacterModel = model as CharacterModel
	var clip: StringName = _roll_animation()
	var pace: float = _roll_pace()
	var blend: float = character.dash_blend if character != null else 0.08

	_release_motion_layers(character)

	if character != null:
		var anim_player: AnimationPlayer = character._animation_player
		var skeleton: Skeleton3D = character.skeleton()

		if anim_player != null and anim_player.current_animation == clip:
			var fade: PoseFade = (
				skeleton.get_node_or_null(^"PoseFade") as PoseFade if skeleton != null else null
			)

			if fade != null:
				fade.start(blend)

			anim_player.stop()
			blend = 0.0

	model.play_animation(clip, pace, blend)


func _release_motion_layers(character: CharacterModel) -> void:
	if character == null:
		return

	character.flourish_yaw = 0.0
	player._stand_straight()

	var stride_tree: StrideTree = character.get_node_or_null(^"StrideTree") as StrideTree

	if stride_tree != null:
		stride_tree.stop()

	var skeleton: Skeleton3D = character.skeleton()

	if skeleton == null:
		return

	var feet: Footwork = skeleton.get_node_or_null(HeroFeet.NODE) as Footwork

	if feet != null:
		feet.stand_again()
		if feet.stride != null:
			feet.stride.travel(0.0)

	var lean: RunLean = skeleton.get_node_or_null(^"RunLean") as RunLean
	var slopes: SlopeFeet = skeleton.get_node_or_null(^"SlopeFeet") as SlopeFeet

	if lean != null:
		lean._untold_seconds = RunLean.LOOSE_SECONDS + 1.0

	if slopes != null:
		slopes._found.fill(Vector3.ZERO)
		slopes._shown.fill(Vector3.ZERO)
		slopes._sink = 0.0
		slopes._sleep()


func _roll(delta: float) -> void:
	var before: float = _covered_at(1.0 - _seconds_left / ROLL_SECONDS)
	var fall: float = player.velocity.y - FALL_GRAVITY * delta
	var speed: float
	var carry: float = _carry_speed()

	_seconds_left -= delta
	model.global_rotation.y = lerp_angle(
		model.global_rotation.y,
		atan2(_direction.x, _direction.z),
		1.0 - exp(-HeroMotion.TUNING.roll_turn_rate * delta)
	)
	speed = (_covered_at(1.0 - _seconds_left / ROLL_SECONDS) - before) * ROLL_DISTANCE / delta
	player.velocity = (
		_direction * maxf(speed, carry) + Vector3.UP * (0.0 if player.is_on_floor() else fall)
	)

	if player.is_on_floor():
		player.climb_step(player.velocity * delta)

	player.move_and_slide()
	_trail.follow(ROLL_SECONDS - _seconds_left, player.global_position)

	var share: float = 1.0 - _seconds_left / ROLL_SECONDS
	var is_released: bool = share >= RELEASE_SHARE and (carry > 0.0 or _has_more_to_do())

	if not _has_braked and not is_released and share >= BRAKE_SHARE:
		_has_braked = true
		_trail.brake(player.global_position)

	if _seconds_left <= 0.0 or is_released:
		_seconds_left = 0.0
		player.velocity = (
			Vector3(player.velocity.x, 0.0, player.velocity.z)
			* (1.0 if carry > 0.0 else SETTLE_SPEED_SHARE)
		)
		player.set_physics_process(true)
		player.replay_stance()

		# Rolled off an edge: the blow asked on the ground does not come out in the air. A frame off
		# the ground on the way down a slope is not an edge.
		if not player.test_move(player.global_transform, Vector3.DOWN * EDGE_DROP):
			fighter.cancel()

		fighter.is_on_the_move = carry > 0.0
		fighter.is_rolling = false


## A blow or another dash asked in the stride comes out as soon as it is over.
func _has_more_to_do() -> bool:
	return _dash_left > 0.0 or fighter.windows.has_attack_waiting(fighter)


## Velocidade do passo que o direcional pede agora (zero solto).
func _carry_speed() -> float:
	var input_vector: Vector2 = Input.get_vector(
		&"move_left", &"move_right", &"move_forward", &"move_back"
	)

	return PlayerController.SPEED_BY_STANCE[GroundGait.asked_by(input_vector)]


## How much of the way is behind him at share of the time: gathers, bursts, slows down, stands.
static func _covered_at(share: float) -> float:
	var burst: float = clampf(inverse_lerp(GATHER_SHARE, STILL_SHARE, share), 0.0, 1.0)

	return lerpf(
		GATHER_WAY * minf(share / GATHER_SHARE, 1.0), 1.0, 1.0 - (1.0 - burst) * (1.0 - burst)
	)


func _asked_direction() -> Vector3:
	var input_vector: Vector2 = Input.get_vector(
		&"move_left", &"move_right", &"move_forward", &"move_back"
	)
	var asked: Vector3 = camera_yaw.global_basis * Vector3(input_vector.x, 0.0, input_vector.y)

	return asked if not asked.is_zero_approx() else model.global_basis.z


func _roll_animation() -> StringName:
	var hands: WeaponHands = player.get_node_or_null(^"WeaponHands") as WeaponHands

	if hands == null or not hands.is_armed():
		return ROLL_ANIMATION

	return StringName(WeaponPoses.ROLL_BY_HOLD[hands.hold()] + hands.clip_ending())


## The whole clip in the time of the dash.
func _roll_pace() -> float:
	return (model as CharacterModel).animation_length(_roll_animation()) / ROLL_SECONDS
