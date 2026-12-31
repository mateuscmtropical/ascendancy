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
## Mais devagar que isto (m/s), parado.
const STILL_SPEED: float = 0.4

@export var boss_id: StringName = &"boss_2"
@export var tactic: Tactic = Tactic.ROLL
@export var fight_seed: int = 1
@export var level: int = 0
@export var has_prize_gear: bool = false
@export var arena_radius: float = 13.0
@export var is_standalone: bool = true

var _seconds: float = 0.0
var _fight_seconds: float = 0.0
var _was_broken: bool = false
var _boss_was: Vector3
var _pilot: BossPilot
var _report: Dictionary = {}

@onready var _player: PlayerController = $Player
@onready var _vitals: Vitals = $Player/Vitals
@onready var _combat: PlayerCombat = $Player/PlayerCombat
@onready var _fight: BossFight = $BossFight


func _ready() -> void:
	if is_standalone:
		DisplayServer.window_set_position(OFFSCREEN_POSITION)
		BossLedger.path = LEDGER_PATH
		DirAccess.remove_absolute(LEDGER_PATH)
		_read_arguments()

	_pilot = BossPilot.new(_player, tactic, fight_seed)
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
	_pilot.press(&"toggle_weapon", true)
	_pilot.press(&"toggle_weapon", false)


func _physics_process(delta: float) -> void:
	_seconds += delta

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
	_pilot.play(_fight.boss, delta)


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
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == boss_id)],
		DungeonCatalog.BY_BOSS[boss_id]["plan"]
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

	_pilot.let_go()

	finished.emit(_report)

	if not is_standalone:
		return

	print(DATA_PREFIX, JSON.stringify(_report))
	await get_tree().create_timer(END_HOLD_SECONDS).timeout
	get_tree().quit()
