extends Node3D
## As quatro classes de armadura viva na praça das armas da fortaleza, para gravar (Movie Maker,
## --fixed-fps 30; só esse trecho da masmorra, com a penumbra de dentro), no mínimo de quadros: as
## quatro acordam uma a uma ("wake") e depois cada classe dá o golpe dela no herói, em lutas de
## verdade (Creature). O herói não morre nem revida. Cada tomada imprime "CUES nome primeiro_quadro
## último_quadro", para cortar o carregamento fora. [--takes=nome,...] só essas.

const YARD_REGION: String = "B"
const READY_SECONDS: float = 1.0
## O trecho sem cavaletes nem barris da praça, com a parede das tochas ao fundo; a luta corre para o
## lado +x da planta (TURN) e a câmera fica do lado aberto.
const HERO_AT: Vector3 = Vector3(113.0, 25.6, 57.5)
const TURN: float = PI * 0.5
const WAKE: String = "wake"
## A que distância do herói cada uma começa e por quantos segundos se filma.
const STRIKES: Dictionary[String, Vector2] = {
	"warrior": Vector2(3.6, 2.4),
	"assassin": Vector2(3.4, 2.3),
	"archer": Vector2(5.0, 1.9),
	"mage": Vector2(5.4, 3.1),
}
const APART: float = 1.6
const PEN: Rect2 = Rect2(-1.8, -2.4, 5.0, 10.4)
const ASLEEP_SECONDS: float = 0.6
const NEXT_WAKES_SECONDS: float = 0.35
const WAKING_SECONDS: float = 1.2
## Do despertar ao primeiro quadro do golpe: o clarão já baixou.
const LIT_SECONDS: float = 0.5
## A câmera da luta, de lado, e o quanto ela olha para a armadura (1) ou para o herói (0): os dois
## sempre no quadro, para se ver o golpe sair e o que ele abre no herói.
const NEAR_FROM: Vector3 = Vector3(3.0, 0.4, -0.5)
const FAR_FROM: Vector3 = Vector3(3.6, 0.4, -0.5)
const NEAR_SHARE: float = 0.45
const FAR_SHARE: float = 0.5
## A câmera recua até os dois caberem, com esta sobra (m); quanto cabe por metro de distância.
const SPARE: float = 2.5
const WIDE_PER_METRE: float = 1.75
const CAMERA_EASE: float = 4.0

var _arguments: Dictionary[String, String] = {}
var _awake: Array[Creature] = []
var _eye: Vector3
var _from: Vector3
var _share: float = NEAR_SHARE
var _is_fight: bool = false
var _look: Vector3

@onready var _player: PlayerController = $Player
@onready var _lens: Camera3D = $Lens


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	add_child(_bare_floor() if _arguments.has("--bare") else DungeonKeep.make(YARD_REGION))
	LivingArmorModel.prepare_role_shells()
	ArmorSoul.warm(_player)
	ArmorStrikes.warm(_player)
	($Player/Vitals as Vitals).god_mode = true
	_player.is_input_enabled = false
	_player.global_position = _on_plan(Vector3.ZERO)
	($Player/CharacterModel as Node3D).global_rotation.y = TURN

	for layer: CanvasLayer in find_children("*", "CanvasLayer", true, false):
		# Só escondida, a borda vermelha do dano voltava a aparecer a cada golpe.
		layer.visible = false
		layer.offset = Vector2.ONE * 9999.0

	# Ele torna translúcido quem fica entre a câmera do jogo e o herói; aqui a câmera é outra.
	for clearer: Node in _player.find_children("*", "SightClearer", true, false):
		clearer.process_mode = Node.PROCESS_MODE_DISABLED

	_lens.make_current()
	_run.call_deferred()


## --bare: um piso liso no lugar da praça, para ensaiar a câmera e a luta depressa.
func _bare_floor() -> StaticBody3D:
	var stage: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var ground: MeshInstance3D = MeshInstance3D.new()
	var slab: PlaneMesh = PlaneMesh.new()

	shape.shape = WorldBoundaryShape3D.new()
	slab.size = Vector2.ONE * 60.0
	ground.mesh = slab
	stage.position = HERO_AT
	stage.add_child(shape)
	stage.add_child(ground)

	return stage


func _run() -> void:
	var chosen: PackedStringArray = _arguments.get("--takes", "").split(",", false)

	await get_tree().create_timer(READY_SECONDS).timeout

	if chosen.is_empty() or WAKE in chosen:
		await _film_waking()

	for role in STRIKES:
		if chosen.is_empty() or role in chosen:
			await _film_strike(role)

	get_tree().quit()


func _film_waking() -> void:
	var first: int

	for index in STRIKES.size():
		var aside: float = (index - (STRIKES.size() - 1) * 0.5) * APART + 0.3

		_awake.append(_station(STRIKES.keys()[index], Vector3(aside, 0.0, 5.0)))

	_aim(_on_plan(Vector3(0.8, 1.6, 0.4)), _on_plan(Vector3(0.3, 1.05, 5.0)))
	_settle_lens()
	await get_tree().create_timer(0.4).timeout
	first = Engine.get_process_frames()
	await get_tree().create_timer(ASLEEP_SECONDS).timeout

	for creature in _awake:
		creature.alert()
		await get_tree().create_timer(NEXT_WAKES_SECONDS).timeout

	await get_tree().create_timer(WAKING_SECONDS).timeout
	await _cut(WAKE, first)


func _film_strike(role: String) -> void:
	var is_far: bool = STRIKES[role].x > 4.0
	var creature: Creature = _station(role, Vector3(0.0, 0.0, STRIKES[role].x))
	var first: int

	# De costas para a assassina, ele leva a facada em vez de ser rondado por ela.
	($Player/CharacterModel as Node3D).global_rotation.y = (
		TURN + (PI if role == ArmorTactics.ASSASSIN else 0.0)
	)
	_awake.append(creature)
	_from = FAR_FROM if is_far else NEAR_FROM
	_share = FAR_SHARE if is_far else NEAR_SHARE
	creature.alert()
	_aim_at_fight()
	_settle_lens()
	await get_tree().create_timer(LIT_SECONDS).timeout
	creature.set_physics_process(true)
	_is_fight = true
	first = Engine.get_process_frames()
	await get_tree().create_timer(STRIKES[role].y).timeout
	await _cut(role, first)


func _cut(take: String, first: int) -> void:
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])
	_is_fight = false
	_awake.map(func(creature: Creature) -> void: creature.queue_free())
	_awake.clear()
	get_tree().call_group(CreatureArrow.IN_BODY_GROUP, &"queue_free")
	_player.global_position = _on_plan(Vector3.ZERO)
	await get_tree().create_timer(0.2).timeout


## Uma armadura de verdade, dormindo de pé, de frente para o herói.
func _station(role: String, spot: Vector3) -> Creature:
	var creature: Creature = Creature.new()
	var corner: Vector3 = _on_plan(Vector3(PEN.position.x, 0.0, PEN.position.y))
	var other: Vector3 = _on_plan(Vector3(PEN.end.x, 0.0, PEN.end.y))

	creature.species = Creature.Species.LIVING_ARMOR
	creature.tactics = ArmorTactics.of_role(role)
	creature.is_archer = role == ArmorTactics.ARCHER
	creature.prey = _player
	creature.ground = func(_x: float, _z: float) -> float: return _on_plan(Vector3.ZERO).y + 0.02
	creature.pen = Rect2(Vector2(corner.x, corner.z), Vector2.ZERO).expand(
		Vector2(other.x, other.z)
	)
	creature.position = _on_plan(spot)
	creature.rotation.y = TURN + PI
	creature.seed_random(7)
	add_child(creature)
	creature.set_physics_process(false)

	return creature


## Do espaço do herói (+z é a frente dele) para o mundo.
func _on_plan(spot: Vector3) -> Vector3:
	return HERO_AT + spot.rotated(Vector3.UP, TURN)


func _aim(eye: Vector3, look: Vector3) -> void:
	_eye = eye
	_look = look


func _settle_lens() -> void:
	_lens.global_position = _eye
	_lens.look_at(_look)


func _process(delta: float) -> void:
	var share: float = 1.0 - exp(-CAMERA_EASE * delta)
	var alive: Array = _awake.filter(is_instance_valid)
	var wanted: Transform3D

	# Os marcadores de quem é inimigo tapavam o fundo.
	for crystal: Node3D in find_children("*", "KarmaCrystal", true, false):
		crystal.hide()

	if not _is_fight or alive.is_empty():
		return

	_aim_at_fight()
	wanted = Transform3D(Basis.IDENTITY, _eye).looking_at(_look)
	_lens.global_transform = _lens.global_transform.interpolate_with(wanted, share)


func _aim_at_fight() -> void:
	var apart: float = _player.global_position.distance_to(_awake[0].global_position)
	var look: Vector3 = _player.global_position.lerp(_awake[0].global_position, _share)
	var back: float = maxf((apart + SPARE) / WIDE_PER_METRE / _from.length(), 1.0)

	look += Vector3.UP * 1.05
	_aim(look + _from.rotated(Vector3.UP, TURN) * back, look)
