class_name UnarmedFighter
extends Node
## Luta corpo a corpo: encadeia socos, chutes e (com espada) cortes em sequência, guarda o
## pedido feito cedo demais e avisa o instante em que cada golpe acerta. Com escudo, segura a
## defesa. Não toca animação nem lê teclado: quem usa pede o ataque, avança o tempo e ouve os
## sinais.
## Andando, o soco sai só no tronco (as pernas seguem no passo) e o chute vira chute voador;
## parado, o chute prende os pés no chão até a perna voltar.

signal move_started(move: Move)
signal strike_reached(move: Move)
## O braço ou a perna começa a cortar o ar: hora do som do golpe.
signal swing_started(attack: Attack)
signal move_finished

enum Attack { PUNCH, KICK, SLASH }
enum Move {
	JAB,
	CROSS,
	HOOK,
	UPPERCUT,
	FRONT_KICK,
	ROUNDHOUSE_KICK,
	SIDE_KICK,
	FLYING_FRONT_KICK,
	FLYING_ROUNDHOUSE_KICK,
	FLYING_SIDE_KICK,
	SLASH_RISING,
	SLASH_RETURN,
	SLASH_OVERHEAD,
}

const CHAIN_BY_ATTACK: Dictionary[Attack, Array] = {
	Attack.PUNCH: [Move.JAB, Move.CROSS, Move.HOOK, Move.UPPERCUT],
	Attack.KICK: [Move.FRONT_KICK, Move.ROUNDHOUSE_KICK, Move.SIDE_KICK],
	Attack.SLASH: [Move.SLASH_RISING, Move.SLASH_RETURN, Move.SLASH_OVERHEAD],
}
## O chute de quem vem andando: o corpo todo sai do chão, então não há pé de apoio para escorregar.
const FLYING_BY_KICK: Dictionary[Move, Move] = {
	Move.FRONT_KICK: Move.FLYING_FRONT_KICK,
	Move.ROUNDHOUSE_KICK: Move.FLYING_ROUNDHOUSE_KICK,
	Move.SIDE_KICK: Move.FLYING_SIDE_KICK,
}
const ANIMATION_BY_MOVE: Dictionary[Move, StringName] = {
	Move.JAB: &"ual1/Punch_Jab",
	Move.CROSS: &"ual1/Punch_Cross",
	Move.HOOK: &"combat/Punch_Hook",
	Move.UPPERCUT: &"combat/Punch_Uppercut",
	Move.FRONT_KICK: &"combat/Kick_Front",
	Move.ROUNDHOUSE_KICK: &"combat/Kick_Roundhouse",
	Move.SIDE_KICK: &"combat/Kick_Side",
	Move.FLYING_FRONT_KICK: &"combat/Kick_Front_Flying",
	Move.FLYING_ROUNDHOUSE_KICK: &"combat/Kick_Roundhouse_Flying",
	Move.FLYING_SIDE_KICK: &"combat/Kick_Side_Flying",
	Move.SLASH_RISING: &"ual2/Sword_Regular_A",
	Move.SLASH_RETURN: &"ual2/Sword_Regular_B",
	Move.SLASH_OVERHEAD: &"ual2/Sword_Regular_C",
}
## Os socos da biblioteca são lentos para um combo; os clipes próprios já saem no tempo certo.
const ANIMATION_SPEED_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 1.3,
	Move.CROSS: 1.3,
}
## Tempos em segundos do clipe: quando o golpe acerta, a partir de quando o próximo golpe
## pode cortar a volta à guarda (e as pernas de um chute ficam livres para andar), e quando o
## clipe acaba.
const STRIKE_SECONDS_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 0.21,
	Move.CROSS: 0.29,
	Move.HOOK: 0.2,
	Move.UPPERCUT: 0.23,
	Move.FRONT_KICK: 0.36,
	Move.ROUNDHOUSE_KICK: 0.35,
	Move.SIDE_KICK: 0.4,
	Move.FLYING_FRONT_KICK: 0.36,
	Move.FLYING_ROUNDHOUSE_KICK: 0.35,
	Move.FLYING_SIDE_KICK: 0.4,
	# Pico de giro do braço da espada no clipe (medido no ual2.glb).
	Move.SLASH_RISING: 0.27,
	Move.SLASH_RETURN: 0.27,
	Move.SLASH_OVERHEAD: 0.67,
}
const CHAIN_SECONDS_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 0.36,
	Move.CROSS: 0.46,
	Move.HOOK: 0.34,
	Move.UPPERCUT: 0.38,
	Move.FRONT_KICK: 0.56,
	Move.ROUNDHOUSE_KICK: 0.6,
	Move.SIDE_KICK: 0.66,
	# O chute voador só solta as pernas com o pé de volta no chão.
	Move.FLYING_FRONT_KICK: 0.62,
	Move.FLYING_ROUNDHOUSE_KICK: 0.68,
	Move.FLYING_SIDE_KICK: 0.74,
	Move.SLASH_RISING: 0.36,
	Move.SLASH_RETURN: 0.42,
	Move.SLASH_OVERHEAD: 1.1,
}
const LENGTH_SECONDS_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 0.87,
	Move.CROSS: 1.0,
	Move.HOOK: 0.62,
	Move.UPPERCUT: 0.7,
	Move.FRONT_KICK: 0.9,
	Move.ROUNDHOUSE_KICK: 1.0,
	Move.SIDE_KICK: 1.05,
	Move.FLYING_FRONT_KICK: 0.9,
	Move.FLYING_ROUNDHOUSE_KICK: 1.0,
	Move.FLYING_SIDE_KICK: 1.05,
	Move.SLASH_RISING: 0.43,
	Move.SLASH_RETURN: 0.53,
	Move.SLASH_OVERHEAD: 2.0,
}
## Energia que cada golpe leva ao cenário (Destruction): soco e chute quebram madeira, nunca pedra;
## o chute voador leva o peso do corpo todo e arrebenta até porta de tábua grossa.
const ENERGY_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 30.0,
	Move.CROSS: 36.0,
	Move.HOOK: 42.0,
	Move.UPPERCUT: 44.0,
	Move.FRONT_KICK: 55.0,
	Move.ROUNDHOUSE_KICK: 60.0,
	Move.SIDE_KICK: 65.0,
	Move.FLYING_FRONT_KICK: 95.0,
	Move.FLYING_ROUNDHOUSE_KICK: 100.0,
	Move.FLYING_SIDE_KICK: 110.0,
	# A espada curta de começo corta tábua; o golpe de cima, com o peso do corpo, racha mais.
	Move.SLASH_RISING: 50.0,
	Move.SLASH_RETURN: 55.0,
	Move.SLASH_OVERHEAD: 75.0,
}
## Onde o golpe chega, à frente do corpo: altura do punho ou do pé e raio do alcance.
const STRIKE_HEIGHT_BY_ATTACK: Dictionary[Attack, float] = {
	Attack.PUNCH: 1.35,
	Attack.KICK: 0.95,
	Attack.SLASH: 1.2,
}
const STRIKE_RADIUS_BY_ATTACK: Dictionary[Attack, float] = {
	Attack.PUNCH: 0.45,
	Attack.KICK: 0.55,
	# A lâmina alcança mais que o punho: o raio cobre o arco do corte.
	Attack.SLASH: 0.75,
}
const STRIKE_REACH: float = 0.75
## O som do golpe começa este tempo de clipe antes do acerto e é mais forte no acerto
## (tools_src/compose_sounds.py, SWING_BY_ATTACK).
const SWING_LEAD_SECONDS: float = 0.09
## Depois do último golpe o lutador fica este tempo em guarda antes de relaxar.
const GUARD_HOLD_SECONDS: float = 3.0

## Quem usa diz se o lutador está andando; vale para o próximo golpe que começar.
var is_on_the_move: bool = false

var _is_attacking: bool = false
var _attack: Attack = Attack.PUNCH
var _move: Move = Move.JAB
var _move_seconds: float = 0.0
var _has_struck: bool = false
var _has_swung: bool = false
var _chain_step: int = 0
var _has_pending_attack: bool = false
var _pending_attack: Attack = Attack.PUNCH
var _guard_seconds_left: float = 0.0
var _is_blocking: bool = false


func is_attacking() -> bool:
	return _is_attacking


## Em guarda: no meio de um golpe ou há pouco tempo do último.
func is_on_guard() -> bool:
	return _is_attacking or _guard_seconds_left > 0.0


## Escudo erguido: enquanto segura, nenhum golpe sai.
func is_blocking() -> bool:
	return _is_blocking


## Ergue ou baixa o escudo. Erguer corta o golpe em andamento; baixar deixa a guarda armada.
func set_blocking(should_block: bool) -> void:
	if should_block == _is_blocking:
		return

	if should_block:
		cancel()

	_is_blocking = should_block
	_guard_seconds_left = GUARD_HOLD_SECONDS


## Chute ainda sem a perna de volta: o clipe é dono do corpo inteiro.
func is_committed() -> bool:
	var is_leg_back: bool = _move_seconds >= CHAIN_SECONDS_BY_MOVE[_move]

	return _is_attacking and _attack == Attack.KICK and not is_leg_back


## Chute dado parado, com o pé de apoio no chão: andar agora arrastaria esse pé.
func holds_feet() -> bool:
	return is_committed() and FLYING_BY_KICK.has(_move)


## Onde o golpe atual está no próprio clipe, em segundos.
func move_seconds() -> float:
	return _move_seconds


func current_move() -> Move:
	return _move


func current_attack() -> Attack:
	return _attack


func energy_of(move: Move) -> float:
	return ENERGY_BY_MOVE[move]


## O golpe chegando no cenário, para um corpo em body_position virado para forward.
func impact_of(move: Move, body_position: Vector3, forward: Vector3) -> Impact:
	var flat_forward: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	var height: float = STRIKE_HEIGHT_BY_ATTACK[_attack]
	var strike_point: Vector3 = body_position + Vector3.UP * height + flat_forward * STRIKE_REACH

	return Impact.new(strike_point, flat_forward, STRIKE_RADIUS_BY_ATTACK[_attack], energy_of(move))


func animation_of(move: Move) -> StringName:
	return ANIMATION_BY_MOVE[move]


func animation_speed_of(move: Move) -> float:
	return ANIMATION_SPEED_BY_MOVE.get(move, 1.0)


## Pede um ataque. Parado, começa já; no meio de um golpe fica guardado e entra na sequência
## assim que o golpe atual permitir.
func request_attack(attack: Attack) -> void:
	if _is_blocking:
		return

	if _is_attacking:
		_has_pending_attack = true
		_pending_attack = attack

		return

	_chain_step = 0
	_start_move(attack)


## Interrompe o golpe (pulo, queda, dano) sem passar pelos sinais de acerto.
func cancel() -> void:
	if not _is_attacking:
		return

	_is_attacking = false
	_has_pending_attack = false
	move_finished.emit()


func advance(delta: float) -> void:
	if not _is_attacking:
		_guard_seconds_left = maxf(_guard_seconds_left - delta, 0.0)

		return

	_move_seconds += delta * animation_speed_of(_move)

	if not _has_swung and _move_seconds >= STRIKE_SECONDS_BY_MOVE[_move] - SWING_LEAD_SECONDS:
		_has_swung = true
		swing_started.emit(_attack)

	if not _has_struck and _move_seconds >= STRIKE_SECONDS_BY_MOVE[_move]:
		_has_struck = true
		strike_reached.emit(_move)

	if _has_pending_attack and _move_seconds >= CHAIN_SECONDS_BY_MOVE[_move]:
		_chain_step += 1
		_start_move(_pending_attack)

		return

	if _move_seconds >= LENGTH_SECONDS_BY_MOVE[_move]:
		_is_attacking = false
		move_finished.emit()


func _start_move(attack: Attack) -> void:
	var chain: Array = CHAIN_BY_ATTACK[attack]
	var standing_move: Move = chain[_chain_step % chain.size()]

	_attack = attack
	_move = FLYING_BY_KICK.get(standing_move, standing_move) if is_on_the_move else standing_move
	_move_seconds = 0.0
	_has_struck = false
	_has_swung = false
	_has_pending_attack = false
	_is_attacking = true
	_guard_seconds_left = GUARD_HOLD_SECONDS
	move_started.emit(_move)
