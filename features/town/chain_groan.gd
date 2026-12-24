class_name ChainGroan
extends Node3D
## A corrente do andar range de tempos em tempos. Em Anchorfoot, ao pé dela, todos param um instante
## e olham para cima, cai pó da argola, e a vida segue: quem mora ali já não corre. Referência: em
## Overlord, o povo que vive ao pé de uma coisa enorme (docs/review/andar1_completo.md §9.2).
## Números do Claude.

signal groaned

const VOICE: AudioStream = preload("res://art/audio/creatures/mula_chains.tres")
const TOLL: AudioStream = preload("res://art/audio/church_bell.wav")
const VOICE_PITCH: float = 0.26
const TOLL_PITCH: float = 0.16
const HEARD_TO: float = 420.0
## De quanto em quanto ela range, com alguém para ouvir a até LISTENS metros.
const EVERY: Vector2 = Vector2(95.0, 170.0)
const FIRST: float = 25.0
const LISTENS: float = 210.0
const SHAKE: float = 0.25
## Quem ouve para e olha; não todos ao mesmo tempo.
const HUSH_SECONDS: float = 4.5
const LATE: float = 0.7
const HEEDS_TO: float = 190.0
const DUST: float = 3.0

var _listener: Node3D
var _crews: Array[Node] = []
var _left: float = FIRST
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _voices: Array[AudioStreamPlayer3D] = []


## at: a argola, no espaço do dono. crews: os nós em que vive quem deve parar.
func _init(at: Vector3, listener: Node3D, crews: Array[Node]) -> void:
	name = "ChainGroan"
	position = at
	_listener = listener
	_crews = crews
	_dice.seed = 11
	_voices = [_voice(VOICE, VOICE_PITCH, 40.0), _voice(TOLL, TOLL_PITCH, 26.0)]


func _process(delta: float) -> void:
	if _listener.global_position.distance_to(global_position) > LISTENS:
		return

	_left -= delta

	if _left <= 0.0:
		groan()


func groan() -> void:
	_left = _dice.randf_range(EVERY.x, EVERY.y)

	for voice in _voices:
		voice.play()

	Destruction.shake_cameras(global_position, SHAKE, self)
	FallDust.burst(self, global_position, DUST)

	for walker in folk():
		if walker.global_position.distance_to(global_position) < HEEDS_TO:
			walker.look_up_at(global_position, HUSH_SECONDS, _dice.randf_range(0.0, LATE))

	groaned.emit()


## Todos os que andam ou trabalham à vista dela agora.
func folk() -> Array[BeatWalker]:
	var found: Array[BeatWalker] = []

	for crew in _crews:
		for one in crew.find_children("*", "CharacterBody3D", true, false):
			if one is BeatWalker:
				found.append(one)

	return found


func _voice(stream: AudioStream, pitch: float, size: float) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	voice.stream = stream
	voice.pitch_scale = pitch
	voice.unit_size = size
	voice.max_distance = HEARD_TO
	voice.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	add_child(voice)

	return voice
