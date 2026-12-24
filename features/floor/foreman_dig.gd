class_name ForemanDig
extends Node3D
## O X do mapa do Capataz (mini_south): ele cavava a serra atrás de lascas da Corrente, e a maior
## achou do lado de fora, no pé do morro. Vencido, o X aparece no mapa do mundo; quem já tinha
## passado por ali podia cavar sem mapa nenhum. Três enxadadas na tecla de interagir trazem o baú
## para cima. Referências: os mapas do tesouro de Red Dead Redemption 2 e as lascas brilhantes de
## Breath of the Wild. Lugar e números do Claude.

const BOSS: StringName = &"mini_south"
const SECTION: String = "digs"
const PROMPT: String = "Dig"
const REACH: float = 2.2
const DIGS: int = 3
const DIG_SECONDS: float = 0.45
## Quanto o baú está enterrado.
const BURIED: float = 1.05
const LOOT: Dictionary[StringName, int] = {&"chain_iron": 4, &"health_potion": 2}
const COINS: int = 160
const MINE_KIT: String = "res://art/dungeons/mine_kit.glb"
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
const DIG_SOUND: AudioStream = preload("res://art/audio/knight/knight_slam.tres")
## [peça do kit da mina, lugar, giro em y e inclinação em z (graus)]
const PIECES: Array[Array] = [
	["chain_sliver", Vector3(-1.9, -0.12, -1.9), 35.0, 0.0],
	["lantern_pole", Vector3(1.9, 0.0, -1.5), 200.0, 5.0],
	["picks", Vector3(-1.7, 0.0, 1.5), 120.0, 0.0],
	["cradle_wreck", Vector3(3.4, 0.0, 1.9), 65.0, 0.0],
]
const LAMP: Vector3 = Vector3(1.9, 2.0, -0.95)
const LAMP_COLOR: Color = Color(1.0, 0.66, 0.3)
## As duas tábuas do X, pintadas de vermelho, em cima da terra mexida.
const BOARD: Vector3 = Vector3(1.7, 0.06, 0.2)
const PAINT: Color = Color(0.58, 0.15, 0.09)
const EARTH: Color = Color(0.2, 0.14, 0.09)

var chest: DungeonChest
var spade: DungeonSwitch = DungeonSwitch.make(PROMPT, REACH, 1.2)
var digs_left: int = DIGS

var _cross: Node3D = Node3D.new()
var _mound: MeshInstance3D = MeshInstance3D.new()
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _motion: Tween


func _init() -> void:
	var kit: DungeonKit = DungeonKit.of(MINE_KIT)

	name = "ForemanDig"
	position = ForemanSpot.SPOT

	for piece in PIECES:
		_stand(kit, piece)

	_light_lamp()
	_lay_cross()
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = LOOT
	chest.coins = COINS
	chest.opened.connect(_on_opened, CONNECT_DEFERRED)
	# Restaurar o mundo passa por aqui (restore), que o enterra de novo.
	chest.remove_from_group(Destruction.RESTORABLE_GROUP)
	add_child(chest)
	spade.used.connect(dig)
	add_child(spade)
	_voice.stream = DIG_SOUND
	_voice.pitch_scale = 1.5
	_voice.volume_db = -8.0
	_voice.unit_size = 5.0
	_voice.bus = Destruction.SOUND_BUS
	add_child(_voice)
	_bury()

	if was_opened():
		_leave_open()


func _ready() -> void:
	add_to_group(Destruction.RESTORABLE_GROUP)


static func was_opened() -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, String(BOSS), false)


## O mapa dele está com o herói e o baú ainda não foi aberto: o X fica no mapa do mundo.
static func is_marked() -> bool:
	return BossLedger.is_defeated(BOSS) and not was_opened()


## Uma enxadada: a terra baixa, o baú sobe um pouco, e na última ele está inteiro para fora.
func dig() -> void:
	var share: float

	if digs_left <= 0:
		return

	digs_left -= 1
	share = float(digs_left) / DIGS
	_cross.visible = false

	if is_inside_tree():
		_voice.play()
		FallDust.burst(get_parent(), global_position, 0.9)
		_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_motion.set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_motion.tween_property(chest, ^"position:y", -BURIED * share, DIG_SECONDS)
		_motion.tween_property(_mound, ^"scale:y", maxf(share, 0.15), DIG_SECONDS)
		_motion.chain().tween_callback(_ready_for_more)
	else:
		chest.position.y = -BURIED * share
		_ready_for_more()


## "Restaurar mundo": enterrado de novo.
func restore() -> void:
	_keep(false)
	_bury()


## Com a bolsa cheia ele se fecha com o que sobrou, e não conta como aberto.
func _on_opened() -> void:
	if chest._taken.has_all(LOOT.keys()):
		_keep(true)


func _ready_for_more() -> void:
	if digs_left > 0:
		spade.reset()
	else:
		chest.switch.reset()


func _bury() -> void:
	if _motion != null:
		_motion.kill()

	digs_left = DIGS
	chest.restore()
	chest.switch.hush()
	chest.position.y = -BURIED
	_mound.scale = Vector3.ONE
	chest.visible = true
	_cross.visible = true
	spade.reset()


## Já o tinham aberto noutro dia.
func _leave_open() -> void:
	digs_left = 0
	spade.hush()
	chest.visible = false
	chest.position.y = -BURIED * 2.0
	_mound.scale.y = 0.15
	_cross.visible = false


func _stand(kit: DungeonKit, piece: Array) -> void:
	var body: MeshInstance3D = MeshInstance3D.new()
	var solid: StaticBody3D = StaticBody3D.new()

	body.mesh = kit.mesh_of(piece[0])
	body.position = piece[1]
	body.rotation_degrees = Vector3(0.0, piece[2], piece[3])
	DungeonGate.add_solids(solid, kit.shapes_of(piece[0]))
	body.add_child(solid)
	add_child(body)


func _light_lamp() -> void:
	var lamp: OmniLight3D = OmniLight3D.new()

	lamp.position = LAMP
	lamp.light_color = LAMP_COLOR
	lamp.light_energy = 1.6
	lamp.omni_range = 8.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 90.0
	add_child(lamp)


func _lay_cross() -> void:
	var earth: CylinderMesh = CylinderMesh.new()

	earth.top_radius = 0.55
	earth.bottom_radius = 1.35
	earth.height = 0.32
	earth.radial_segments = 20
	earth.material = _matte(EARTH)
	_mound.mesh = earth
	add_child(_mound)

	for turn: float in [42.0, -47.0]:
		var board: MeshInstance3D = MeshInstance3D.new()
		var plank: BoxMesh = BoxMesh.new()

		plank.size = BOARD
		plank.material = _matte(PAINT)
		board.mesh = plank
		board.position.y = 0.2 + (0.05 if turn > 0.0 else 0.0)
		board.rotation_degrees.y = turn
		_cross.add_child(board)

	add_child(_cross)


func _matte(color: Color) -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()

	look.albedo_color = color
	look.roughness = 1.0

	return look


func _keep(is_opened: bool) -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, String(BOSS), is_opened)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the dig to %s" % BossLedger.path)
