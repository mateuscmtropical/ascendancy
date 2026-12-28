extends Node3D
## As quatro classes de armadura viva acordando e atacando o herói na praça das armas da fortaleza,
## para gravar (Movie Maker, --fixed-fps 24; só esse trecho da masmorra, com a penumbra de dentro):
## cada uma é estátua, acende de perto e luta de verdade (Creature);
## no fim, as quatro juntas. O herói não morre nem revida. Cada tomada imprime "CUES nome
## primeiro_quadro último_quadro", para cortar o carregamento fora. [--takes=nome,...] só essas.

const YARD_REGION: String = "B"
const READY_SECONDS: float = 1.5
## O trecho sem cavaletes nem barris da praça, com a parede das tochas ao fundo; a luta corre para o
## lado +x da planta (TURN) e a câmera fica do lado aberto.
const HERO_AT: Vector3 = Vector3(113.0, 25.6, 57.5)
const TURN: float = PI * 0.5
## A que distância à frente do herói cada uma espera e por quanto tempo luta.
const TAKES: Dictionary[String, Vector2] = {
	"warrior": Vector2(4.6, 6.5),
	"assassin": Vector2(5.5, 8.0),
	"archer": Vector2(7.0, 6.0),
	"mage": Vector2(7.0, 6.5),
}
const ALL: String = "all"
const APART: float = 1.6
const PEN: Rect2 = Rect2(-1.8, -2.4, 5.0, 10.4)
const ASLEEP_SECONDS: float = 0.9
const WAKING_SECONDS: float = 1.7
## A câmera do rosto, no espaço da armadura (a do guerreiro vai do lado da espada: do outro o
## escudo o tapa), e a da luta, de lado, medida do meio entre ela e o herói.
const FACE_FROM: Vector3 = Vector3(0.8, 1.6, 1.85)
const FACE_AT: Vector3 = Vector3(0.0, 1.36, 0.0)
const FIGHT_FROM: Vector3 = Vector3(4.7, 0.7, -0.9)
const FAR_FIGHT_FROM: Vector3 = Vector3(5.3, 0.9, -0.3)
const CAMERA_EASE: float = 3.2

var _arguments: Dictionary[String, String] = {}
var _keep: DungeonKeep = DungeonKeep.make(YARD_REGION)
var _awake: Array[Creature] = []
var _eye: Vector3
var _from: Vector3
var _look: Vector3

@onready var _player: PlayerController = $Player
@onready var _lens: Camera3D = $Lens


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	add_child(_keep)
	LivingArmorModel.prepare_role_shells()
	ArmorSoul.warm(_player)
	($Player/Vitals as Vitals).god_mode = true
	_player.is_input_enabled = false
	_player.global_position = _on_plan(Vector3.ZERO)
	($Player/CharacterModel as Node3D).global_rotation.y = TURN

	for layer: CanvasLayer in find_children("*", "CanvasLayer", true, false):
		# Só escondida, a borda vermelha do dano voltava a aparecer a cada golpe.
		layer.visible = false
		layer.offset = Vector2.ONE * 9999.0

	_lens.make_current()
	_run.call_deferred()


func _run() -> void:
	var chosen: PackedStringArray = _arguments.get("--takes", "").split(",", false)

	await get_tree().create_timer(READY_SECONDS).timeout

	for take in TAKES:
		if chosen.is_empty() or take in chosen:
			await _film(take, [take])

	if chosen.is_empty() or ALL in chosen:
		await _film(ALL, TAKES.keys())

	get_tree().quit()


func _film(take: String, roles: Array) -> void:
	var first: int
	var is_crowd: bool = roles.size() > 1

	_player.global_position = _on_plan(Vector3.ZERO)

	for index in roles.size():
		var aside: float = (index - (roles.size() - 1) * 0.5) * APART

		_awake.append(_station(roles[index], Vector3(aside + 0.3, 0.0, 5.0 if is_crowd else 0.0)))

	if is_crowd:
		_aim(_on_plan(Vector3(0.8, 1.6, 0.4)), _on_plan(Vector3(0.3, 1.05, 5.0)))
	else:
		var from: Vector3 = FACE_FROM * Vector3(-1.0 if take == "warrior" else 1.0, 1.0, 1.0)

		_aim(_awake[0].to_global(from), _awake[0].to_global(FACE_AT))

	_settle_lens()
	await get_tree().create_timer(0.4).timeout
	first = Engine.get_process_frames()
	await get_tree().create_timer(ASLEEP_SECONDS).timeout

	for creature in _awake:
		creature.alert()

		if is_crowd:
			await get_tree().create_timer(0.35).timeout

	await get_tree().create_timer(WAKING_SECONDS).timeout

	for creature in _awake:
		creature.group = _awake.duplicate()
		creature.set_physics_process(true)

	_from = FAR_FIGHT_FROM if is_crowd or TAKES[take].x > 6.0 else FIGHT_FROM
	set_meta(&"fight", true)
	await get_tree().create_timer(8.0 if is_crowd else TAKES[take].y).timeout
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])
	remove_meta(&"fight")
	_awake.map(func(creature: Creature) -> void: creature.queue_free())
	_awake.clear()
	await get_tree().create_timer(0.3).timeout


## Uma armadura de verdade, dormindo de pé, de frente para o herói.
func _station(role: String, aside: Vector3) -> Creature:
	var creature: Creature = Creature.new()
	var corner: Vector3 = _on_plan(Vector3(PEN.position.x, 0.0, PEN.position.y))
	var other: Vector3 = _on_plan(Vector3(PEN.end.x, 0.0, PEN.end.y))
	var spot: Vector3 = aside if aside.z > 0.0 else Vector3(0.0, 0.0, TAKES[role].x)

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

	if not has_meta(&"fight") or alive.is_empty():
		return

	_look = _player.global_position

	for creature: Creature in alive:
		_look += (creature.global_position - _player.global_position) * 0.55 / alive.size()

	_look += Vector3.UP * 1.05
	wanted = Transform3D(Basis.IDENTITY, _look + _from.rotated(Vector3.UP, TURN)).looking_at(_look)
	_lens.global_transform = _lens.global_transform.interpolate_with(wanted, share)
