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

## BASH: the shove of the shield held in two hands. Where it lands is where a punch lands.
## OFF_SLASH: the left hand's weapon alone. TWIN: both weapons at once (P50).
enum Attack { PUNCH, KICK, SLASH, BASH, OFF_SLASH, TWIN }

## O enum dos golpes mora em FighterMoves; aqui segue com o nome de sempre (UnarmedFighter.Move).
# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name

const CHAIN_BY_ATTACK: Dictionary[Attack, Array] = {
	Attack.PUNCH: [Move.JAB, Move.CROSS, Move.HOOK, Move.UPPERCUT],
	Attack.KICK: [Move.FRONT_KICK, Move.ROUNDHOUSE_KICK, Move.SIDE_KICK],
	Attack.BASH: [Move.BASH_1, Move.BASH_2],
}
## The blows of a blade and the hands whose weapon strikes in them; their combos are the weapon's
## (MovesetBlows).
const BLADES_BY_ATTACK: Dictionary[Attack, Array] = {
	Attack.SLASH: [ItemCatalog.Slot.MAIN_HAND],
	Attack.OFF_SLASH: [ItemCatalog.Slot.OFF_HAND],
	Attack.TWIN: [ItemCatalog.Slot.MAIN_HAND, ItemCatalog.Slot.OFF_HAND],
}
## Com as duas mãos no cabo (is_two_handed) o corte é outro combo: três golpes mais pesados e
## mais lentos, as duas mãos no cabo do começo ao fim (clipes melee/Great_*).
const TWO_HAND_SLASH_CHAIN: Array[Move] = [
	Move.GREAT_DIAGONAL, Move.GREAT_HORIZONTAL, Move.GREAT_CHOP
]
## Peso (ItemCatalog.Stat.WEIGHT) da arma pesada: os 5 do machado e da espada longa.
const HEAVY_WEAPON_WEIGHT: float = 5.0
const SLASH_MOVES: Dictionary[Move, bool] = FighterMoves.SLASH_MOVES
const FLYING_BY_KICK: Dictionary[Move, Move] = FighterMoves.FLYING_BY_KICK
const ANIMATION_BY_MOVE: Dictionary[Move, StringName] = FighterMoves.ANIMATION_BY_MOVE
const ANIMATION_SPEED_BY_MOVE: Dictionary[Move, float] = FighterMoves.ANIMATION_SPEED_BY_MOVE
const STRIKE_SECONDS_BY_MOVE: Dictionary[Move, float] = FighterMoves.STRIKE_SECONDS_BY_MOVE
const CHAIN_SECONDS_BY_MOVE: Dictionary[Move, float] = FighterMoves.CHAIN_SECONDS_BY_MOVE
const LENGTH_SECONDS_BY_MOVE: Dictionary[Move, float] = FighterMoves.LENGTH_SECONDS_BY_MOVE
const ENERGY_BY_MOVE: Dictionary[Move, float] = FighterMoves.ENERGY_BY_MOVE
const STAMINA_BY_MOVE: Dictionary[Move, float] = FighterMoves.STAMINA_BY_MOVE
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
	Attack.BASH: 1.35,
	Attack.OFF_SLASH: 1.0,
	Attack.TWIN: 1.0,
}
const STRIKE_RADIUS_BY_ATTACK: Dictionary[Attack, float] = {
	Attack.PUNCH: 0.45,
	Attack.KICK: 0.55,
	# A lâmina alcança mais que o punho: o raio cobre o arco do corte, quase do chão à cabeça.
	Attack.SLASH: 0.85,
	Attack.BASH: 0.45,
	Attack.OFF_SLASH: 0.85,
	Attack.TWIN: 0.85,
}
## Até onde o centro do golpe vai à frente: sempre mais que o raio, para nada atrás do corpo
## (nem do lado das costas) ser atingido.
const STRIKE_REACH_BY_ATTACK: Dictionary[Attack, float] = {
	Attack.PUNCH: 0.75,
	Attack.KICK: 0.75,
	Attack.SLASH: 1.0,
	Attack.BASH: 0.75,
	Attack.OFF_SLASH: 1.0,
	Attack.TWIN: 1.0,
}
## Com a mira travada (aim_point) o golpe vai na direção do alvo, para baixo ou para cima, e o
## centro dele avança até este tanto a mais (o corpo se estica no corte), se o alvo estiver à
## frente do corpo (cosseno do ângulo).
const AIM_EXTRA_REACH: float = 0.5
const AIM_MIN_COSINE: float = 0.2
## O som do golpe começa este tempo de clipe antes do acerto e é mais forte no acerto
## (tools_src/compose_sounds.py, SWING_BY_ATTACK).
const SWING_LEAD_SECONDS: float = 0.09
## Holding the cut button this long turns the light cut that has not struck yet into the heavy
## one (FighterMoves.HEAVY_MOVES). A tap is shorter, so the light cut still starts on the press.
const HEAVY_HOLD_SECONDS: float = 0.18
## A blow that strikes sooner than that hold (the light shield bash, 0.16 s) turns heavy this
## long before its strike instead: frame by frame it had always struck first, and the heavy
## bash never started.
const HEAVY_HOLD_MARGIN: float = 0.04
## From this ground speed on (between the run and the sprint of the player) the first cut is
## the running one.
const RUNNING_CUT_SPEED: float = 7.0
## A cut asked this soon after a roll (or during it) is the low one that rises out of the roll, as
## in Dark Souls 3 and Elden Ring.
const ROLL_CUT_SECONDS: float = 0.25
## Depois do último golpe o lutador fica este tempo em guarda antes de relaxar.
const GUARD_HOLD_SECONDS: float = 3.0
## How many attacks pressed during a blow wait their turn (_pending_attacks).
const PENDING_ATTACKS: int = 2

## Quem usa diz se o lutador está andando; vale para o próximo golpe que começar.
var is_on_the_move: bool = false
## Ponto do alvo travado (TargetLock); Vector3.INF sem trava.
var aim_point: Vector3 = Vector3.INF
## Quem paga a estamina dos golpes (o jogador liga as dele); sem nenhuma, golpe sai de graça.
var vitals: Vitals
## The right hand's weapon, and those behind the blows of the left hand and of both (PlayerOutfit,
## from the ItemCatalog). A weapon changes only its own cuts: power, reach, pace and combo.
var weapon: WieldedWeapon = WieldedWeapon.new()
var weapon_by_attack: Dictionary[Attack, WieldedWeapon] = {}
## Pegada: 1 com uma mão, TWO_HAND_POWER com as duas (WeaponHands); multiplica a força do corte.
var grip_power: float = 1.0
## As duas mãos no cabo: o botão do corte puxa TWO_HAND_SLASH_CHAIN.
var is_two_handed: bool = false
## The cut button is down (WeaponHands): held for HEAVY_HOLD_SECONDS, the cut grows heavy. The
## same goes for the bash of a shield held in two hands.
var is_slash_held: bool = false
## The body whose speed turns a cut into the running cut (PlayerCombat); null: never.
var runner: CharacterBody3D
## Taking a blow (PlayerStagger): no strike starts until the body recovers.
var is_staggered: bool = false
## Rolling (PlayerDodge): an attack asked now waits for the end of the roll. Started at once, the
## cut played standing while the body still slid along the roll.
var is_rolling: bool = false:
	set = _set_rolling
## Clipes trocados pela pegada de agora (WeaponPoses.MOVE_CLIPS_BY_HOLD): sem escudo os mesmos
## golpes tocam o clipe de mão esquerda livre, ou o de duas mãos.
var clip_by_move: Dictionary[Move, StringName] = {}

var _is_attacking: bool = false
var _attack: Attack = Attack.PUNCH
var _move: Move = Move.JAB
var _move_seconds: float = 0.0
var _has_struck: bool = false
var _has_swung: bool = false
var _chain_step: int = 0
## The attacks asked during a blow, in the order pressed (Elden Ring keeps the button pressed during
## a blow and lets it out as soon as it can): three quick taps are the three blows of the combo.
## Past PENDING_ATTACKS the new press takes the place of the last one waiting, so mashing never
## commits to more than that.
var _pending_attacks: Array[Attack] = []
var _roll_cut_seconds_left: float = 0.0
var _guard_seconds_left: float = 0.0
var _is_blocking: bool = false
## O botão do escudo segue apertado: um golpe abre a guarda e, acabado ele, ela volta sozinha.
var _is_guard_held: bool = false
## O golpe atual começou parado: o corte toma o corpo todo e prende os pés. Andando, o corte vai
## no tronco por cima das pernas do passo e o corpo segue andando.
var _is_whole_body: bool = false
var _is_waiting_for_ground: bool = false
var _held_seconds: float = 0.0


func is_attacking() -> bool:
	return _is_attacking


## Em guarda: no meio de um golpe ou há pouco tempo do último.
func is_on_guard() -> bool:
	return _is_attacking or _guard_seconds_left > 0.0


## Escudo erguido agora. Um golpe pedido com ele erguido sai e abre a guarda enquanto dura.
func is_blocking() -> bool:
	return _is_blocking


## Ergue ou baixa o escudo. Erguer corta o golpe em andamento; baixar deixa a guarda armada.
func set_blocking(should_block: bool) -> void:
	_is_guard_held = should_block

	if should_block == _is_blocking:
		return

	if should_block:
		cancel()

	_is_blocking = should_block
	_guard_seconds_left = GUARD_HOLD_SECONDS


## Chute ainda sem a perna de volta ou corte de espada: o clipe é dono do corpo inteiro.
func is_committed() -> bool:
	var is_leg_back: bool = _move_seconds >= CHAIN_SECONDS_BY_MOVE[_move]
	var is_slash: bool = BLADES_BY_ATTACK.has(_attack) and _is_whole_body
	var is_heavy: bool = FighterMoves.HEAVY_MOVES.has(_move)

	return _is_attacking and (is_slash or is_heavy or (_attack == Attack.KICK and not is_leg_back))


## Chute dado parado ou corte de espada no chão: andar agora arrastaria o pé de apoio.
func holds_feet() -> bool:
	var is_grounded_slash: bool = (
		BLADES_BY_ATTACK.has(_attack) and not _is_waiting_for_ground and wields_heavy_weapon()
	)

	var is_rooted: bool = (
		FighterMoves.HEAVY_MOVES.has(_move)
		or (FighterMoves.RUNNING_MOVES.has(_move) and _has_struck)
	)

	return is_committed() and (FLYING_BY_KICK.has(_move) or is_grounded_slash or is_rooted)


## Arma pesada na mão (machado, maça, espada longa): o corte prende os pés e o passo freia.
func wields_heavy_weapon() -> bool:
	return _weapon_of(_attack).weight >= HEAVY_WEAPON_WEIGHT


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
	var strike: Impact
	var is_plunge: bool = move == Move.SLASH_PLUNGE
	var height: float = PLUNGE_STRIKE_HEIGHT if is_plunge else STRIKE_HEIGHT_BY_ATTACK[_attack]
	var is_slash: bool = BLADES_BY_ATTACK.has(_attack)
	var blade: WieldedWeapon = _weapon_of(_attack)
	var radius: float = PLUNGE_STRIKE_RADIUS if is_plunge else STRIKE_RADIUS_BY_ATTACK[_attack]
	var reach: float = STRIKE_REACH_BY_ATTACK[_attack] + (blade.reach if is_slash else 0.0)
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
		radius += minf(blade.reach, 0.0)

	if is_aimed:
		direction = toward_aim.normalized()
		reach = clampf(toward_aim.length(), reach, reach + AIM_EXTRA_REACH)

	strike = (
		Impact
		. new(
			origin + (flat_forward if is_plunge else direction) * reach,
			direction,
			radius,
			energy_of(move) * (blade.power * grip_power if is_slash else 1.0),
			# A thrust is a line from where a cut lands to as far as the body stretches: it still
			# hits what stands close.
			FighterMoves.EXTRA_REACH_BY_MOVE.get(move, 0.0)
		)
	)
	# Só a lâmina derruba árvore aos poucos (WildsChopping); a marca tinha se perdido numa junção.
	strike.is_edged = is_slash

	return strike


func animation_of(move: Move) -> StringName:
	return clip_by_move.get(move, ANIMATION_BY_MOVE[move])


func animation_speed_of(move: Move) -> float:
	if _is_waiting_for_ground and move == _move:
		return 0.0

	return (
		ANIMATION_SPEED_BY_MOVE.get(move, 1.0)
		* (_weapon_of(_attack).speed if SLASH_MOVES.has(move) else 1.0)
	)


## Pede um ataque. Parado, começa já; no meio de um golpe fica guardado e entra na sequência
## assim que o golpe atual permitir.
func request_attack(attack: Attack) -> void:
	if is_staggered:
		return

	if _is_attacking or is_rolling:
		_pending_attacks.resize(mini(_pending_attacks.size(), PENDING_ATTACKS - 1))
		_pending_attacks.append(attack)

		return

	_chain_step = 0

	_start_move(attack, _opening_move(attack))


## Interrompe o golpe (pulo, queda, dano) sem passar pelos sinais de acerto.
func cancel() -> void:
	if not _is_attacking:
		return

	_is_attacking = false
	_is_waiting_for_ground = false
	_pending_attacks.clear()
	move_finished.emit()


func advance(delta: float) -> void:
	_roll_cut_seconds_left = maxf(_roll_cut_seconds_left - delta, 0.0)
	_held_seconds = _held_seconds + delta if is_slash_held else 0.0

	if _is_light_cut_on_its_way() and _held_seconds >= _heavy_hold_seconds():
		_start_move(_attack, _heavy_move())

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

	if not _pending_attacks.is_empty() and _move_seconds >= CHAIN_SECONDS_BY_MOVE[_move]:
		var next: Attack = _pending_attacks[0]
		var still_waiting: Array[Attack] = _pending_attacks.slice(1)

		_chain_step += 1
		_pending_attacks.clear()

		if _start_move(next, _next_in_chain(next)):
			_pending_attacks = still_waiting

			return

	if _move_seconds >= LENGTH_SECONDS_BY_MOVE[_move]:
		_is_attacking = false
		_is_blocking = _is_guard_held
		move_finished.emit()


## The end of a roll lets out what was asked during it.
func _set_rolling(rolling: bool) -> void:
	var asked: Array[Attack] = _pending_attacks.duplicate()

	is_rolling = rolling
	_pending_attacks.clear()
	_roll_cut_seconds_left = 0.0 if rolling else ROLL_CUT_SECONDS

	if not rolling and not asked.is_empty():
		request_attack(asked[0])


## Começa o golpe se a estamina paga (cansado, nada sai); devolve se começou.
func _start_move(attack: Attack, move: Move) -> bool:
	var resolved_move: Move = FLYING_BY_KICK.get(move, move) if is_on_the_move else move
	var stamina_cost: float = STAMINA_BY_MOVE[resolved_move]

	if vitals != null and not vitals.spend(Vitals.Pool.STAMINA, stamina_cost):
		return false

	_attack = attack
	_move = resolved_move
	_is_whole_body = (
		not is_on_the_move
		or move == Move.SLASH_PLUNGE
		or FighterMoves.HEAVY_MOVES.has(move)
		or FighterMoves.RUNNING_MOVES.has(move)
		or FighterMoves.ROLL_MOVES.has(move)
	)
	_move_seconds = 0.0
	_has_struck = false
	_has_swung = false
	_pending_attacks.clear()
	_is_waiting_for_ground = false
	_is_attacking = true
	_is_blocking = false
	_guard_seconds_left = GUARD_HOLD_SECONDS
	move_started.emit(_move)

	return true


## A light cut or a light bash that has not landed yet: holding the button turns it heavy.
func _is_light_cut_on_its_way() -> bool:
	var turns_heavy: bool = _attack == Attack.BASH or BLADES_BY_ATTACK.has(_attack)

	return _is_attacking and turns_heavy and _chain_of(_attack).has(_move) and not _has_struck


func _heavy_hold_seconds() -> float:
	var strike_seconds: float = STRIKE_SECONDS_BY_MOVE[_move] / animation_speed_of(_move)

	return minf(HEAVY_HOLD_SECONDS, strike_seconds - HEAVY_HOLD_MARGIN)


func _heavy_move() -> Move:
	if _attack == Attack.BASH:
		return Move.BASH_HEAVY

	return _by_grip(_attack, MovesetBlows.HEAVY_BY_GRIP)


func _weapon_of(attack: Attack) -> WieldedWeapon:
	return weapon_by_attack.get(attack, weapon)


## What the weapon behind that attack does, from a table of MovesetBlows by grip and moveset.
func _by_grip(attack: Attack, blows: Dictionary[MovesetBlows.Grip, Dictionary]) -> Variant:
	var one_weapon: MovesetBlows.Grip = (
		MovesetBlows.Grip.TWO_HANDS if is_two_handed else MovesetBlows.Grip.ONE_HAND
	)
	var grip: MovesetBlows.Grip = MovesetBlows.Grip.TWIN if attack == Attack.TWIN else one_weapon

	return blows[grip][_weapon_of(attack).moveset]


func _is_running() -> bool:
	return (
		runner != null
		and runner.is_on_floor()
		and Vector2(runner.velocity.x, runner.velocity.z).length() >= RUNNING_CUT_SPEED
	)


func _chain_of(attack: Attack) -> Array:
	if BLADES_BY_ATTACK.has(attack):
		return _by_grip(attack, MovesetBlows.CHAIN_BY_GRIP)

	return CHAIN_BY_ATTACK[attack]


## The first blow: a cut out of a roll or out of a sprint has its own.
func _opening_move(attack: Attack) -> Move:
	if not BLADES_BY_ATTACK.has(attack):
		return _next_in_chain(attack)

	if _roll_cut_seconds_left > 0.0:
		return _by_grip(attack, MovesetBlows.ROLL_BY_GRIP)

	if _is_running():
		return _by_grip(attack, MovesetBlows.RUNNING_BY_GRIP)

	return _next_in_chain(attack)


func _next_in_chain(attack: Attack) -> Move:
	var chain: Array = _chain_of(attack)

	return chain[_chain_step % chain.size()]
