class_name PlayerDodge
extends Node
## Esquiva (Alt): uma cambalhota pelo ombro para onde o jogador aperta (para a frente do corpo se
## nada), como a rolagem de Dark Souls 3 e Elden Ring (estudadas quadro a quadro: impulso inclinado,
## mergulho no ombro de ponta-cabeça, por cima das costas, sai agachado; ~0,8-1 s; aqui 1 s, 5 m).
## O corpo vira para o lado da rolagem e toca a rolagem da biblioteca (armado, a mesma com espada e
## broquel colados ao corpo). Intocável nos primeiros INVULNERABLE_SECONDS e pagando a estamina.
## Roda antes do PlayerController (prioridade de física menor) e, rolando, segura o passo dele e
## move o corpo sozinho; no fim devolve.

signal rolled

const ACTION: StringName = &"dodge"
## 5 m: a 3 m a velocidade média (4,3 m/s) ficava abaixo do trote (5,2) e a rolagem parecia curta e
## presa (pedido do dono). Sai num arranco e freia até parar (ROLL_DISTANCE * _covered_at): começa
## a 2 * 5 / 1,0 = 10 m/s, acima da corrida, e assenta no fim do clipe. 1,0 s: o clipe da
## biblioteca tem 1,47 s e em 0,7 s tocava 2,1 vezes mais rápido, ligeiro demais (o dono: "a esquiva
## está com animação muito rápida"); a 1,47x ainda é ágil, perto do rolar médio de Elden Ring.
const ROLL_DISTANCE: float = 5.0
const ROLL_SECONDS: float = 1.0
## Os 14 quadros (a 30 por segundo) da rolagem média de Elden Ring: com 0,4 s, metade das rolagens
## contra dois lobos levava mordida (relatório de 2026-12-09, F17).
const INVULNERABLE_SECONDS: float = 0.47
const STAMINA_COST: float = 20.0
## Com o direcional apertado a rolagem nunca fica abaixo do passo pedido (corrida, disparada) e
## entrega essa velocidade no fim; passada esta parte dela, o direcional já devolve o corpo
## (pedido do dono: sair da esquiva correndo, sem o tempo lento depois).
const RELEASE_SHARE: float = 0.7
## Sem direcional, o corpo assenta com esta parte da velocidade.
const SETTLE_SPEED_SHARE: float = 0.3
const FALL_GRAVITY: float = 20.0
const ROLL_ANIMATION: StringName = &"ual1/Roll"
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


func _ready() -> void:
	process_physics_priority = player.process_physics_priority - 1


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


## Nos primeiros instantes da rolagem nada pega.
func is_invulnerable() -> bool:
	return _seconds_left > ROLL_SECONDS - INVULNERABLE_SECONDS


## Rola para direction (no chão, no mundo), se a estamina pagar.
func start(direction: Vector3) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z).normalized()

	if flat.is_zero_approx():
		return
	if not fighter.windows.can_cancel_into_dash(fighter):
		_queue(flat)
		return

	# Fora de combate rolar é de graça (Vitals.stamina_is_free).
	if not vitals.spend(Vitals.Pool.STAMINA, STAMINA_COST):
		return

	_dash_left = 0.0
	_direction = flat
	_seconds_left = ROLL_SECONDS
	fighter.cancel()
	fighter.is_rolling = true
	player.set_physics_process(false)
	_play_roll_animation()
	rolled.emit()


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

	var is_released: bool = carry > 0.0 and _seconds_left <= ROLL_SECONDS * (1.0 - RELEASE_SHARE)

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


## Velocidade do passo que o direcional pede agora (zero solto).
func _carry_speed() -> float:
	var input_vector: Vector2 = Input.get_vector(
		&"move_left", &"move_right", &"move_forward", &"move_back"
	)

	return PlayerController.SPEED_BY_STANCE[GroundGait.asked_by(input_vector)]


## Parte do caminho feita na parte share do tempo: arranco que freia (1 - (1 - share)²).
static func _covered_at(share: float) -> float:
	var left: float = 1.0 - clampf(share, 0.0, 1.0)

	return 1.0 - left * left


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

	return WeaponPoses.ROLL_BY_HOLD[hands.hold()]


## O clipe inteiro cabe no tempo da rolagem.
func _roll_pace() -> float:
	return (model as CharacterModel).animation_length(_roll_animation()) / ROLL_SECONDS
