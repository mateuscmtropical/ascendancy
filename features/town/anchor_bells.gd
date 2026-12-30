class_name AnchorBells
extends Node3D
## Os três sinos no alto da Anchor Wall. Tocados na ordem dos elos dos estandartes (um, dois, três)
## a laje atrás da argola desce e abre a sala dos amarradores; fora da ordem, calam e recomeçam.
## Uma vez resolvido, fica no arquivo do progresso (BossLedger.path) e a sala continua aberta.
## Referência: os santuários de Zelda Breath of the Wild, abertos por uma pista do próprio lugar.
## Números do Claude.

signal solved

const SECTION: String = "anchor"
const KEY: String = "room"
const VOICE: AudioStream = preload("res://art/audio/church_bell.wav")
const PROMPT: String = "Ring the bell"
const REACH: float = 2.6
## Onde fica cada um (x), na ordem certa; o som de cada um é mais agudo que o anterior.
const ORDER: Array[float] = [30.0, -30.0, 0.0]
const PITCH: Array[float] = [0.72, 0.84, 1.0]
const PIVOT: Vector3 = Vector3(0.0, 95.05, -14.0)
const FLOOR: float = 90.4
const HEARD_TO: float = 260.0
## O balanço: ângulo (graus), quantas idas e voltas e quanto dura cada uma.
const SWING: float = 34.0
const SWINGS: int = 5
const SWING_SECONDS: float = 0.62
## Depois de um erro os sinos esperam isto.
const HUSH_SECONDS: float = 1.6

var bells: Array[Node3D] = []
var switches: Array[DungeonSwitch] = []
var is_solved: bool = false

var _rung: int = 0


func _init(models: String) -> void:
	name = "Bells"

	for index in ORDER.size():
		var bell: Node3D = BuiltPiece.raise(models, "bell")
		var switch: DungeonSwitch = DungeonSwitch.make(PROMPT, REACH, 1.7)
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

		bell.position = PIVOT + Vector3.RIGHT * ORDER[index]
		voice.stream = VOICE
		voice.pitch_scale = PITCH[index]
		voice.max_distance = HEARD_TO
		voice.unit_size = 30.0
		voice.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		voice.name = "Voice"
		bell.add_child(voice)
		add_child(bell)
		bells.append(bell)
		switch.position = Vector3(ORDER[index], FLOOR, PIVOT.z)
		switch.used.connect(ring.bind(index))
		add_child(switch)
		switches.append(switch)


## Toca o sino index (0 é o primeiro da ordem).
func ring(index: int) -> void:
	_swing(bells[index])

	if is_solved:
		_ready_again(index)

		return

	_rung = _rung + 1 if index == _rung else (1 if index == 0 else 0)

	if _rung == ORDER.size():
		is_solved = true
		_keep()
		solved.emit()

	_ready_again(index)


## Já resolvido noutra sessão?
static func was_solved() -> bool:
	var file: ConfigFile = ConfigFile.new()

	return file.load(BossLedger.path) == OK and file.get_value(SECTION, KEY, false)


## Quantos já foram tocados na ordem certa.
func rung() -> int:
	return _rung


func _keep() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.load(BossLedger.path)
	file.set_value(SECTION, KEY, true)

	# Sem disco o jogo segue igual; só a lembrança se perde.
	if file.save(BossLedger.path) != OK:
		push_error("Could not save the bells to %s" % BossLedger.path)


func _ready_again(index: int) -> void:
	if is_inside_tree():
		await get_tree().create_timer(HUSH_SECONDS).timeout

	switches[index].reset()


func _swing(bell: Node3D) -> void:
	if not bell.is_inside_tree():
		return

	var motion: Tween = bell.create_tween()

	(bell.get_node("Voice") as AudioStreamPlayer3D).play()

	for turn in SWINGS:
		var share: float = 1.0 - float(turn) / SWINGS
		var side: float = -1.0 if turn % 2 == 1 else 1.0

		(
			motion
			. tween_property(bell, "rotation:x", deg_to_rad(SWING * share * side), SWING_SECONDS)
			. set_trans(Tween.TRANS_SINE)
			. set_ease(Tween.EASE_IN_OUT)
		)

	motion.tween_property(bell, "rotation:x", 0.0, SWING_SECONDS)
