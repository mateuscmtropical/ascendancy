class_name BarrowDoor
extends Node3D
## A porta de pedra no casco da Old Barrow, atrás do patamar da cauda: o túmulo que deu o nome a
## ela. Só cede a quem sabe a rima (BarrowRhyme) e só com ela dormindo de verdade: deitada numa
## parada, de noite. A laje afunda, e atrás dela há um baú. Andando, ou de dia, fecha de novo.
## Números do Claude.

const MODELS: String = "res://art/secrets/%s.gltf"
const CHEST_KIT: String = "res://art/dungeons/castle_kit.glb"
## No tronco dela: em cima do casco, de frente para o patamar.
const AT: Vector3 = Vector3(3.6, 13.05, -11.35)
const SLAB_AT: Vector3 = Vector3(0.0, 0.0, 0.1)
const CHEST_AT: Vector3 = Vector3(0.0, 0.0, 0.72)
const SINKS: float = 2.2
const SECONDS: float = 3.4
const KNOCK: String = "Knock on the stone"
const AWAKE: String = "It does not move. She is awake."
const REACH: float = 2.7
const REFUSAL_SECONDS: float = 3.0
const SCRAPE: AudioStream = preload("res://art/audio/hit_stone.tres")
const LOOT: Dictionary[StringName, int] = {&"chain_iron": 4, &"mana_crystal": 3}
const COINS: int = 420

var rhyme: BarrowRhyme
var give: DungeonSwitch = DungeonSwitch.make(KNOCK, REACH, 1.5)
var slab: Node3D
var chest: DungeonChest
var is_open: bool = false
## Dorme de verdade agora? Quem a leva diz (OldBarrow).
var is_asleep: bool = false:
	set = _set_asleep

var _motion: Tween
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


func _init(of_rhyme: BarrowRhyme) -> void:
	name = "BarrowDoor"
	rhyme = of_rhyme
	position = AT
	# A peça olha para z negativo: para a cauda, de onde se vem.
	add_child(BuiltPiece.raise(MODELS, "barrow_door", true, 120.0))
	slab = BuiltPiece.raise(MODELS, "barrow_slab", false, 120.0)
	slab.position = SLAB_AT
	add_child(slab)
	chest = DungeonChest.make(DungeonKit.of(CHEST_KIT))
	chest.loot = LOOT
	chest.coins = COINS
	# Ela anda: o lugar do baú não diz qual ele é.
	chest.key = "old_barrow"
	chest.position = CHEST_AT
	chest.rotation.y = PI
	chest.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(chest)
	give.position = Vector3(0.0, 0.3, -0.7)
	give.used.connect(knock)
	add_child(give)
	_voice.stream = SCRAPE
	_voice.pitch_scale = 0.5
	_voice.max_distance = 50.0
	_voice.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	add_child(_voice)


func knock() -> void:
	if is_open:
		return

	if not (rhyme.is_learnt and is_asleep):
		give.refuse(AWAKE, REFUSAL_SECONDS)

		return

	_slide(true)


func _set_asleep(value: bool) -> void:
	is_asleep = value

	if is_open and not value:
		_slide(false)
		give.reset()


func _slide(opens: bool) -> void:
	var height: float = -SINKS if opens else 0.0

	is_open = opens
	give.is_used = opens
	# Fechado, o baú não ouve a tecla através da laje.
	chest.process_mode = Node.PROCESS_MODE_INHERIT if opens else Node.PROCESS_MODE_DISABLED

	if not is_inside_tree():
		slab.position.y = height

		return

	if _motion != null:
		_motion.kill()

	_voice.play()
	_motion = create_tween()
	_motion.tween_property(slab, "position:y", height, SECONDS).set_trans(Tween.TRANS_SINE)
