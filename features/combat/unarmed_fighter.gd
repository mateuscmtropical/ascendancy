class_name UnarmedFighter
extends Node
## Luta corpo a corpo: encadeia socos, chutes e cortes, guarda pedido antecipado e avisa acerto.
## Com escudo, segura a defesa. Não toca animação nem lê teclado. Todo golpe é do corpo inteiro;
## no ar o corte vira mergulho. A sequência espera o próximo golpe (BlowFlourish).

signal move_started(move: Move)
signal strike_reached(move: Move)
## O braço ou a perna começa a cortar o ar: hora do som do golpe.
signal swing_started(attack: Attack)
signal move_finished
signal arc_changed(enabled: bool)

## BASH: the shield in two hands. OFF_SLASH: the left weapon alone. TWIN: both at once (P50).
enum Attack { PUNCH, KICK, SLASH, BASH, OFF_SLASH, TWIN }

## O enum dos golpes mora em FighterMoves; aqui segue com o nome de sempre (UnarmedFighter.Move).
# gdlint: disable=constant-name
const Move = FighterMoves.Move
const AttackWindows = preload("res://features/combat/attack_windows.gd")
const BlowTrack = preload("res://features/combat/blow_track.gd")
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
## O som do golpe começa este tempo de clipe antes do acerto (compose_sounds.py, SWING_BY_ATTACK).
const SWING_LEAD_SECONDS: float = 0.09
## Holding the cut button this long turns the light cut on its way into the heavy one
## (FighterMoves.HEAVY_MOVES); a tap is shorter.
const HEAVY_HOLD_SECONDS: float = 0.18
## A blow that strikes sooner than that (the light shield bash) turns heavy this long before it.
const HEAVY_HOLD_MARGIN: float = 0.04
## From this ground speed on (above the run) the first cut is the running one.
const RUNNING_CUT_SPEED: float = 7.0
## A cut asked this soon after a roll (or during it) is the low one that rises out of it.
const ROLL_CUT_SECONDS: float = 0.25
## Depois do último golpe o lutador fica este tempo em guarda antes de relaxar.
const GUARD_HOLD_SECONDS: float = 3.0
## Attack-only recovery lock after bouncing off steel or shield (dodge stays open).
const BOUNCE_LOCK_SECONDS: float = 0.22

@export var windows: AttackWindows = AttackWindows.new()
@export var freeze: HitFreeze = HitFreeze.new()

var was_blocked: bool = false

## Quem usa diz se o lutador está andando; vale para o próximo golpe que começar.
var is_on_the_move: bool = false
## What the direction held asks of the next blow, from the locked target (BlowTravel.kind_toward).
var asked_flourish: BlowFlourish.Kind = BlowFlourish.Kind.PLAIN
## How the blow of now comes out.
var flourish: BlowFlourish.Kind = BlowFlourish.Kind.PLAIN
## How much of its force the blow of now carries (ComboRhythm.LINKED_FORCE).
var linked_force: float = 1.0
## A timely defence just now (TimelyDefence): the first blow answers it spinning.
var is_countering: bool = false
## Ponto do alvo travado (TargetLock); Vector3.INF sem trava.
var aim_point: Vector3 = Vector3.INF
## How far (m) the blow of now lunges by its strike (BlowStep); whoever moves the body says.
var lunge_metres: float = 0.0
## Quem paga a estamina dos golpes (o jogador liga as dele); sem nenhuma, golpe sai de graça.
var vitals: Vitals
## The right hand's weapon, and those of the left hand and both (PlayerOutfit, ItemCatalog).
var weapon: WieldedWeapon = WieldedWeapon.new()
var weapon_by_attack: Dictionary[Attack, WieldedWeapon] = {}
## Pegada: 1 com uma mão, TWO_HAND_POWER com as duas (WeaponHands).
var grip_power: float = 1.0
var is_two_handed: bool = false
## The cut button is down (WeaponHands): held for HEAVY_HOLD_SECONDS, the cut (or bash) grows heavy.
var is_slash_held: bool = false:
	set(value):
		is_slash_held = value
		if not value:
			_held_seconds = 0.0
## The body whose speed turns a cut into the running cut (PlayerCombat); null: never.
var runner: CharacterBody3D
var sprint_requested: Callable
## The blow of now is the last one of its combo.
var is_combo_end: bool = false
## Taking a blow (PlayerStagger): no strike starts until the body recovers.
var is_staggered: bool = false:
	set(value):
		is_staggered = value
		if value:
			is_slash_held = false
## Rolling (PlayerDodge): an attack asked now waits for the end of the roll.
var is_rolling: bool = false:
	set = _set_rolling
## A starter spell on its way out of the left hand (QuickCast): blows wait, the shield is down.
var is_casting: bool = false:
	set = _set_casting
## Clipes trocados pela pegada de agora (WeaponPoses.MOVE_CLIPS_BY_HOLD); a esquerda tem os dela.
var clip_by_move: Dictionary[Move, StringName] = {}
## Where the blow of now found the body: some have a clip for each place (FlowClips).
var entry: FlowClips.Entry = FlowClips.Entry.GUARD

var _is_attacking: bool = false
var _attack: Attack = Attack.PUNCH
var _move: Move = Move.JAB
var _move_seconds: float = 0.0
var _has_struck: bool = false
var _track: BlowTrack = BlowTrack.new()
var _chain_step: int = 0
## Which of its combos the one-handed sword is on (FighterMoves.CUT_ROUTES).
var _route: int = -1
## The combo under way: another button or grip starts its own from the first blow.
var _chain: Array = []
var _next_attack: Attack
var _attack_left: float = 0.0
var _roll_cut_seconds_left: float = 0.0
var _guard_seconds_left: float = 0.0
var _is_blocking: bool = false
## O botão do escudo segue apertado: um golpe abre a guarda e, acabado ele, ela volta sozinha.
var _is_guard_held: bool = false
var _rhythm: ComboRhythm = ComboRhythm.new()
var _is_waiting_for_ground: bool = false
var _held_seconds: float = 0.0
var _bounce_lock_left: float = 0.0


func _init() -> void:
	add_child(_track)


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


## O clipe do golpe é dono do corpo inteiro; do chute, só até a perna voltar.
func is_committed() -> bool:
	return _is_attacking and (_attack != Attack.KICK or not _is_chain_open())


## Chute dado parado ou corte de espada no chão: andar agora arrastaria o pé de apoio.
func holds_feet() -> bool:
	var is_grounded_slash: bool = (
		BLADES_BY_ATTACK.has(_attack) and not _is_waiting_for_ground and wields_heavy_weapon()
	)
	var is_rooted: bool = (
		FighterMoves.HEAVY_MOVES.has(_move)
		or FighterMoves.ROLL_MOVES.has(_move)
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


## Pedido de ataque com a espada no ar: o mergulho.
func request_plunge() -> void:
	if _is_blocking or _is_attacking:
		return

	_chain_step = 0

	if not _start_move(Attack.SLASH, Move.SLASH_PLUNGE):
		return

	_move_seconds = PLUNGE_HOLD_SECONDS
	_is_waiting_for_ground = true


## O corpo do mergulho tocou o chão: a espada desce e acerta.
func land() -> void:
	_is_waiting_for_ground = false


func energy_of(move: Move) -> float:
	return ENERGY_BY_MOVE[move]


## O golpe chegando no cenário, para um corpo em body_position virado para forward.
func impact_of(move: Move, body_position: Vector3, forward: Vector3) -> Impact:
	return BlowImpact.of(self, move, body_position, forward)


func animation_of(move: Move) -> StringName:
	var is_left: bool = _attack == Attack.OFF_SLASH
	var clips: Dictionary = FighterMoves.OFF_ANIMATION_BY_MOVE if is_left else clip_by_move
	var clip: StringName = clips.get(move, ANIMATION_BY_MOVE[move])

	return FlowClips.at(clip, entry) if move == _move else clip


func animation_speed_of(move: Move) -> float:
	if _is_waiting_for_ground and move == _move:
		return 0.0

	return (
		ANIMATION_SPEED_BY_MOVE.get(move, 1.0)
		* (_weapon_of(_attack).speed if SLASH_MOVES.has(move) else 1.0)
	)


## Pede um ataque. Parado, começa já; no meio de um golpe fica guardado e entra assim que der.
func request_attack(attack: Attack) -> void:
	_held_seconds = 0.0
	if _is_attacking or _bounce_lock_left > 0.0 or _is_body_taken():
		_next_attack = attack
		_attack_left = windows.buffer_seconds()
		_rhythm.press_late()
		return
	if _rhythm.is_over() or _chain_of(attack) != _chain:
		_chain_step = 0
		_route += 1
		_start_move(attack, _opening_move(attack))
	elif _roll_cut_seconds_left > 0.0:
		_start_move(attack, _opening_move(attack))
	else:
		_go_on(attack, _rhythm.is_paused())


func _is_body_taken() -> bool:
	return is_rolling or is_staggered or is_casting or HitFreeze.is_held(runner)


## Interrompe o golpe (pulo, queda, dano) sem passar pelos sinais de acerto.
func cancel() -> void:
	_attack_left = 0.0
	if not _is_attacking:
		return
	_is_attacking = false
	_is_waiting_for_ground = false
	_rhythm.open()
	move_finished.emit()


func advance(delta: float, input_only: bool = false) -> void:
	if not is_casting:
		_attack_left = maxf(0.0, _attack_left - AttackWindows.elapsed(delta))
	if not HitFreeze.is_held(runner):
		_bounce_lock_left = maxf(_bounce_lock_left - delta, 0.0)
	if input_only or _is_body_taken():
		return
	if was_blocked and _is_attacking:
		# O broquel devolve a espada à guarda sem atravessar o defensor.
		was_blocked = false
		_is_attacking = false
		_bounce_lock_left = BOUNCE_LOCK_SECONDS
		_guard_seconds_left = GUARD_HOLD_SECONDS
		move_finished.emit()
	_roll_cut_seconds_left = maxf(_roll_cut_seconds_left - delta, 0.0)
	_held_seconds = _held_seconds + delta if is_slash_held else 0.0
	if _is_light_cut_on_its_way() and _held_seconds >= _heavy_hold_seconds():
		_start_move(_attack, _heavy_move())
	_rhythm.advance(delta, _can_go_on(), is_staggered)
	if not _is_attacking:
		_take_next()
		_guard_seconds_left = maxf(_guard_seconds_left - delta, 0.0)
		return
	# O mergulho começa no alto, parado no quadro de espera.
	if _is_waiting_for_ground:
		return
	_move_seconds += delta * animation_speed_of(_move)
	_track.advance(maxf(0.0, _move_seconds - _track.current_animation_position))
	if HitFreeze.is_held(runner) or was_blocked or _take_next():
		return
	if _move_seconds >= LENGTH_SECONDS_BY_MOVE[_move] or _lets_go():
		_is_attacking = false
		_is_blocking = _is_guard_held
		move_finished.emit()


## The next blow of the combo; late (is_late), its last one at once, and the combo starts over.
func _go_on(attack: Attack, is_late: bool) -> bool:
	var chain: Array = _chain_of(attack)
	_chain_step += 1
	if _chain_step % chain.size() == 0:
		_route += 1
	if is_late and attack != Attack.KICK and _chain_step % chain.size() != 0:
		_chain_step = chain.size() - 1
		return _start_move(attack, chain[-1], BlowFlourish.Kind.SPIN)
	return _start_move(attack, _next_in_chain(attack))


## The next blow may start by itself; until then the end of this one is held.
func _is_chain_open() -> bool:
	return _move_seconds >= CHAIN_SECONDS_BY_MOVE[_move]


## With a direction held the legs go back to the step as soon as the next blow could start.
func _lets_go() -> bool:
	return _is_chain_open() and is_on_the_move and not FighterMoves.HEAVY_MOVES.has(_move)


func _can_go_on() -> bool:
	return (not _is_attacking or _is_chain_open()) and not is_rolling


## The end of a roll lets out what was asked during it.
func _set_rolling(rolling: bool) -> void:
	is_rolling = rolling
	if rolling:
		is_slash_held = false
	_roll_cut_seconds_left = 0.0 if rolling else ROLL_CUT_SECONDS
	if not rolling:
		_take_next()


func _set_casting(casting: bool) -> void:
	is_casting = casting
	_is_blocking = _is_guard_held and not casting and not _is_attacking


func _take_next() -> bool:
	if _attack_left <= 0.0 or _bounce_lock_left > 0.0 or was_blocked or _is_body_taken():
		return false
	if not _is_attacking:
		_attack_left = 0.0
		request_attack(_next_attack)
		return _is_attacking
	if not windows.can_cancel_into_combo(self):
		return false
	var early: bool = not _is_chain_open()
	var started: bool
	if _chain_of(_next_attack) != _chain:
		_chain_step = 0
		started = _start_move(_next_attack, _next_in_chain(_next_attack))
	else:
		started = _go_on(_next_attack, _rhythm.is_press_late)
	if not started:
		return false
	linked_force = ComboRhythm.LINKED_FORCE if early else 1.0
	return true


## Começa o golpe se a estamina paga (cansado, nada sai); devolve se começou.
func _start_move(
	attack: Attack, move: Move, asked: BlowFlourish.Kind = BlowFlourish.Kind.PLAIN
) -> bool:
	var resolved_move: Move = FLYING_BY_KICK.get(move, move) if is_on_the_move else move
	var stamina_cost: float = STAMINA_BY_MOVE[resolved_move]
	var combo: Array = _chain_of(attack) if attack != Attack.KICK else []
	var is_answer: bool = is_countering and _chain_step == 0

	if vitals != null and not vitals.spend(Vitals.Pool.STAMINA, stamina_cost):
		return false

	entry = FlowClips.entry_after(self)
	_attack = attack
	_chain = _chain_of(attack)
	_move = resolved_move
	is_combo_end = _chain.size() > 1 and _chain.back() == _move
	flourish = asked
	if asked == BlowFlourish.Kind.PLAIN:
		flourish = ComboRhythm.flourish_of(combo, move, asked_flourish, is_answer)
	_move_seconds = 0.0
	_held_seconds = 0.0
	was_blocked = false
	_has_struck = false
	_track.begin(_move)
	_rhythm.open()
	linked_force = 1.0
	_attack_left = 0.0
	_is_waiting_for_ground = false
	_is_attacking = true
	_is_blocking = false
	_guard_seconds_left = GUARD_HOLD_SECONDS
	move_started.emit(_move)

	return true


## A light blow (combo, roll or bash) that has not landed yet: holding the button turns it heavy.
func _is_light_cut_on_its_way() -> bool:
	var is_blade: bool = BLADES_BY_ATTACK.has(_attack)
	var is_rolled: bool = is_blade and _move == _by_grip(_attack, MovesetBlows.ROLL_BY_GRIP)
	var is_combo: bool = _chain_of(_attack).has(_move) and (is_blade or _attack == Attack.BASH)

	return _is_attacking and (is_rolled or is_combo) and not _has_struck


func _heavy_hold_seconds() -> float:
	var strike_seconds: float = STRIKE_SECONDS_BY_MOVE[_move] / animation_speed_of(_move)

	return minf(HEAVY_HOLD_SECONDS, strike_seconds - HEAVY_HOLD_MARGIN)


func _heavy_move() -> Move:
	var is_bash: bool = _attack == Attack.BASH

	return Move.BASH_HEAVY if is_bash else _by_grip(_attack, MovesetBlows.HEAVY_BY_GRIP)


func _weapon_of(attack: Attack) -> WieldedWeapon:
	return weapon_by_attack.get(attack, weapon)


## What the weapon behind that attack does, from a table of MovesetBlows by grip and moveset.
func _by_grip(attack: Attack, blows: Dictionary[MovesetBlows.Grip, Dictionary]) -> Variant:
	var grip: MovesetBlows.Grip = MovesetBlows.grip_of(attack == Attack.TWIN, is_two_handed)

	return blows[grip][_weapon_of(attack).moveset]


func _is_running() -> bool:
	return (
		runner != null
		and runner.is_on_floor()
		and Vector2(runner.velocity.x, runner.velocity.z).length() >= RUNNING_CUT_SPEED
		and (not sprint_requested.is_valid() or sprint_requested.call())
	)


func _chain_of(attack: Attack) -> Array:
	if attack == Attack.SLASH and not is_two_handed and weapon.moveset == FighterMoves.Moveset.CUT:
		return FighterMoves.CUT_ROUTES[maxi(_route, 0) % FighterMoves.CUT_ROUTES.size()]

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
