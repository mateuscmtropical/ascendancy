class_name ArchesSluice
extends Node3D
## Uma comporta dos Arcos Longos: a tábua presa entre dois pilares baixos, e o volante de ferro que
## a levanta. Aberta uma vez, fica aberta (BossLedger.path). As três da linha são a missão de
## Eastwater (QuestCatalog.Quest.WATER), que conta também as abertas antes de alguém pedir; a do
## forte (FortWater) é de quem derrubou o capitão. Peças:
## tools_src/arches_sluice.py. Números do Claude.

signal opened

const SECTION: String = "sluices"
const PROMPT: String = "Open the sluice"
const CHAINED: String = "Chained shut. %s wears the key"
const CHAINED_SECONDS: float = 3.0
const REACH: float = 2.4
const CREAK: AudioStream = preload("res://art/audio/creatures/mula_chains.tres")
const CREAK_PITCH: float = 0.55
const WHEEL_AT: Vector3 = Vector3(-0.95, 1.62, -1.0)
## Aberta, passa-se por baixo dela de pé.
const RISES: float = 2.3
const OPEN_SECONDS: float = 3.2
const TURNS: float = 2.5

var is_open: bool = false
var wheel: Node3D
var gate: Node3D
var give: DungeonSwitch = DungeonSwitch.make(PROMPT, REACH, 1.5)

var _key: String
## O chefe que guarda a chave dela, e que a tira da missão da água; vazio: sem chave.
var _keeper: StringName
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


## at: o fundo do canal, com x para onde a água corre.
func _init(key: String, at: Transform3D, keeper: StringName = &"") -> void:
	name = "Sluice" + key.to_pascal_case()
	transform = at
	_key = key
	_keeper = keeper
	add_child(BuiltPiece.raise(ArchesSection.MODEL_PATH, "arches_sluice"))
	gate = BuiltPiece.raise(ArchesSection.MODEL_PATH, "arches_sluice_gate")
	wheel = BuiltPiece.raise(ArchesSection.MODEL_PATH, "arches_sluice_wheel")
	wheel.position = WHEEL_AT
	add_child(gate)
	add_child(wheel)
	_voice.stream = CREAK
	_voice.pitch_scale = CREAK_PITCH
	_voice.unit_size = 6.0
	_voice.max_distance = 60.0
	_voice.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	add_child(_voice)
	give.position = Vector3(WHEEL_AT.x, 0.0, WHEEL_AT.z * 0.5)
	give.used.connect(open)
	add_child(give)

	if was_opened(key):
		is_open = true
		give.is_used = true
		gate.position.y = RISES


func _ready() -> void:
	# O caderno das missões entra na cena depois do aqueduto.
	if is_open:
		_tell_the_quest.call_deferred()


static func was_opened(key: String) -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, key, false)


func is_chained() -> bool:
	return _keeper != &"" and not BossLedger.is_defeated(_keeper)


func open() -> void:
	if is_open:
		return

	if is_chained():
		if is_inside_tree():
			give.refuse(
				CHAINED % (BossCatalog.of(_keeper)["name"] as String).get_slice(",", 0),
				CHAINED_SECONDS
			)

		return

	is_open = true
	give.is_used = true
	_keep()
	_tell_the_quest()
	opened.emit()

	if not is_inside_tree():
		gate.position.y = RISES

		return

	_voice.play()
	create_tween().tween_property(gate, "position:y", RISES, OPEN_SECONDS).set_trans(
		Tween.TRANS_SINE
	)
	create_tween().tween_property(wheel, "rotation:z", TURNS * TAU, OPEN_SECONDS).set_trans(
		Tween.TRANS_SINE
	)


func _tell_the_quest() -> void:
	if is_inside_tree() and _keeper == &"":
		get_tree().call_group(QuestLog.GROUP, &"achieve", QuestCatalog.Quest.WATER)


func _keep() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, _key, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the sluice to %s" % BossLedger.path)
