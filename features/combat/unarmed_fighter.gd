class_name UnarmedFighter
extends Node
## Luta corpo a corpo: encadeia socos, chutes e (com espada) cortes em sequência, guarda o
## pedido feito cedo demais e avisa o instante em que cada golpe acerta. Com escudo, segura a
## defesa. Não toca animação nem lê teclado: quem usa pede o ataque, avança o tempo e ouve os
## sinais.
## Andando, o soco sai só no tronco (as pernas seguem no passo) e o chute vira chute voador;
## parado, o chute prende os pés no chão até a perna voltar. O corte da espada é sempre do corpo
## todo e prende os pés (as pernas dão o passo do próprio clipe); no ar vira o mergulho, que segura
## a espada erguida até o pouso e acerta o chão (land).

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
	SLASH_DIAGONAL,
	SLASH_HORIZONTAL,
	SLASH_CHOP,
	SLASH_PLUNGE,
	GREAT_DIAGONAL,
	GREAT_HORIZONTAL,
	GREAT_CHOP,
}

const CHAIN_BY_ATTACK: Dictionary[Attack, Array] = {
	Attack.PUNCH: [Move.JAB, Move.CROSS, Move.HOOK, Move.UPPERCUT],
	Attack.KICK: [Move.FRONT_KICK, Move.ROUNDHOUSE_KICK, Move.SIDE_KICK],
	Attack.SLASH: [Move.SLASH_DIAGONAL, Move.SLASH_HORIZONTAL, Move.SLASH_CHOP],
}
## Com as duas mãos no cabo (is_two_handed) o combo é outro: três golpes mais pesados e lentos,
## as duas mãos na espada do começo ao fim (tools_src/sword_holds.py, Great_*).
const TWO_HAND_CHAIN: Array[Move] = [Move.GREAT_DIAGONAL, Move.GREAT_HORIZONTAL, Move.GREAT_CHOP]
## O chute de quem vem andando: o corpo todo sai do chão, então não há pé de apoio para escorregar.
## Os golpes da lâmina: só eles mudam com a arma (weapon_speed).
const SLASH_MOVES: Dictionary[Move, bool] = {
	Move.SLASH_DIAGONAL: true,
	Move.SLASH_HORIZONTAL: true,
	Move.SLASH_CHOP: true,
	Move.SLASH_PLUNGE: true,
	Move.GREAT_DIAGONAL: true,
	Move.GREAT_HORIZONTAL: true,
	Move.GREAT_CHOP: true,
}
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
	Move.SLASH_DIAGONAL: &"melee/Slash_Diagonal",
	Move.SLASH_HORIZONTAL: &"melee/Slash_Horizontal",
	Move.SLASH_CHOP: &"melee/Chop",
	Move.SLASH_PLUNGE: &"melee/Jump_Chop",
	Move.GREAT_DIAGONAL: &"melee/Great_Diagonal",
	Move.GREAT_HORIZONTAL: &"melee/Great_Horizontal",
	Move.GREAT_CHOP: &"melee/Great_Chop",
}
## Os socos da biblioteca são lentos para um combo; os clipes próprios já saem no tempo certo.
const ANIMATION_SPEED_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 1.3,
	Move.CROSS: 1.3,
}
## Tempos em segundos do clipe: quando o golpe acerta, a partir de quando o próximo golpe
## pode cortar a volta à guarda (e as pernas de um chute ficam livres para andar), e quando o
## clipe acaba.
## Peso (ItemCatalog.Stat.WEIGHT) da arma pesada: os 5 do machado e da espada longa.
const HEAVY_WEAPON_WEIGHT: float = 5.0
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
	# O quadro em que a lâmina cruza o alvo à frente (tools_src/sword_moves.py, STRIKE_FRAMES); no
	# mergulho, do KayKit, o pico de velocidade da ponta.
	Move.SLASH_DIAGONAL: 0.27,
	Move.SLASH_HORIZONTAL: 0.23,
	Move.SLASH_CHOP: 0.4,
	Move.SLASH_PLUNGE: 0.73,
	# Duas mãos: quadros 12, 10 e 16 de STRIKE_FRAMES em tools_src/sword_holds.py.
	Move.GREAT_DIAGONAL: 0.4,
	Move.GREAT_HORIZONTAL: 0.33,
	Move.GREAT_CHOP: 0.53,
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
	# Fim da continuação segurada (CHAIN_FRAMES): o corte seguinte começa nessa mesma pose. O combo
	# de três dura o mesmo que antes (2,07 s), para a luta não mudar de dificuldade.
	Move.SLASH_DIAGONAL: 0.6,
	Move.SLASH_HORIZONTAL: 0.57,
	Move.SLASH_CHOP: 0.9,
	Move.SLASH_PLUNGE: 0.95,
	Move.GREAT_DIAGONAL: 0.77,
	Move.GREAT_HORIZONTAL: 0.7,
	Move.GREAT_CHOP: 1.03,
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
	Move.SLASH_DIAGONAL: 0.9,
	Move.SLASH_HORIZONTAL: 0.87,
	Move.SLASH_CHOP: 1.27,
	Move.SLASH_PLUNGE: 1.33,
	Move.GREAT_DIAGONAL: 1.13,
	Move.GREAT_HORIZONTAL: 1.0,
	Move.GREAT_CHOP: 1.47,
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
	# A espada curta de começo corta tábua; o golpe de cima, com o peso do corpo, racha mais, e o
	# mergulho leva o corpo todo caindo.
	Move.SLASH_DIAGONAL: 50.0,
	Move.SLASH_HORIZONTAL: 55.0,
	Move.SLASH_CHOP: 75.0,
	Move.SLASH_PLUNGE: 100.0,
	# A força a mais das duas mãos vem de grip_power, não daqui.
	Move.GREAT_DIAGONAL: 50.0,
	Move.GREAT_HORIZONTAL: 55.0,
	Move.GREAT_CHOP: 75.0,
}
## Estamina de cada golpe (o voador leva o corpo todo e cansa mais).
const STAMINA_BY_MOVE: Dictionary[Move, float] = {
	Move.JAB: 6.0,
	Move.CROSS: 6.0,
	Move.HOOK: 7.0,
	Move.UPPERCUT: 7.0,
	Move.FRONT_KICK: 10.0,
	Move.ROUNDHOUSE_KICK: 10.0,
	Move.SIDE_KICK: 11.0,
	Move.FLYING_FRONT_KICK: 14.0,
	Move.FLYING_ROUNDHOUSE_KICK: 14.0,
	Move.FLYING_SIDE_KICK: 15.0,
	Move.SLASH_DIAGONAL: 8.0,
	Move.SLASH_HORIZONTAL: 9.0,
	Move.SLASH_CHOP: 12.0,
	Move.SLASH_PLUNGE: 16.0,
	Move.GREAT_DIAGONAL: 10.0,
	Move.GREAT_HORIZONTAL: 11.0,
	Move.GREAT_CHOP: 14.0,
}
## O mergulho entra no clipe com a espada já erguida no alto (o pulo do clipe é o do corpo), fica
## parado ali até o pouso e acerta o chão à frente dos pés, para baixo.
const PLUNGE_HOLD_SECONDS: float = 0.62
const PLUNGE_STRIKE_HEIGHT: float = 0.1
const PLUNGE_STRIKE_RADIUS: float = 1.2
## Onde o golpe chega, à frente do corpo: altura do punho ou do pé e raio do alcance.
const STRIKE_HEIGHT_BY_ATTACK: Dictionary[Attack, float] = {
	Attack.PUNCH: 1.35,
	Attack.KICK: 0.95,
	# Baixo o bastante para o arco da lâmina pegar um javali no chão (a 1,2 m passava por cima).
	Attack.SLASH: 1.0,
}
const STRIKE_RADIUS_BY_ATTACK: Dictionary[Attack, float] = {
	Attack.PUNCH: 0.45,
	Attack.KICK: 0.55,
	# A lâmina alcança mais que o punho: o raio cobre o arco do corte, quase do chão à cabeça.
	Attack.SLASH: 0.85,
}
## Até onde o centro do golpe vai à frente: sempre mais que o raio, para nada atrás do corpo
## (nem do lado das costas) ser atingido.
const STRIKE_REACH_BY_ATTACK: Dictionary[Attack, float] = {
	Attack.PUNCH: 0.75,
	Attack.KICK: 0.75,
	Attack.SLASH: 1.0,
}
## Com a mira travada (aim_point) o golpe vai na direção do alvo, para baixo ou para cima, e o
## centro dele avança até este tanto a mais (o corpo se estica no corte), se o alvo estiver à
## frente do corpo (cosseno do ângulo).
const AIM_EXTRA_REACH: float = 0.5
const AIM_MIN_COSINE: float = 0.2
## O som do golpe começa este tempo de clipe antes do acerto e é mais forte no acerto
## (tools_src/compose_sounds.py, SWING_BY_ATTACK).
const SWING_LEAD_SECONDS: float = 0.09
## Depois do último golpe o lutador fica este tempo em guarda antes de relaxar.
const GUARD_HOLD_SECONDS: float = 3.0

## Quem usa diz se o lutador está andando; vale para o próximo golpe que começar.
var is_on_the_move: bool = false
## Ponto do alvo travado (TargetLock); Vector3.INF sem trava.
var aim_point: Vector3 = Vector3.INF
## Quem paga a estamina dos golpes (o jogador liga as dele); sem nenhuma, golpe sai de graça.
var vitals: Vitals
## A arma na mão muda só os cortes (os mesmos clipes): força multiplica a energia, alcance soma
## metros à frente (negativo também encolhe o raio, para a adaga não pegar atrás do corpo) e
## velocidade multiplica a do clipe. WeaponHands põe os da arma equipada (ItemCatalog.Stat).
var weapon_power: float = 1.0
var weapon_reach: float = 0.0
var weapon_speed: float = 1.0
## Peso da arma (ItemCatalog.Stat.WEIGHT): só arma pesada (HEAVY_WEAPON_WEIGHT ou mais: machado,
## maça, espada longa) prende os pés no corte; a espada comum corta andando (pedido do dono).
var weapon_weight: float = 3.0
## Pegada: 1 com uma mão, TWO_HAND_POWER com as duas (WeaponHands); multiplica a força do corte.
var grip_power: float = 1.0
## As duas mãos no cabo: o combo da lâmina é o TWO_HAND_CHAIN (WeaponHands liga e desliga).
var is_two_handed: bool = false
## Clipe de um golpe no lugar do de ANIMATION_BY_MOVE: o da pegada de agora (WeaponPoses).
var animation_by_move: Dictionary = {}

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
## O golpe atual começou parado: o corte toma o corpo todo e prende os pés. Andando, o corte vai
## no tronco por cima das pernas do passo e o corpo segue andando.
var _is_whole_body: bool = false
var _is_waiting_for_ground: bool = false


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


## Chute ainda sem a perna de volta ou corte de espada: o clipe é dono do corpo inteiro.
func is_committed() -> bool:
	var is_leg_back: bool = _move_seconds >= CHAIN_SECONDS_BY_MOVE[_move]
	var is_slash: bool = _attack == Attack.SLASH and _is_whole_body

	return _is_attacking and (is_slash or (_attack == Attack.KICK and not is_leg_back))


## Chute dado parado ou corte de espada no chão: andar agora arrastaria o pé de apoio.
func holds_feet() -> bool:
	var is_grounded_slash: bool = (
		_attack == Attack.SLASH and not _is_waiting_for_ground and wields_heavy_weapon()
	)

	return is_committed() and (FLYING_BY_KICK.has(_move) or is_grounded_slash)


## Arma pesada na mão (machado, maça, espada longa): o corte prende os pés e o passo freia.
func wields_heavy_weapon() -> bool:
	return weapon_weight >= HEAVY_WEAPON_WEIGHT


## Mergulho no ar, ainda sem tocar o chão.
func is_plunging() -> bool:
	return _is_attacking and _is_waiting_for_ground


## Onde o golpe atual está no próprio clipe, em segundos.
func move_seconds() -> float:
	return _move_seconds


func current_move() -> Move:
	return _move


func current_attack() -> Attack:
	return _attack


## Pedido de ataque com a espada no ar: o mergulho. Cai no chão por land.
func request_plunge() -> void:
	if _is_blocking or _is_attacking:
		return

	_chain_step = 0

	if not _start_move(Attack.SLASH, Move.SLASH_PLUNGE):
		return

	_move_seconds = PLUNGE_HOLD_SECONDS
	_is_waiting_for_ground = true


## O corpo do mergulho tocou o chão: a espada desce e acerta (o clipe volta a andar).
func land() -> void:
	_is_waiting_for_ground = false


func energy_of(move: Move) -> float:
	return ENERGY_BY_MOVE[move]


## O golpe chegando no cenário, para um corpo em body_position virado para forward.
func impact_of(move: Move, body_position: Vector3, forward: Vector3) -> Impact:
	var flat_forward: Vector3 = Vector3(forward.x, 0.0, forward.z).normalized()
	var is_plunge: bool = move == Move.SLASH_PLUNGE
	var height: float = PLUNGE_STRIKE_HEIGHT if is_plunge else STRIKE_HEIGHT_BY_ATTACK[_attack]
	var is_slash: bool = _attack == Attack.SLASH
	var radius: float = PLUNGE_STRIKE_RADIUS if is_plunge else STRIKE_RADIUS_BY_ATTACK[_attack]
	var reach: float = STRIKE_REACH_BY_ATTACK[_attack] + (weapon_reach if is_slash else 0.0)
	var origin: Vector3 = body_position + Vector3.UP * height
	var direction: Vector3 = Vector3.DOWN if is_plunge else flat_forward
	var toward_aim: Vector3 = aim_point - origin if aim_point.is_finite() else Vector3.ZERO
	var is_aimed: bool = (
		not is_plunge
		and not toward_aim.is_zero_approx()
		and toward_aim.length() <= reach + AIM_EXTRA_REACH + radius
		and toward_aim.normalized().dot(flat_forward) >= AIM_MIN_COSINE
	)

	if is_slash and not is_plunge:
		radius += minf(weapon_reach, 0.0)

	if is_aimed:
		direction = toward_aim.normalized()
		reach = clampf(toward_aim.length(), reach, reach + AIM_EXTRA_REACH)

	return Impact.new(
		origin + (flat_forward if is_plunge else direction) * reach,
		direction,
		radius,
		energy_of(move) * (weapon_power * grip_power if is_slash else 1.0)
	)


func animation_of(move: Move) -> StringName:
	return animation_by_move.get(move, ANIMATION_BY_MOVE[move])


func animation_speed_of(move: Move) -> float:
	if _is_waiting_for_ground and move == _move:
		return 0.0

	return ANIMATION_SPEED_BY_MOVE.get(move, 1.0) * (weapon_speed if SLASH_MOVES.has(move) else 1.0)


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
	_start_move(attack, _next_in_chain(attack))


## Interrompe o golpe (pulo, queda, dano) sem passar pelos sinais de acerto.
func cancel() -> void:
	if not _is_attacking:
		return

	_is_attacking = false
	_is_waiting_for_ground = false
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
		_has_pending_attack = false

		if _start_move(_pending_attack, _next_in_chain(_pending_attack)):
			return

	if _move_seconds >= LENGTH_SECONDS_BY_MOVE[_move]:
		_is_attacking = false
		move_finished.emit()


## Começa o golpe se a estamina paga (cansado, nada sai); devolve se começou.
func _start_move(attack: Attack, move: Move) -> bool:
	var resolved_move: Move = FLYING_BY_KICK.get(move, move) if is_on_the_move else move
	var stamina_cost: float = STAMINA_BY_MOVE[resolved_move]

	if vitals != null and not vitals.spend(Vitals.Pool.STAMINA, stamina_cost):
		return false

	_attack = attack
	_move = resolved_move
	_is_whole_body = not is_on_the_move or move == Move.SLASH_PLUNGE
	_move_seconds = 0.0
	_has_struck = false
	_has_swung = false
	_has_pending_attack = false
	_is_waiting_for_ground = false
	_is_attacking = true
	_guard_seconds_left = GUARD_HOLD_SECONDS
	move_started.emit(_move)

	return true


func _next_in_chain(attack: Attack) -> Move:
	var is_great: bool = attack == Attack.SLASH and is_two_handed
	var chain: Array = TWO_HAND_CHAIN if is_great else CHAIN_BY_ATTACK[attack]

	return chain[_chain_step % chain.size()]
