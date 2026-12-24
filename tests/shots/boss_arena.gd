class_name BossArena
extends Node3D
## Arena de teste dos chefes: um chão plano, um raio e o BossFight, com um piloto que joga pelo
## herói no nível esperado do chefe (BossCatalog) e imprime o placar numa linha JSON. O piloto anda
## com a mira travada, rola ou ergue o escudo no aviso e corta nas aberturas; a reação dele varia e
## às vezes chega tarde, como a de gente (REACTION). Argumentos:
## --boss=boss_2, --tactic=roll|guard|sword|magic|circle (corta rodando em volta, sem se defender)
## |parry (ergue o escudo na hora do golpe e rola do que não se apara),
## --seed=N, --level=N (padrão: o do chefe), --prize-gear (com a arma e a roupa que ele deixa),
## --in-place (a luta na arena do lugar dele, no DungeonCatalog, em vez do chão liso).
## Simulação: --headless --fixed-fps 60. Gravação: --write-movie com --fixed-fps 60.

signal finished(report: Dictionary)

enum Tactic { ROLL, GUARD, SWORD, MAGIC, CIRCLE, PARRY }

const DATA_PREFIX: String = "CHEFE_DATA "
const BOSS_ARGUMENT: String = "--boss="
const TACTIC_ARGUMENT: String = "--tactic="
const SEED_ARGUMENT: String = "--seed="
const LEVEL_ARGUMENT: String = "--level="
const IN_PLACE_ARGUMENT: String = "--in-place"
const GEAR_ARGUMENT: String = "--prize-gear"
## As táticas de quem só bate.
const CARELESS: Array[Tactic] = [Tactic.SWORD, Tactic.CIRCLE]
const TACTIC_BY_NAME: Dictionary[String, Tactic] = {
	"roll": Tactic.ROLL,
	"guard": Tactic.GUARD,
	"sword": Tactic.SWORD,
	"magic": Tactic.MAGIC,
	"circle": Tactic.CIRCLE,
	"parry": Tactic.PARRY,
}
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
## O progresso da simulação nunca toca no de quem joga.
const LEDGER_PATH: String = "user://boss_arena_progress.cfg"
const MAX_SECONDS: float = 420.0
const END_HOLD_SECONDS: float = 5.0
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
## Mais devagar que isto (m/s), parado.
const STILL_SPEED: float = 0.4
const FACING_COSINE: float = 0.9
const AIM_HEIGHT: float = 1.1

@export var boss_id: StringName = &"boss_2"
@export var tactic: Tactic = Tactic.ROLL
@export var fight_seed: int = 1
@export var level: int = 0
@export var has_prize_gear: bool = false
@export var arena_radius: float = 13.0
@export var is_standalone: bool = true

var _seconds: float = 0.0
var _fight_seconds: float = 0.0
var _slash_wait: float = 0.0
var _charge_seconds: float = -1.0
var _reaction: float = 0.2
var _parry_reaction: float = 0.15
var _was_broken: bool = false
var _boss_was: Vector3
var _has_answered: bool = false
var _roll_side: float = 1.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _report: Dictionary = {}

@onready var _player: PlayerController = $Player
@onready var _model: Node3D = $Player/CharacterModel
@onready var _vitals: Vitals = $Player/Vitals
@onready var _combat: PlayerCombat = $Player/PlayerCombat
@onready var _dodge: PlayerDodge = $Player/PlayerDodge
@onready var _wheel: SpellWheel = $Player/SpellWheel
@onready var _lock: TargetLock = $Player/TargetLock
@onready var _camera_yaw: Node3D = $Player/CameraYaw
@onready var _camera_pitch: Node3D = $Player/CameraYaw/CameraPitch
@onready var _fight: BossFight = $BossFight


func _ready() -> void:
	if is_standalone:
		DisplayServer.window_set_position(OFFSCREEN_POSITION)
		BossLedger.path = LEDGER_PATH
		DirAccess.remove_absolute(LEDGER_PATH)
		_read_arguments()

	_random.seed = fight_seed
	_player.make_camera_current()
	_grow_hero()
	_report = {
		"boss": boss_id,
		"tactic": Tactic.find_key(tactic),
		"seed": fight_seed,
		"level": level,
		"hero_health": _vitals.maximum(Vitals.Pool.HEALTH),
		"hits": 0,
		"health_lost": 0.0,
		"second_phase_at": -1.0,
		"broken": 0,
		"moves": {},
		"from": {},
		"rhythm": {},
	}
	_combat.hurt.connect(_on_hurt)
	_combat.timely.deflected.connect(_count.bind("deflects").unbind(1))
	_combat.timely.slipped.connect(_count.bind("slips").unbind(1))
	_vitals.died.connect(_finish.bind(false))
	_fight.won.connect(_finish.bind(true))
	_fight.setup(boss_id, Vector3.ZERO, arena_radius, _player)
	_fight.boss.seed_random(fight_seed)
	_fight.boss.phase_changed.connect(_on_phase_changed)
	_fight.boss.move_started.connect(_on_move_started)
	_fight.boss.landed.connect(_beat.bind(&"strikes", 1.0).unbind(1))
	_press(&"toggle_weapon", true)
	_press(&"toggle_weapon", false)


func _physics_process(delta: float) -> void:
	_seconds += delta
	_slash_wait = maxf(_slash_wait - delta, 0.0)

	if _report.has("won"):
		return

	if _seconds >= MAX_SECONDS:
		_finish(false)

		return

	if _fight.is_fighting():
		_fight_seconds += delta
		_watch(_fight.boss, delta)

	if _fight.boss.state() == Boss.State.BROKEN and not _was_broken:
		_report["broken"] += 1

	_was_broken = _fight.boss.state() == Boss.State.BROKEN
	_play(_fight.boss, delta)


## O ritmo de cada fase, em segundos: no golpe, aberto, quebrado, e quanto disso ele passa parado
## sem golpe nenhum a caminho (still), que é o que faz uma luta parecer morta.
func _watch(boss: Boss, delta: float) -> void:
	var step: Vector3 = (boss.global_position - _boss_was) * Vector3(1.0, 0.0, 1.0)

	_boss_was = boss.global_position
	_beat(&"seconds", delta)
	_beat(StringName(String(Boss.State.find_key(boss.state())).to_lower()), delta)

	if boss.state() != Boss.State.MOVE and step.length() < STILL_SPEED * delta:
		_beat(&"still", delta)


func _beat(what: StringName, amount: float) -> void:
	var rhythm: Dictionary = _report["rhythm"].get_or_add("phase_%d" % _fight.boss.phase, {})

	rhythm[what] = snappedf(rhythm.get(what, 0.0) + amount, 0.001)


## O placar até aqui (o mesmo de finished no fim).
func report() -> Dictionary:
	return _report


func _play(boss: Boss, delta: float) -> void:
	var to_boss: Vector3 = boss.global_position - _player.global_position
	# Bicho largo segura o herói mais longe do meio dele.
	var distance: float = (
		Vector2(to_boss.x, to_boss.z).length() - maxf(boss.body_size().x - WIDE_BODY, 0.0)
	)

	_look_at(boss.global_position)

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

	if tactic == Tactic.MAGIC and _can_throw(boss, distance):
		_begin_fireball()

		return

	if _should_wait(boss):
		_hold(&"move_forward", false)

		return

	_hold(&"move_forward", distance > CUT_REACH or not _is_facing(to_boss))
	_hold(&"sprint", distance > 8.0)
	_hold(&"move_right", tactic == Tactic.CIRCLE and distance < CUT_REACH + 1.0)

	if distance <= CUT_REACH + 0.2 and _is_facing(to_boss) and _slash_wait <= 0.0:
		_slash_wait = SLASH_EVERY_SECONDS
		_press(SLASH_ACTION, true)
		_press(SLASH_ACTION, false)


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

	if tactic == Tactic.GUARD and can_block:
		_hold(&"move_forward", not _is_facing(to_boss))
		_hold(SHIELD_ACTION, true)

		return

	if tactic == Tactic.PARRY and boss.is_next_deflectable():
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
	var waits: Array = get_tree().get_nodes_in_group(ChainLash.GROUP).map(
		func(lash: Node) -> float:
			return (lash as ChainLash).seconds_to_hit(_player.global_position)
	)

	return INF if waits.is_empty() else waits.min()


func _roll_from(to_boss: Vector3) -> void:
	_reaction = _random.randf_range(REACTION.x, REACTION.y)
	_roll_side = -_roll_side
	_dodge.start((Vector3.UP.cross(to_boss).normalized() * _roll_side + to_boss * 0.1).normalized())


func _can_throw(boss: Boss, distance: float) -> bool:
	var has_mana: bool = (
		_vitals.value(Vitals.Pool.MANA) >= SpellWheel.MANA_BY_SPELL[&"FireballSpell"]
	)

	return boss.is_fighting() and has_mana and distance >= FIREBALL_FROM


func _begin_fireball() -> void:
	var slice: Vector2 = Vector2.UP.rotated(TAU * FIREBALL_SLICE / _wheel.spells.size())

	_hold(&"move_forward", false)
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.point(slice * SpellWheel.AIM_REACH)
	_wheel.press_cast()
	_charge_seconds = 0.0 if _wheel.charging_spell != null else -1.0


func _keep_charging(boss: Boss, delta: float) -> void:
	var is_close: bool = boss.global_position.distance_to(_player.global_position) < 3.5

	_charge_seconds += delta

	if _charge_seconds < FireballSpell.FULL_CHARGE_SECONDS and not is_close:
		return

	_wheel.release_cast()
	_charge_seconds = -1.0


func _look_at(point: Vector3) -> void:
	var to_point: Vector3 = point + Vector3.UP * AIM_HEIGHT - _camera_yaw.global_position
	var flat_distance: float = Vector2(to_point.x, to_point.z).length()

	if _fight.is_fighting() and _lock.target() == null and _slash_wait <= 0.0:
		_press(TargetLock.ACTION, true)
		_press(TargetLock.ACTION, false)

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
		_press(action, is_held)
	elif is_held:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)


## O herói no nível esperado: metade dos pontos na vida, metade na força, e a espada longa da loja.
func _grow_hero() -> void:
	var inventory: Inventory = _player.get_node(^"Inventory") as Inventory
	var points: int

	level = level if level > 0 else BossCatalog.of(boss_id)["level"]
	points = (level - 1) * PlayerCombat.POINTS_PER_LEVEL

	for past_level in range(1, level):
		_combat.earn_xp(PlayerCombat.XP_PER_LEVEL * past_level)

	if points > 1:
		(
			_combat
			. spend_points(
				{
					HeroAttributes.Stat.HEALTH: ceili(points * 0.5),
					HeroAttributes.Stat.STRENGTH: points / 2,
				}
			)
		)

	_vitals.refill()
	inventory.add_item(&"espada_longa", 1)
	inventory.equip(&"espada_longa")

	if has_prize_gear:
		for item in BossCatalog.rewards_of(boss_id):
			inventory.add_item(item, 1)
			inventory.equip(item)

	_vitals.refill()


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(BOSS_ARGUMENT):
			boss_id = StringName(argument.trim_prefix(BOSS_ARGUMENT))

		if argument.begins_with(TACTIC_ARGUMENT):
			tactic = TACTIC_BY_NAME[argument.trim_prefix(TACTIC_ARGUMENT)]

		if argument.begins_with(SEED_ARGUMENT):
			fight_seed = int(argument.trim_prefix(SEED_ARGUMENT))

		if argument.begins_with(LEVEL_ARGUMENT):
			level = int(argument.trim_prefix(LEVEL_ARGUMENT))

		if argument == GEAR_ARGUMENT:
			has_prize_gear = true

		if argument == IN_PLACE_ARGUMENT:
			_raise_place()


## Monta o lugar do chefe em volta, com o meio da arena no zero da cena.
func _raise_place() -> void:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))
	var dungeon: Dungeon = Dungeon.make(
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == boss_id)]
	)

	arena_radius = dungeon.arena_radius
	add_child(dungeon)
	dungeon.position = Vector3.ZERO
	dungeon.position = -dungeon.arena_center()
	_player.position = Vector3(0.0, 0.1, 2.0 - arena_radius)
	_player.rotation.y = PI
	$Ground.hide()


func _on_hurt(damage: float, _from_point: Vector3) -> void:
	_report["hits"] += 1
	_report["health_lost"] += damage
	_count_in("from", _source_of_the_blow())


func _count(what: String) -> void:
	_report[what] = _report.get(what, 0) + 1


func _on_phase_changed(_phase: int) -> void:
	_report["second_phase_at"] = snappedf(_fight_seconds, 0.1)


func _on_move_started(move: StringName) -> void:
	_count_in("moves", move)


func _count_in(table: String, what: StringName) -> void:
	_report[table][what] = _report[table].get(what, 0) + 1


func _source_of_the_blow() -> StringName:
	var is_from_boss: bool = _combat._last_striker is Boss

	return _fight.boss._last_move if is_from_boss else &"guards"


func _finish(is_won: bool) -> void:
	_report["won"] = is_won
	_report["seconds"] = snappedf(_fight_seconds, 0.1)
	_report["boss_left"] = snappedf(_fight.boss.vitals.share(Vitals.Pool.HEALTH), 0.01)
	_report["lost_share"] = snappedf(_report["health_lost"] / _report["hero_health"], 0.01)

	for action in HELD_ACTIONS:
		Input.action_release(action)

	finished.emit(_report)

	if not is_standalone:
		return

	print(DATA_PREFIX, JSON.stringify(_report))
	await get_tree().create_timer(END_HOLD_SECONDS).timeout
	get_tree().quit()
