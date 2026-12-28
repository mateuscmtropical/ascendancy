class_name OathVow
extends Node3D
## O segredo da estrada dos túmulos: treze túmulos abertos por dentro e um que nunca foi usado. Três
## fogos de vigia apagados estão fora da estrada; com os três acesos, a tampa do último corre para o
## lado e o que ele guarda fica à mão. Quem jurou com Aldric prometeu os fogos a quem deitasse ali.
## Referência: os fogos que abrem portas nos santuários de Breath of the Wild. Números do Claude.

signal opened

const FIRE: String = "oath_fire"
const BOX: String = "oath_tomb_box"
const LID: String = "oath_tomb_lid"
const LIGHT_IT: String = "Light the watch-fire"
const FIRE_REACH: float = 1.9
## Onde nasce a labareda na peça, a altura dela e o alcance da luz.
const FLAME: Dictionary[String, Array] = {FIRE: [Vector3(0.0, 1.72, 0.0), 1.5, 19.0]}
const LID_HEIGHT: float = 0.92
const LID_SLIDE: Vector3 = Vector3(0.98, -0.02, 0.15)
const SLIDE_SECONDS: float = 3.4
const CHEST_FLOOR: float = 0.2
const CHEST_SIZE: float = 0.8
const LOOT: Dictionary[StringName, int] = {&"luvas_couro~5~14": 1, &"mana_crystal": 5}
const COINS: int = 320
const IGNITE: AudioStream = preload("res://art/audio/debris_wood.tres")
const GRIND: AudioStream = preload("res://art/audio/break_stone.tres")

var fires: Array[DungeonSwitch] = []
var chest: DungeonChest

var _flames: Dictionary[DungeonSwitch, DungeonFlames] = {}
var _lid: MeshInstance3D = MeshInstance3D.new()
var _motion: Tween


## tomb: onde fica o túmulo; spots: os três fogos. No espaço de quem recebe este nó.
static func make(kit: DungeonKit, tomb: Transform3D, spots: Array) -> OathVow:
	var vow: OathVow = OathVow.new()

	vow.name = "OathVow"
	vow._lay_tomb(kit, tomb)
	spots.map(vow._stand_fire.bind(kit))
	vow.add_to_group(Destruction.RESTORABLE_GROUP)

	return vow


func _ready() -> void:
	chest.switch.hush()


func lit() -> int:
	return _flames.size()


func is_open() -> bool:
	return lit() == fires.size()


func restore() -> void:
	if _motion != null:
		_motion.kill()

	for fire in fires:
		if _flames.has(fire):
			_flames[fire].queue_free()

		fire.reset()

	_flames.clear()
	_lid.position = Vector3.UP * LID_HEIGHT
	_lid.rotation = Vector3.ZERO
	chest.switch.hush.call_deferred()


func _lay_tomb(kit: DungeonKit, where: Transform3D) -> void:
	var tomb: StaticBody3D = StaticBody3D.new()
	var box: MeshInstance3D = MeshInstance3D.new()

	tomb.name = "Tomb"
	tomb.transform = where
	box.mesh = DungeonKeep.chilled(kit.mesh_of(BOX))
	_lid.mesh = DungeonKeep.chilled(kit.mesh_of(LID))
	_lid.position.y = LID_HEIGHT
	DungeonGate.add_solids(tomb, kit.shapes_of(BOX))
	chest = DungeonChest.make(kit)
	chest.loot = LOOT
	chest.coins = COINS
	chest.position.y = CHEST_FLOOR
	chest.rotation.y = PI * 0.5
	chest.scale = Vector3.ONE * CHEST_SIZE

	for part: Node3D in [box, _lid, chest]:
		tomb.add_child(part)

	add_child(tomb)


func _stand_fire(spot: Vector3, kit: DungeonKit) -> void:
	var fire: DungeonSwitch = DungeonSwitch.make(LIGHT_IT, FIRE_REACH, 2.3)
	var look: MeshInstance3D = MeshInstance3D.new()
	var solid: StaticBody3D = StaticBody3D.new()

	look.mesh = DungeonKeep.chilled(kit.mesh_of(FIRE))
	DungeonGate.add_solids(solid, kit.shapes_of(FIRE))
	fire.name = "WatchFire"
	fire.position = spot
	fire.add_child(look)
	fire.add_child(solid)
	fire.used.connect(_kindle.bind(fire))
	add_child(fire)
	fires.append(fire)


func _kindle(fire: DungeonSwitch) -> void:
	_flames[fire] = DungeonFlames.make([[FIRE, Vector3.ZERO, 0.0]], FLAME)
	fire.add_child(_flames[fire])
	Destruction.play_sound_at(IGNITE, fire.global_position, 300.0, self).pitch_scale = 0.7

	if is_open():
		_slide_lid()


func _slide_lid() -> void:
	Destruction.play_sound_at(GRIND, _lid.global_position, 900.0, self).pitch_scale = 0.5
	_motion = create_tween()
	(
		_motion
		. tween_property(_lid, "position", Vector3.UP * LID_HEIGHT + LID_SLIDE, SLIDE_SECONDS)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN_OUT)
	)
	_motion.parallel().tween_property(_lid, "rotation:z", -0.5, SLIDE_SECONDS).set_ease(
		Tween.EASE_IN
	)
	_motion.tween_callback(_offer)


func _offer() -> void:
	# O que já saiu dele noutra sessão continua fora.
	if chest.taken().is_empty():
		chest.switch.reset()

	opened.emit()
