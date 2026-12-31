class_name BandstandBard
extends Node3D
## A musicista do coreto: de pé com o alaúde nos braços (TavernLute), dedilhando de dia, e a música
## sai dele (som posicional), sumindo com a distância, como os bardos de Skyrim e de The Witcher 3.
## Perto dela a trilha da vila abaixa, para só se ouvir o alaúde; de noite ela descansa, com ele nas
## costas (a música da noite é a da taverna). A peça é só de alaúde, com a melodia da vila
## (tools_src/compose_bandstand_lute.py). Filho do morador que está no coreto (Hub) e do menestrel
## da feira da Old Barrow; a trilha só obedece a quem está sendo ouvido.
## Distâncias, volumes e horário: números do Claude, dono não escolheu.

const TUNE: AudioStream = preload("res://art/audio/music/bandstand_lute.ogg")
## De pé, o alaúde fica contra a barriga, mais alto que no colo: posição a partir do quadril,
## direção do braço e para onde o tampo olha (TavernLute.LAP_POSE).
const STANDING_POSE: Array[Vector3] = [
	Vector3(0.0, 0.2, 0.2), Vector3(0.85, 0.42, 0.05), Vector3(0.0, 0.15, 1.0)
]
const TUNE_DB: float = -8.0
const TUNE_CEILING_DB: float = -4.0
const TUNE_UNIT_SIZE: float = 8.0
const HEARING_DISTANCE: float = 45.0
const HEARING_DISTANCE_SQ: float = HEARING_DISTANCE * HEARING_DISTANCE
const LUTE_HEIGHT: float = 1.1
const FADE_SECONDS: float = 2.0
## A trilha da vila está calada até a primeira distância e inteira a partir da segunda (metros).
const DUCK_DISTANCES: Vector2 = Vector2(10.0, 32.0)
const SOUNDSCAPE_DUCK_DB: float = -40.0

var day_night: DayNightCycle
var listener: Node3D
var soundscape: Soundscape

var _sway := WalkingNpc.Gesture.new()
var _lute: TavernLute
var _tune: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _level: float = 0.0
var _last_tune_db: float = INF
var _last_paused: bool = false


func _ready() -> void:
	_lute = TavernLute.equip((get_parent() as WalkingNpc).model(), STANDING_POSE)
	_sway.attach((get_parent() as WalkingNpc).model(), &"bard")
	_sway.active = false
	(TUNE as AudioStreamOggVorbis).loop = true
	_tune.stream = TUNE
	_tune.bus = &"Music"
	_tune.unit_size = TUNE_UNIT_SIZE
	_tune.max_db = TUNE_CEILING_DB
	_tune.max_distance = HEARING_DISTANCE
	_tune.position = Vector3.UP * LUTE_HEIGHT
	add_child(_tune)


func _process(delta: float) -> void:
	advance(delta, SkyClock.is_daytime(day_night.time_of_day()))


## Um passo: de dia ela toca; a trilha da vila abaixa conforme quem ouve chega perto.
func advance(delta: float, is_day: bool) -> void:
	var dist_sq: float = listener.global_position.distance_squared_to(global_position)
	var is_heard: bool = is_day and dist_sq < HEARING_DISTANCE_SQ
	var was_heard: bool = _level > 0.0

	_lute.set_playing(is_day)
	_sway.active = is_day

	if not is_heard and not was_heard:
		if _tune.playing:
			_tune.stop()

		return

	var distance: float = sqrt(dist_sq)
	var target_db: float
	var paused: bool = soundscape.is_music_held

	_level = move_toward(_level, float(is_heard), delta / FADE_SECONDS)
	target_db = TUNE_DB + linear_to_db(maxf(_level, 0.0001))

	if target_db != _last_tune_db:
		_last_tune_db = target_db
		_tune.volume_db = target_db

	soundscape.street_duck_db = duck_db_at(distance) * _level

	if paused != _last_paused:
		_last_paused = paused
		_tune.stream_paused = paused

	# Um player pausado diz que não está tocando: play() aqui recomeçaria a música do zero.
	if _level > 0.0 and not _tune.playing and not paused:
		_tune.play()

	if _level <= 0.0 and _tune.playing:
		_tune.stop()


## Quanto a trilha da vila abaixa (dB) com quem ouve a esta distância da musicista.
static func duck_db_at(distance: float) -> float:
	return SOUNDSCAPE_DUCK_DB * (1.0 - smoothstep(DUCK_DISTANCES.x, DUCK_DISTANCES.y, distance))


func lute() -> TavernLute:
	return _lute


func tune_player() -> AudioStreamPlayer3D:
	return _tune
