class_name WaterVoices
extends Node3D
## Som 3D da água perto de quem ouve: a cada REFRESH_SECONDS procura os trechos de rio e os lagos
## do WildsRivers em volta e põe as vozes na margem mais perto de cada um, do mais perto ao mais
## longe (rio corre, lago bate na margem). Voz sem água por perto apaga devagar e para.

## Rio ou lago: escolhe o laço de som da voz.
enum Kind { STREAM, LAKE }

const REFRESH_SECONDS: float = 0.5
## Até onde se ouve a água (m) e a sobra da área de busca (um trecho entra pelo meio dele).
const REACH: float = 70.0
const SEARCH_MARGIN: float = 64.0
const VOICE_COUNT: int = 3
const SILENT_DB: float = -60.0
const FADE_DB_PER_SECOND: float = 30.0

@export var sound_by_kind: Dictionary[Kind, AudioStream] = {}
@export var volume_db: float = -6.0
@export var unit_size: float = 8.0

var listener: Node3D
var rivers: WildsRivers

var _voices: Array[AudioStreamPlayer3D] = []
var _voice_targets_db: PackedFloat32Array = PackedFloat32Array()
var _refresh_left: float = 0.08
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_random.randomize()

	for index in VOICE_COUNT:
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()

		voice.bus = &"Ambient"
		voice.unit_size = unit_size
		voice.max_distance = REACH
		voice.volume_db = SILENT_DB
		add_child(voice)
		_voices.append(voice)

	_voice_targets_db.resize(VOICE_COUNT)
	_voice_targets_db.fill(SILENT_DB)


func _process(delta: float) -> void:
	_refresh_left -= delta

	if _refresh_left <= 0.0 and listener != null and rivers != null:
		_refresh_left = REFRESH_SECONDS
		_place_voices(nearest_water(rivers, listener.global_position, VOICE_COUNT))

	for index in VOICE_COUNT:
		_fade_voice(_voices[index], _voice_targets_db[index], delta)


## Margens de água mais perto de point, da mais perto à mais longe, no máximo count, só dentro de
## REACH: cada uma é Vector4(x, nível da água, z, Kind).
static func nearest_water(water: WildsRivers, point: Vector3, count: int) -> Array[Vector4]:
	var flat: Vector2 = Vector2(point.x, point.z)
	var side: float = (REACH + SEARCH_MARGIN) * 2.0
	var area: Rect2 = Rect2(flat - Vector2.ONE * side / 2.0, Vector2.ONE * side)
	var strips: PackedFloat32Array = water.water_strips_in(area)
	@warning_ignore("integer_division")
	var strip_count: int = strips.size() / WildsRivers.STRIP_FLOATS
	var reach_sq: float = REACH * REACH
	var nearest: Array[Vector4] = []
	var distances_sq: PackedFloat32Array = PackedFloat32Array()

	if count <= 0:
		return nearest

	for strip in strip_count:
		var shore: Vector4 = shore_of(strips, strip * WildsRivers.STRIP_FLOATS, flat)
		var dx: float = shore.x - flat.x
		var dz: float = shore.z - flat.y
		var dist_sq: float = dx * dx + dz * dz

		if dist_sq > reach_sq:
			continue

		if nearest.size() == count and dist_sq >= distances_sq[count - 1]:
			continue

		var slot: int = nearest.size()

		while slot > 0 and dist_sq < distances_sq[slot - 1]:
			slot -= 1

		if nearest.size() < count:
			nearest.insert(slot, shore)
			distances_sq.insert(slot, dist_sq)
		else:
			nearest.remove_at(count - 1)
			distances_sq.remove_at(count - 1)
			nearest.insert(slot, shore)
			distances_sq.insert(slot, dist_sq)

	return nearest


## Ponto da margem do trecho que começa em offset mais perto de point (ou o próprio point, se ele
## está dentro da água): Vector4(x, nível da água, z, Kind). Lago: começo == fim.
static func shore_of(strips: PackedFloat32Array, offset: int, point: Vector2) -> Vector4:
	var start: Vector2 = Vector2(strips[offset], strips[offset + 1])
	var finish: Vector2 = Vector2(strips[offset + 2], strips[offset + 3])
	var along: Vector2 = finish - start
	var length_squared: float = along.length_squared()
	var share: float = 0.0
	var axis_spot: Vector2
	var half_width: float
	var to_point: Vector2
	var shore: Vector2
	var kind: Kind = Kind.LAKE if length_squared < 0.01 else Kind.STREAM

	if kind == Kind.STREAM:
		share = clampf((point - start).dot(along) / length_squared, 0.0, 1.0)

	axis_spot = start + along * share
	half_width = lerpf(strips[offset + 4], strips[offset + 5], share)
	to_point = point - axis_spot
	shore = axis_spot + to_point.limit_length(half_width)

	return Vector4(
		shore.x, lerpf(strips[offset + 6], strips[offset + 7], share), shore.y, float(kind)
	)


func _place_voices(shores: Array[Vector4]) -> void:
	for index in VOICE_COUNT:
		var voice: AudioStreamPlayer3D = _voices[index]
		var has_shore: bool = index < shores.size()

		_voice_targets_db[index] = volume_db if has_shore else SILENT_DB

		if has_shore:
			_aim_voice(voice, shores[index])


func _aim_voice(voice: AudioStreamPlayer3D, shore: Vector4) -> void:
	var sound: AudioStream = sound_by_kind.get(int(shore.w) as Kind)

	voice.global_position = Vector3(shore.x, shore.y, shore.z)

	if sound == null or (voice.stream == sound and voice.playing):
		return

	# Começo sorteado: duas vozes do mesmo laço juntas não somam em fase.
	voice.stream = sound
	voice.play(_random.randf() * sound.get_length())


func _fade_voice(voice: AudioStreamPlayer3D, target_db: float, delta: float) -> void:
	var current_db: float = voice.volume_db

	if current_db != target_db:
		current_db = move_toward(current_db, target_db, FADE_DB_PER_SECOND * delta)
		voice.volume_db = current_db

	if voice.playing and current_db <= SILENT_DB:
		voice.stop()
