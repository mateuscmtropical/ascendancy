class_name LockjawTactics
extends ArmorTactics
## O Lockjaw, o bicho que mora em baú vazio. Fechado é um baú como os outros, com o mesmo aviso de
## abrir; quem espera um pouco vê a tampa respirar e dois olhos na fresta. Quem abre leva a mordida;
## quem bate primeiro, ou de longe, o pega dormindo: o golpe dói mais e ele cambaleia. Se o herói
## foge, volta ao lugar e se fecha de novo, inteiro. Referências: os baús que mordem de Dark Souls
## e de Dragon Quest, o caranguejo-eremita que troca de casca. Números do Claude.

const ROLE: String = "lockjaw"
const SIGHT: float = 14.0
## O golpe em quem dorme, e o de quem bate na tampa fechada no meio da luta.
const ASLEEP_WOUND: float = 2.5
const SHUT_WOUND: float = 0.25
const SHAKEN_SECONDS: float = 1.7
const PROMPT_HEIGHT: float = 1.3
const KIT: String = DungeonKit.CASTLE

var is_asleep: bool = true

var _switch: DungeonSwitch
var _shell: StaticBody3D
var _creature: WeakRef
var _in_keep: bool = false
var _walked: float = 0.0


func _init() -> void:
	role = ROLE
	is_silent = true


func hunt_of(creature: Creature, usual: Callable) -> Callable:
	_creature = weakref(creature)
	_in_keep = KeepSounds.serves(creature)
	if _in_keep:
		creature.died.connect(_fall, CONNECT_ONE_SHOT)
	creature.ready.connect(_shut_up, CONNECT_ONE_SHOT)
	creature.vitals.changed.connect(_feel)

	return usual


func tread(moved: Vector3) -> void:
	if not _in_keep:
		return
	var travel := Vector2(moved.x, moved.z).length()
	_walked += travel if travel < LockjawModel.RESET_STEP_GAP else 0.0
	if _walked >= 0.64:
		_walked = 0.0
		var creature: Creature = _creature.get_ref()
		BlowSounds.play(
			creature.get_parent(), KeepSounds.bank("jaw_step"), creature.global_position, -8.0
		)


func _fall(creature: Creature) -> void:
	BlowSounds.play(creature.get_parent(), KeepSounds.bank("jaw_fall"), creature.global_position)


func sight(_species: Creature.Species) -> float:
	return SIGHT


func has_shield() -> bool:
	return false


func wound_scale() -> float:
	if is_asleep:
		return ASLEEP_WOUND

	return SHUT_WOUND if is_shut() else 1.0


## No meio de um golpe de tampa fechada.
func is_shut() -> bool:
	var creature: Creature = _creature.get_ref() if _creature != null else null

	return (
		creature != null
		and creature._artist != null
		and creature._artist._move.has("shut")
		and creature._artist._clock < creature._artist._move["shut"]
	)


## Um baú: parado, sólido, sem barra nem mira, com o aviso de abrir.
func _shut_up() -> void:
	var creature: Creature = _creature.get_ref()

	if not is_asleep and _in_keep:
		BlowSounds.play(
			creature.get_parent(), KeepSounds.bank("jaw_attack"), creature.global_position
		)
	is_asleep = true
	creature.set_physics_process(false)
	creature._body.remove_from_group(TargetLock.GROUP)
	creature._body._crystal.visible = false
	creature._body._bar.visible = false
	_shell = StaticBody3D.new()
	DungeonGate.add_solids(_shell, DungeonKit.of(KIT).shapes_of("chest"))
	_switch = DungeonSwitch.make(DungeonChest.PROMPT, DungeonChest.REACH, PROMPT_HEIGHT)
	_switch.used.connect(_bite)
	creature.add_child(_shell)
	creature.add_child(_switch)


## A vida mudou: dormindo, foi um golpe; de volta à casa e inteiro, é hora de fechar.
func _feel() -> void:
	var creature: Creature = _creature.get_ref()

	if creature == null or not creature.is_node_ready():
		return

	if is_asleep and creature.vitals.share(Vitals.Pool.HEALTH) < 1.0:
		_wake(creature)
		creature._stun = SHAKEN_SECONDS
	elif not is_asleep and creature.mood() == Creature.Mood.WANDER:
		_shut_up()


## O herói abriu a tampa.
func _bite() -> void:
	var creature: Creature = _creature.get_ref()

	_wake(creature)

	if creature.prey != null:
		creature.alert()
		creature._artist._begin(&"gulp")


func _wake(creature: Creature) -> void:
	if _in_keep:
		BlowSounds.play(
			creature.get_parent(), KeepSounds.bank("jaw_rise"), creature.global_position
		)
	is_asleep = false
	# A casca só sai da árvore no fim do quadro: até lá ela seguraria o próprio bicho.
	_shell.collision_layer = 0
	_shell.queue_free()
	_switch.queue_free()
	creature._body.add_to_group(TargetLock.GROUP)
	creature._body._crystal.visible = true
	creature.set_physics_process(not creature.vitals.is_dead())
	FallDust.burst(creature.get_parent(), creature.global_position, 0.7)
