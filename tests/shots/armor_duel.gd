class_name ArmorDuel
extends Node3D
## Duelo do herói de verdade com uma armadura viva, num chão plano, para medir a luta dela (itens
## 33, 35 e 38 do dono, 01/01): em que momento dela entra cada golpe, quantos ela leva até cair e
## quantos devolve. Um piloto joga pelo herói com uma das táticas de Tactic; no fim o placar sai
## numa linha em JSON (DATA_PREFIX). Argumentos depois de --:
## --tactic=<nome de TACTIC_BY_NAME>, --role=<classe de ArmorTactics>, --grade=<ArmorRank.Grade>,
## --level=N, --strength=N (Força), --weapon=<item>, --seed=N (outra luta com os mesmos números).
## Rode com --fixed-fps 60: o passo fixo e a semente dão o mesmo placar em toda corrida. O teste
## (tests/unit/test_armor_duel.gd) roda esta cena num processo à parte; grava com --write-movie.

## MASH: corta sem parar e nunca esquiva. GREEDY: esquiva do acerto que vem e corta em qualquer
## brecha, no meio da cadeia também. PATIENT: esquiva e só corta com ela aberta. FRONT e BACK: ela
## fica parada, de frente ou de costas, e o herói só conta os golpes.
enum Tactic { MASH, GREEDY, PATIENT, FRONT, BACK }
## Em que momento dela o golpe entrou.
enum Phase { CHAIN, OPEN, SHIELD, BROKEN }

const DATA_PREFIX: String = "DUELO_DATA "
const TACTIC_BY_NAME: Dictionary[String, Tactic] = {
	"mash": Tactic.MASH,
	"greedy": Tactic.GREEDY,
	"patient": Tactic.PATIENT,
	"front": Tactic.FRONT,
	"back": Tactic.BACK,
}
const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH
const SLASH: StringName = &"attack_punch"
const HELD: Array[StringName] = [&"move_forward", &"sprint", SLASH]
const SETTLE_SECONDS: float = 0.4
const MAX_SECONDS: float = 60.0
const START_DISTANCE: float = 4.5
## De até onde o piloto corta, de onde foge do acerto que vem e onde espera a abertura.
const CUT_REACH: float = 2.3
const THREAT_REACH: float = 4.6
const WAIT_REACH: float = 3.4
const SPRINT_FROM: float = 5.0
const FACING_COSINE: float = 0.85
const PRESS_EVERY: float = 0.1
## Quanto antes do acerto ele rola, sorteado a cada vez, e o descanso entre duas roladas.
const REACTION: Vector2 = Vector2(0.1, 0.22)
const DASH_EVERY: float = 0.3
const DASH_LEAN: float = 0.2
## O piloto não cai nem cansa: a conta é dos golpes que levou.
const HEALS: float = 5.0
const BREATHES: float = 2.0

var _arguments: Dictionary[String, String] = {}
var _tactic: Tactic = Tactic.MASH
var _armor: Creature
var _seconds: float = 0.0
var _press_wait: float = 0.0
var _dash_wait: float = 0.0
var _reaction: float = REACTION.y
var _side: float = 1.0
var _life: float = 0.0
var _blows: Dictionary[Phase, int] = {}
var _damage: Dictionary[Phase, float] = {}
var _hurts: int = 0
var _hurt_damage: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _player: PlayerController = $Player
@onready var _model: Node3D = $Player/CharacterModel
@onready var _vitals: Vitals = $Player/Vitals
@onready var _combat: PlayerCombat = $Player/PlayerCombat
@onready var _dodge: PlayerDodge = $Player/PlayerDodge
@onready var _camera_yaw: Node3D = $Player/CameraYaw


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)

	_tactic = TACTIC_BY_NAME[_arguments.get("tactic", "mash")]
	_random.seed = _seed()
	_player.make_camera_current()
	_arm_hero()
	_combat.hurt.connect(_on_hero_hurt)
	set_physics_process(false)
	await get_tree().create_timer(SETTLE_SECONDS).timeout
	_raise_armor()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_seconds += delta
	_press_wait = maxf(_press_wait - delta, 0.0)
	_dash_wait = maxf(_dash_wait - delta, 0.0)
	_vitals.restore(HEALTH, HEALS)
	_vitals.restore(Vitals.Pool.STAMINA, BREATHES)

	if not is_instance_valid(_armor) or _armor.vitals.is_dead() or _seconds > MAX_SECONDS:
		_finish()

		return

	_fight(_armor.global_position - _player.global_position)


func _seed() -> int:
	return int(_arguments.get("seed", "1"))


func _arm_hero() -> void:
	var bag: Inventory = _player.get_node(^"Inventory")
	var weapon: StringName = StringName(_arguments.get("weapon", "espada_longa"))

	_combat.set_level(int(_arguments.get("level", "7")))
	_combat.attributes.set_level(
		HeroAttributes.Stat.STRENGTH, int(_arguments.get("strength", "16")), _vitals
	)
	bag.add_item(weapon, 1)
	bag.equip(weapon)
	_vitals.refill()
	(_player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)


func _raise_armor() -> void:
	var grade: ArmorRank.Grade = (
		int(_arguments.get("grade", str(ArmorRank.Grade.SWORN))) as ArmorRank.Grade
	)

	_armor = Creature.new()
	_armor.species = Creature.Species.LIVING_ARMOR
	_armor.tactics = ArmorTactics.of_role(_arguments.get("role", ArmorTactics.WARRIOR))
	_armor.tactics.rank = ArmorRank.of(grade)
	_armor.is_archer = _armor.tactics.role == ArmorTactics.ARCHER
	_armor.prey = _player
	_armor.ground = func(_x: float, _z: float) -> float: return 0.0
	_armor.position = Vector3(0.0, 0.0, -START_DISTANCE)
	_armor.group = [_armor]
	_armor.seed_random(_seed())
	add_child(_armor)
	_life = _armor.vitals.value(HEALTH)
	_armor.vitals.changed.connect(_on_armor_hurt)
	_armor.alert()

	if _tactic in [Tactic.FRONT, Tactic.BACK]:
		_armor.set_physics_process(false)
		_armor.rotation.y = PI if _tactic == Tactic.BACK else 0.0


func _fight(to_armor: Vector3) -> void:
	var away: float = Vector2(to_armor.x, to_armor.z).length()
	var is_facing: bool = _is_facing(to_armor)

	_camera_yaw.global_rotation.y = atan2(-to_armor.x, -to_armor.z)

	if _tactic in [Tactic.GREEDY, Tactic.PATIENT] and _rolls_away(to_armor, away):
		return

	if _tactic == Tactic.PATIENT and away < WAIT_REACH and _phase() in [Phase.CHAIN, Phase.SHIELD]:
		_hold(&"move_forward", false)

		return

	_hold(&"move_forward", away > CUT_REACH * 0.85 or not is_facing)
	_hold(&"sprint", away > SPRINT_FROM)

	if away <= CUT_REACH and is_facing and _press_wait <= 0.0:
		_press_wait = PRESS_EVERY
		_press(SLASH, true)
		_press(SLASH, false)


## Sai de lado do acerto que está para chegar.
func _rolls_away(to_armor: Vector3, away: float) -> bool:
	var artist: CreatureArtist = _armor._artist
	var flat: Vector3 = to_armor.slide(Vector3.UP).normalized()

	if (
		not artist.is_striking()
		or artist.seconds_to_strike() > _reaction
		or away > THREAT_REACH
		or _dodge.is_rolling()
		or _dash_wait > 0.0
	):
		return false

	_side = -_side
	_dash_wait = DASH_EVERY
	_reaction = _random.randf_range(REACTION.x, REACTION.y)
	_hold(&"move_forward", false)
	_dodge._queue((Vector3.UP.cross(flat) * _side + flat * DASH_LEAN).normalized())

	return true


func _phase() -> Phase:
	if _armor._artist.holds_turn():
		return Phase.CHAIN

	if _armor.is_stunned():
		return Phase.BROKEN

	return Phase.SHIELD if _armor.tactics.guard.is_raised() else Phase.OPEN


func _is_facing(way: Vector3) -> bool:
	var ahead: Vector3 = _model.global_basis.z

	return (
		Vector2(ahead.x, ahead.z).normalized().dot(Vector2(way.x, way.z).normalized())
		> FACING_COSINE
	)


func _hold(action: StringName, is_held: bool) -> void:
	if is_held:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _press(action: StringName, is_pressed: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_pressed
	Input.parse_input_event(event)


## O momento ainda é o de quando o golpe chegou: ela só reage a ele depois.
func _on_armor_hurt() -> void:
	var left: float = _armor.vitals.value(HEALTH)
	var phase: Phase = _phase()

	if left >= _life:
		return

	_blows[phase] = _blows.get(phase, 0) + 1
	_damage[phase] = _damage.get(phase, 0.0) + _life - left
	_life = left


func _on_hero_hurt(damage: float, _from: Vector3) -> void:
	_hurts += 1
	_hurt_damage += damage


func _finish() -> void:
	var total: float = maxf(_damage.values().reduce(_sum, 0.0), 0.01)
	var score: Dictionary = {
		"won": _seconds <= MAX_SECONDS,
		"seconds": snappedf(_seconds, 0.1),
		"blows": _blows.values().reduce(_sum, 0),
		"hurts": _hurts,
		"hurt_damage": snappedf(_hurt_damage, 0.1),
	}

	for phase: Phase in Phase.values():
		score[Phase.find_key(phase).to_lower()] = snappedf(_damage.get(phase, 0.0) / total, 0.001)

	HELD.map(Input.action_release)
	set_physics_process(false)
	print(DATA_PREFIX, JSON.stringify(score))
	get_tree().quit()


static func _sum(one: Variant, other: Variant) -> Variant:
	return one + other
