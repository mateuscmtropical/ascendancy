class_name PlayerDodge
extends Node
## Esquiva (Alt): dash estilo Devil May Cry 5 (Trickster) / Genshin Impact na direção apertada (ou
## para a frente do corpo se nada), com animação própria de 4 fases contínuas de passada rápida
## (arrancada baixa, troca explosiva de perna, subida e saída contínua ou freada curta — nunca
## pose congelada nem ciclo comum), riscos finos de vento afilados + 3 ecos (DashTrail) e som
## próprio. Intocável nos primeiros INVULNERABLE_SECONDS, pagando estamina em combate, cancelando
## recuperação de golpe e emendando ataque ao sair.
## Roda antes do PlayerController (prioridade de física menor) e, no dash, segura o passo dele e
## move o corpo sozinho; no fim devolve.

signal rolled

const ACTION: StringName = &"dodge"
const DASH_LIBRARY: StringName = &"dash"
const DASH_CLIP_NAME: StringName = &"Hero_Dash"
## 4,8 m em 0,38 s com curva explosiva frontal (expoente 2,6, calibrada a 60 fps em
## genshin-run-and-dash-comparison.mp4): as pernas mantêm passada rápida contínua sem congelar;
## se continuar andando, libera em RELEASE_SHARE (0,28 s) direto na corrida sem pulo de pose;
## se soltar o direcional, completa a freada curta com poeira no pé dianteiro.
const ROLL_DISTANCE: float = 4.8
const ROLL_SECONDS: float = 0.38
## 0,28 s (~17 quadros a 60 Hz) intocável: janela do dash do Genshin (~16-18 quadros), cobre toda a
## arrancada até a saída em corrida e mantém folga sobre SLIP_WINDOW (0,24 s).
const INVULNERABLE_SECONDS: float = 0.28
const STAMINA_COST: float = 20.0
## Com o direcional apertado o dash entrega a corrida na saída; passada esta parte dele (0,30 s),
## o direcional devolve o corpo direto na corrida/sprint em continuidade com a fase 3/4 da passada.
const RELEASE_SHARE: float = 0.78
## Expoente da curva de arrancada (1 - (1 - share)^p): explosão concentrada no início.
const BURST_POWER: float = 2.6
## Sem direcional, o corpo freia firme ao assentar (pose de freada curta com poeira no pé).
const SETTLE_SPEED_SHARE: float = 0.12
const BRAKE_DUST_SHARE: float = 0.74
const FALL_GRAVITY: float = 20.0
## Giro rápido para a direção apertada (imediato sem estalar no primeiro quadro).
const DASH_TURN_RATE: float = 48.0
## Clipe próprio do dash desarmado (criado na biblioteca &"dash" sobre a pose neutra limpa,
## nunca ual1/Roll nem ual1/Sprint; DashPose dirige as 4 fases de corpo inteiro por cima).
const ROLL_ANIMATION: StringName = &"dash/Hero_Dash"
const DASH_BLEND_SECONDS: float = 0.04
const DASH_SOUND: AudioStream = preload("res://art/audio/hero_dash.tres")
const DASH_SOUND_DB: float = -2.5
const DASH_SOUND_PITCH: float = 1.32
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
## O relógio do pulo acompanha a física mesmo enquanto o dash toma o corpo do jogador.
var _seconds_since_ground: float = INF
var _queued_direction: Vector3 = Vector3.ZERO
var _grip: DashPose.Grip = DashPose.Grip.UNARMED
var _did_brake_dust: bool = false
var _trail: DashTrail
var _slide: PlayerSlide
var _pose: DashPose
var _pose_skeleton: Skeleton3D
var _sound: AudioStreamPlayer3D


func _ready() -> void:
	process_physics_priority = player.process_physics_priority - 1
	_trail = DashTrail.new()
	_trail.setup(player, model as CharacterModel)
	add_child(_trail)
	_slide = PlayerSlide.new()
	_slide.setup(player, model as CharacterModel, fighter)
	add_child(_slide)
	_sound = AudioStreamPlayer3D.new()
	_sound.name = &"DashSound"
	_sound.stream = DASH_SOUND
	_sound.bus = &"Effects"
	_sound.volume_db = DASH_SOUND_DB
	_sound.pitch_scale = DASH_SOUND_PITCH
	_sound.max_polyphony = 2
	add_child(_sound)
	_ensure_dash_library()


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


## Nos primeiros instantes do dash nada pega.
func is_invulnerable() -> bool:
	return _seconds_left > ROLL_SECONDS - INVULNERABLE_SECONDS


## Dispara o dash para direction (no chão, no mundo), se a estamina pagar.
func start(direction: Vector3) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()

	if flat.is_zero_approx():
		return
	if not fighter.windows.can_cancel_into_dash(fighter):
		_queue(flat)
		return

	# Fora de combate esquivar é de graça (Vitals.stamina_is_free).
	if not vitals.spend(Vitals.Pool.STAMINA, STAMINA_COST):
		return

	_ensure_dash_library()
	var clip: StringName = _roll_animation()

	_dash_left = 0.0
	_direction = flat
	_seconds_left = ROLL_SECONDS
	_grip = _current_grip()
	_did_brake_dust = false
	fighter.cancel()
	fighter.is_rolling = true
	if _slide != null:
		_slide.cancel()
	player.set_physics_process(false)
	model.play_animation(clip, 1.0, DASH_BLEND_SECONDS, 0.0)
	_release_motion_layers()
	_ensure_pose().drive(0.0, _grip, _carry_speed() <= 0.0)
	_trail.begin(flat)
	_play_dash_sound()
	rolled.emit()


func _roll(delta: float) -> void:
	var share_before: float = 1.0 - _seconds_left / ROLL_SECONDS
	var before: float = _covered_at(share_before)
	var fall: float = player.velocity.y - FALL_GRAVITY * delta
	var speed: float
	var carry: float = _carry_speed()

	_seconds_left -= delta
	var share_now: float = clampf(1.0 - _seconds_left / ROLL_SECONDS, 0.0, 1.0)

	model.global_rotation.y = lerp_angle(
		model.global_rotation.y,
		atan2(_direction.x, _direction.z),
		1.0 - exp(-DASH_TURN_RATE * delta)
	)
	speed = (_covered_at(share_now) - before) * ROLL_DISTANCE / delta
	player.velocity = (
		_direction * maxf(speed, carry) + Vector3.UP * (0.0 if player.is_on_floor() else fall)
	)

	if player.is_on_floor():
		player.climb_step(player.velocity * delta)

	player.move_and_slide()
	_ensure_pose().drive(share_now, _grip, carry <= 0.0)

	if carry <= 0.0 and not _did_brake_dust and share_now >= BRAKE_DUST_SHARE:
		_did_brake_dust = true
		_trail.brake_dust()

	var is_released: bool = carry > 0.0 and _seconds_left <= ROLL_SECONDS * (1.0 - RELEASE_SHARE)

	if _seconds_left <= 0.0 or is_released:
		_seconds_left = 0.0
		_trail.finish()
		_ensure_pose().release()
		player.velocity = (
			Vector3(player.velocity.x, 0.0, player.velocity.z)
			* (1.0 if carry > 0.0 else SETTLE_SPEED_SHARE)
		)
		player.set_physics_process(true)
		player.replay_stance()

		# Dashed off an edge: the blow asked on the ground does not come out in the air. A frame
		# off the ground on the way down a slope is not an edge.
		if not player.test_move(player.global_transform, Vector3.DOWN * EDGE_DROP):
			fighter.cancel()

		fighter.is_on_the_move = carry > 0.0
		fighter.is_rolling = false


## Cria a biblioteca própria &"dash" no AnimationPlayer do modelo com o clipe &"dash/Hero_Dash"
## (base limpa de postura sem ciclo de corrida, sobre a qual DashPose aplica as 4 fases do dash).
func _ensure_dash_library() -> void:
	var character: CharacterModel = model as CharacterModel

	if character == null:
		return

	var anim_player: AnimationPlayer = (
		character.get_node_or_null(^"AnimationPlayer") as AnimationPlayer
	)

	if anim_player == null or anim_player.has_animation_library(DASH_LIBRARY):
		return

	var lib: AnimationLibrary = AnimationLibrary.new()
	var base: Animation = anim_player.get_animation(&"ual1/Idle").duplicate()

	base.loop_mode = Animation.LOOP_NONE
	base.length = ROLL_SECONDS
	lib.add_animation(DASH_CLIP_NAME, base)
	anim_player.add_animation_library(DASH_LIBRARY, lib)


## Solta Footwork, StrideTree, RunLean e SlopeFeet na entrada do dash: sem soltar o Footwork
## imediatamente (stand_again) os pés ficavam pregados no ponto de partida durante os primeiros
## quadros da arrancada ao dar dash saindo do parado ou de um golpe.
func _release_motion_layers() -> void:
	var character: CharacterModel = model as CharacterModel

	if character == null:
		return

	character.flourish_yaw = 0.0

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


func _ensure_pose() -> DashPose:
	var character: CharacterModel = model as CharacterModel
	var skeleton: Skeleton3D = character.skeleton() if character != null else null

	if skeleton != null and (_pose_skeleton != skeleton or not is_instance_valid(_pose)):
		_pose_skeleton = skeleton
		_pose = DashPose.new()
		var fade: Node = skeleton.get_node_or_null(^"PoseFade")
		if fade != null:
			fade.add_sibling(_pose)
		else:
			skeleton.add_child(_pose)
			skeleton.move_child(_pose, 0)

	return _pose


func _play_dash_sound() -> void:
	if _sound == null or not is_instance_valid(player):
		return

	_sound.global_position = player.global_position + Vector3.UP * 0.9
	_sound.play()


## Velocidade do passo que o direcional pede agora (zero solto).
func _carry_speed() -> float:
	var input_vector: Vector2 = Input.get_vector(
		&"move_left", &"move_right", &"move_forward", &"move_back"
	)

	return PlayerController.SPEED_BY_STANCE[GroundGait.asked_by(input_vector)]


## Parte do caminho feita na parte share do tempo: arranco frontal forte (1 - (1 - share)^2,8).
static func _covered_at(share: float) -> float:
	var left: float = 1.0 - clampf(share, 0.0, 1.0)

	return 1.0 - pow(left, BURST_POWER)


func _asked_direction() -> Vector3:
	var input_vector: Vector2 = Input.get_vector(
		&"move_left", &"move_right", &"move_forward", &"move_back"
	)
	var asked: Vector3 = camera_yaw.global_basis * Vector3(input_vector.x, 0.0, input_vector.y)

	return asked if not asked.is_zero_approx() else model.global_basis.z


func _current_grip() -> DashPose.Grip:
	var hands: WeaponHands = player.get_node_or_null(^"WeaponHands") as WeaponHands

	if hands == null or not hands.is_armed():
		return DashPose.Grip.UNARMED

	if hands.hold() in [WeaponPoses.Hold.TWO_HAND, WeaponPoses.Hold.SHIELD_TWO_HAND]:
		return DashPose.Grip.TWO_HAND

	return DashPose.Grip.ONE_HAND


func _roll_animation() -> StringName:
	var hands: WeaponHands = player.get_node_or_null(^"WeaponHands") as WeaponHands

	if hands == null or not hands.is_armed():
		return ROLL_ANIMATION

	var weapon_name: String = ""
	var inventory: Inventory = player.get_node_or_null(^"Inventory") as Inventory

	if inventory != null:
		var equipped: StringName = inventory.equipped_in(ItemCatalog.Slot.MAIN_HAND)

		weapon_name = String(equipped) if not equipped.is_empty() else ""

	return WeaponPoses.dash_clip(hands.hold(), weapon_name)
