class_name BossPilot
extends RefCounted
## Quem joga pelo herói contra um chefe (BossArena, CaveRun): anda com a mira travada, rola ou ergue
## o escudo no aviso e corta nas aberturas; a reação varia e às vezes chega tarde, como a de gente.

## As táticas de quem só bate.
const CARELESS: Array[BossArena.Tactic] = [BossArena.Tactic.SWORD, BossArena.Tactic.CIRCLE]
const SLASH_EVERY_SECONDS: float = 0.4
## Quanto antes do acerto o piloto reage: a rolada livra nos primeiros 0,4 s, então quem reage antes
## disso apanha no fim dela, e quem reage em cima da hora também.
const REACTION: Vector2 = Vector2(0.06, 0.46)
## Quanto antes do acerto quem apara ergue o escudo: a janela é TimelyDefence.GUARD_WINDOW, e gente
## erra para os dois lados.
const PARRY_REACTION: Vector2 = Vector2(0.03, 0.3)
## Acerto que ainda demora isto deixa dar um corte.
const FREE_SECONDS: float = 0.95
const STRIKE_MARGIN: float = 0.5
const CUT_REACH: float = 2.3
const WIDE_BODY: float = 0.7
const ROLL_STAMINA: float = 20.0
const BLOCK_STAMINA: float = 46.0
const FIREBALL_FROM: float = 5.0
const FIREBALL_SLICE: int = 2
const SLASH_ACTION: StringName = &"attack_punch"
const SHIELD_ACTION: StringName = &"attack_kick"
const HELD_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_right", &"sprint", SHIELD_ACTION, SLASH_ACTION
]
const FACING_COSINE: float = 0.9
const AIM_HEIGHT: float = 1.1

var tactic: BossArena.Tactic = BossArena.Tactic.ROLL

var _slash_wait: float = 0.0
var _charge_seconds: float = -1.0
var _reaction: float = 0.2
var _parry_reaction: float = 0.15
var _has_answered: bool = false
var _roll_side: float = 1.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _player: PlayerController
var _model: Node3D
var _vitals: Vitals
var _dodge: PlayerDodge
var _wheel: SpellWheel
var _lock: TargetLock
var _camera_yaw: Node3D
var _camera_pitch: Node3D


func _init(player: PlayerController, how: BossArena.Tactic, fight_seed: int) -> void:
	tactic = how
	_random.seed = fight_seed
	_player = player
	_model = player.get_node(^"CharacterModel")
	_vitals = player.get_node(^"Vitals")
	_dodge = player.get_node(^"PlayerDodge")
	_wheel = player.get_node(^"SpellWheel")
	_lock = player.get_node(^"TargetLock")
	_camera_yaw = player.get_node(^"CameraYaw")
	_camera_pitch = player.get_node(^"CameraYaw/CameraPitch")


## Um passo de física contra boss.
func play(boss: Boss, delta: float) -> void:
	var to_boss: Vector3 = boss.global_position - _player.global_position
	# Bicho largo segura o herói mais longe do meio dele.
	var distance: float = (
		Vector2(to_boss.x, to_boss.z).length() - maxf(boss.body_size().x - WIDE_BODY, 0.0)
	)

	_slash_wait = maxf(_slash_wait - delta, 0.0)
	_look_at(boss)

	if _charge_seconds >= 0.0:
		_keep_charging(boss, delta)

		return

	if _is_careful() and _is_threatened(boss, distance):
		_answer(boss, to_boss)

		return

	_hold(SHIELD_ACTION, false)

	if _is_careful() and _seconds_to_lash() <= _reaction:
		_roll_from(to_boss)

		return

	if tactic == BossArena.Tactic.MAGIC and _can_throw(boss, distance):
		_begin_fireball()

		return

	if _should_wait(boss):
		_hold(&"move_forward", false)

		return

	_hold(&"move_forward", distance > CUT_REACH or not _is_facing(to_boss))
	_hold(&"sprint", distance > 8.0)
	_hold(&"move_right", tactic == BossArena.Tactic.CIRCLE and distance < CUT_REACH + 1.0)

	if distance <= CUT_REACH + 0.2 and _is_facing(to_boss) and _slash_wait <= 0.0:
		_slash_wait = SLASH_EVERY_SECONDS
		press(SLASH_ACTION, true)
		press(SLASH_ACTION, false)


## Um acerto vem aí e ele alcança o herói.
func _is_threatened(boss: Boss, distance: float) -> bool:
	var left: float = boss.seconds_to_strike()

	if left >= FREE_SECONDS or left <= 0.0:
		_has_answered = false

		return false

	return distance < boss.strike_reach() + STRIKE_MARGIN


## Sem fôlego, ou com o chefe já erguendo a arma: espera a abertura em vez de cortar.
func _should_wait(boss: Boss) -> bool:
	var is_short_of_breath: bool = _vitals.value(Vitals.Pool.STAMINA) < ROLL_STAMINA * 2.0
	var distance: float = boss.global_position.distance_to(_player.global_position)

	return is_short_of_breath and not boss.is_recovering() and distance < 7.0 and _is_careful()


func _is_careful() -> bool:
	return not CARELESS.has(tactic)


## Escudo quando a estamina paga; senão (ou na tática de rolar) rola para o lado na hora sorteada.
func _answer(boss: Boss, to_boss: Vector3) -> void:
	var can_block: bool = _vitals.value(Vitals.Pool.STAMINA) >= BLOCK_STAMINA

	if tactic == BossArena.Tactic.GUARD and can_block:
		_hold(&"move_forward", not _is_facing(to_boss))
		_hold(SHIELD_ACTION, true)

		return

	if tactic == BossArena.Tactic.PARRY and boss.is_next_deflectable():
		_hold(&"move_forward", not _is_facing(to_boss))

		if not _has_answered and boss.seconds_to_strike() <= _parry_reaction:
			_has_answered = true
			_parry_reaction = _random.randf_range(PARRY_REACTION.x, PARRY_REACTION.y)
			_hold(SHIELD_ACTION, true)

		return

	_hold(SHIELD_ACTION, false)
	_hold(&"move_forward", false)

	if _has_answered or boss.seconds_to_strike() > _reaction:
		return

	_has_answered = true
	_roll_from(to_boss)


## Quanto falta para a corrente que passa debaixo do herói saltar (ChainLash).
func _seconds_to_lash() -> float:
	var waits: Array = _player.get_tree().get_nodes_in_group(ChainLash.GROUP).map(
		func(lash: Node) -> float:
			return (lash as ChainLash).seconds_to_hit(_player.global_position)
	)

	return INF if waits.is_empty() else waits.min()


func _roll_from(to_boss: Vector3) -> void:
	_reaction = _random.randf_range(REACTION.x, REACTION.y)
	_roll_side = -_roll_side
	_dodge.start((Vector3.UP.cross(to_boss).normalized() * _roll_side + to_boss * 0.1).normalized())


func _can_throw(boss: Boss, distance: float) -> bool:
	var has_mana: bool = _wheel.can_afford(_wheel.spells[FIREBALL_SLICE])

	return boss.is_fighting() and has_mana and distance >= FIREBALL_FROM


func _begin_fireball() -> void:
	var slice: Vector2 = Vector2.UP.rotated(TAU * FIREBALL_SLICE / _wheel.spells.size())

	_hold(&"move_forward", false)
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.point(slice * SpellWheel.AIM_REACH)
	_wheel.press_cast()
	_charge_seconds = 0.0 if _wheel.charging_spell != null else -1.0


## Até onde este herói carrega (FireballLevels).
func _full_charge() -> float:
	return (_wheel.spells[FIREBALL_SLICE] as FireballSpell).top_seconds()


func _keep_charging(boss: Boss, delta: float) -> void:
	var is_close: bool = boss.global_position.distance_to(_player.global_position) < 3.5

	_charge_seconds += delta

	if _charge_seconds < _full_charge() and not is_close:
		return

	_wheel.release_cast()
	_charge_seconds = -1.0


func _look_at(boss: Boss) -> void:
	var to_point: Vector3 = (
		boss.global_position + Vector3.UP * AIM_HEIGHT - _camera_yaw.global_position
	)
	var flat_distance: float = Vector2(to_point.x, to_point.z).length()

	if boss.is_fighting() and _lock.target() == null and _slash_wait <= 0.0:
		press(TargetLock.ACTION, true)
		press(TargetLock.ACTION, false)

	if _lock.target() != null:
		return

	_camera_yaw.global_rotation.y = atan2(-to_point.x, -to_point.z)
	_camera_pitch.rotation.x = -atan2(0.5, maxf(flat_distance, 0.1))


func _is_facing(direction: Vector3) -> bool:
	var forward: Vector3 = _model.global_basis.z
	var flat_forward: Vector2 = Vector2(forward.x, forward.z).normalized()

	return flat_forward.dot(Vector2(direction.x, direction.z).normalized()) >= FACING_COSINE


func _hold(action: StringName, is_held: bool) -> void:
	if is_held == Input.is_action_pressed(action):
		return

	if action == SHIELD_ACTION:
		press(action, is_held)
	elif is_held:
		Input.action_press(action)
	else:
		Input.action_release(action)


## Aperta ou solta uma ação, como o teclado.
func press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)


## Nada fica apertado depois (o Input é global).
func let_go() -> void:
	for action in HELD_ACTIONS:
		Input.action_release(action)
