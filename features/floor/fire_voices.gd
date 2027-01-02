class_name FireVoices
extends Node3D
## O estalo dos fogos de um salão da masmorra fechada e do portão dela. São poucas vozes: ficam nos
## fogos mais perto de quem ouve (a câmera) e vão de um a outro sumindo e voltando, sem corte. Sem
## isto, acabada a luta, o salão era mudo por baixo da música. Números são do Claude.

const SOUND: AudioStream = preload("res://art/audio/fire_loop.wav")
const BUS: StringName = &"Ambient"
const COUNT: int = 3
## Até onde (m) um fogo se ouve, e a que distância ele soa com toda a força dele.
const REACH: float = 17.0
const CLOSE: float = 3.5
## A força (dB) de um braseiro, de labareda FULL (m): a tocha, menor, estala baixo e mais agudo.
const LOUD: float = -5.0
const FULL: float = 1.3
const SMALL_PITCH: float = 1.2
const FULL_PITCH: float = 0.96
const CHOOSE_SECONDS: float = 0.3
## Quanto de uma voz abre ou fecha por segundo.
const FADE: float = 1.4
const QUIETEST: float = 0.001
const NONE: int = -1

## De cada fogo, [onde a chama nasce, a altura dela (m)].
var fires: Array = []

var _voices: Array[AudioStreamPlayer3D] = []
## O fogo em que cada voz está, e o quanto ela já abriu (0 a 1).
var _seats: Array[int] = []
var _shares: Array[float] = []
## Os fogos que se devem ouvir agora.
var _wanted: Array = []
var _until_choice: float = 0.0


func _init(listed: Array = []) -> void:
	name = "FireVoices"
	fires = listed

	for _index in mini(COUNT, listed.size()):
		_voices.append(_new_voice())
		_seats.append(NONE)
		_shares.append(0.0)


func _ready() -> void:
	visibility_changed.connect(_hush_if_hidden)


func _process(delta: float) -> void:
	_until_choice -= delta

	if _until_choice <= 0.0:
		_until_choice = CHOOSE_SECONDS
		_wanted = _heard_from_here()

	for index in _voices.size():
		_tend(index, delta)


## Os fogos que se ouvem de ear (no mundo), do mais perto ao mais longe.
func nearest(ear: Vector3) -> Array:
	var from: Vector3 = to_local(ear)
	var heard: Array = range(fires.size()).filter(
		func(fire: int) -> bool: return from.distance_to(fires[fire][0]) < REACH
	)

	heard.sort_custom(
		func(one: int, other: int) -> bool:
			return from.distance_to(fires[one][0]) < from.distance_to(fires[other][0])
	)

	return heard.slice(0, COUNT)


## Os que estalam agora.
func sounding() -> Array:
	return _seats.filter(func(fire: int) -> bool: return fire != NONE)


func _heard_from_here() -> Array:
	var camera: Camera3D = get_viewport().get_camera_3d()

	return [] if camera == null else nearest(camera.global_position)


func _tend(index: int, delta: float) -> void:
	var is_wanted: bool = _seats[index] in _wanted

	_shares[index] = move_toward(_shares[index], float(is_wanted), FADE * delta)

	if _shares[index] <= 0.0 and not is_wanted:
		_seat(index)

	if _seats[index] != NONE:
		_voices[index].volume_db = (
			_loudness_of(_seats[index]) + linear_to_db(maxf(_shares[index], QUIETEST))
		)


## Leva a voz calada ao fogo mais perto que ainda não tem nenhuma.
func _seat(index: int) -> void:
	var free: Array = _wanted.filter(func(fire: int) -> bool: return fire not in _seats)
	var voice: AudioStreamPlayer3D = _voices[index]

	if free.is_empty():
		_seats[index] = NONE
		voice.stop()
		return

	_seats[index] = free[0]
	voice.position = fires[free[0]][0]
	voice.pitch_scale = lerpf(SMALL_PITCH, FULL_PITCH, clampf(fires[free[0]][1] / FULL, 0.0, 1.0))
	voice.volume_db = _loudness_of(free[0]) + linear_to_db(QUIETEST)
	# Cada uma num ponto do som: juntas no mesmo, soariam um fogo só.
	voice.play(randf() * SOUND.get_length())


func _loudness_of(fire: int) -> float:
	return LOUD + linear_to_db(fires[fire][1] / FULL)


## O salão escondido para de rodar (HallRoom.show_while), e a voz dele seguiria soando.
func _hush_if_hidden() -> void:
	if is_visible_in_tree():
		return

	_wanted = []
	_until_choice = 0.0
	_seats.fill(NONE)
	_shares.fill(0.0)
	_voices.map(func(voice: AudioStreamPlayer3D) -> void: voice.stop())


func _new_voice() -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

	voice.stream = SOUND
	voice.bus = BUS
	voice.max_distance = REACH
	voice.unit_size = CLOSE
	add_child(voice)

	return voice
