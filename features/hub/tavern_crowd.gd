class_name TavernCrowd
extends Node3D
## A taverna de noite: do pôr do sol ao amanhecer, 8 a 14 aldeões e aventureiros (TavernSeats)
## vêm a pé pela rua, entram pela porta, sentam, ficam no balcão e conversam em grupos; ao
## amanhecer saem do mesmo jeito. Todos já estão sentados às 19h30 (TavernSchedule).
## Filho do nó da taverna (o espaço local é o do plano em tools_src/tavern_layout.py).
##
## Som: a música (art/audio/music/tavern_night.ogg) sai do alaúde do menestrel (um tocador 3D no
## lugar dele, em volta do qual o salão inteiro ouve; fora do salão ela some) e só toca com o
## jogador dentro e de noite, e abaixa a trilha da vila (Soundscape.interior_duck_db) enquanto
## isso. O burburinho é
## um só, no meio do salão, que cresce com a casa cheia e, de fora, chega abafado (filtro
## passa-baixa e mais baixo, como através de parede e porta). Cada freguês sentado tem um tocador
## 3D próprio, no lugar dele, que de 8 a 20 s em 8 a 20 s solta uma fala do arquétipo dele com a voz
## do corpo dele (TavernVoices; lines_by_archetype guarda os clipes que existem) ou, sem clipe, uma
## risada. Só uma voz fala por vez no salão inteiro: quem acha o salão ocupado espera a vez.

## Alguém começou a falar (o freguês e o clipe).
signal guest_spoke(guest: TavernGuest, stream: AudioStream)

const MUSIC_STREAM: AudioStream = preload("res://art/audio/music/tavern_night.ogg")
const MURMUR_STREAM: AudioStream = preload("res://art/audio/ambience/tavern_murmur.ogg")
const LAUGH_STREAM: AudioStream = preload("res://art/audio/ambience/tavern_laugh.ogg")
const BODY_SCENES: Dictionary[StringName, PackedScene] = {
	&"villager_male": preload("res://art/characters/villager_male.gltf"),
	&"villager_female": preload("res://art/characters/villager_female.gltf"),
	&"adventurer_male": preload("res://art/characters/adventurer_male.gltf"),
	&"adventurer_female": preload("res://art/characters/adventurer_female.gltf"),
}
const BARD: StringName = &"bard"
const GUEST_COUNT: Vector2i = Vector2i(8, 14)
## Salão (sem o terraço da pousada nem o andar de cima), no espaço local: dentro dele toca música.
const HALL_BOUNDS: AABB = AABB(Vector3(-3.0, -0.5, -14.0), Vector3(11.7, 4.5, 14.4))
const HALL_CENTER: Vector3 = Vector3(3.0, 1.5, -7.0)
## Música, burburinho e falas: dB com a casa cheia e dentro; fora o burburinho cai e abafa.
const MUSIC_DB: float = -12.0
## Música 3D (atenuação inversa: 0 dB a MUSIC_UNIT_SIZE, +6 dB a metade, -3 dB a 1,4 vez): com
## 10 m e teto de MUSIC_CEILING_DB, até uns 5 m do palco ela toca no teto, no fundo do salão
## (14 m) fica uns 9 dB abaixo e some aos 40 m. O teto também vale para o fade (volume e distância
## somam antes dele).
const MUSIC_UNIT_SIZE: float = 10.0
const MUSIC_CEILING_DB: float = -6.0
const MUSIC_MAX_DISTANCE: float = 40.0
const MUSIC_OPEN_CUTOFF_HZ: float = 20500.0
## Altura da caixa do alaúde sobre o assento do menestrel.
const MUSIC_HEIGHT: float = 0.8
const SILENT_DB: float = -60.0
const MUSIC_FADE_SECONDS: float = 3.0
const SOUNDSCAPE_DUCK_DB: float = -40.0
const MURMUR_FULL_DB: float = -8.0
const MURMUR_EMPTY_DB: float = -30.0
## Quanto o burburinho perde de fora (parede e porta).
const MURMUR_OUTSIDE_LOSS_DB: float = 12.0
const MURMUR_OPEN_CUTOFF_HZ: float = 20500.0
const MURMUR_CLOSED_CUTOFF_HZ: float = 1500.0
const DOOR_FADE_SECONDS: float = 0.6
const HEARING_DISTANCE: float = 45.0
const VOICE_GAP_SECONDS: Vector2 = Vector2(8.0, 20.0)
const VOICE_DB: float = -10.0
## Cada freguês tem o tom um pouquinho diferente (a voz ainda tem de ser reconhecível).
const VOICE_PITCH_SPREAD: float = 0.05
const VOICE_HEIGHT: float = 1.2
## Pausa depois de cada fala, antes de outra começar; quem achou o salão ocupado tenta de novo.
const FLOOR_GAP_SECONDS: float = 0.4
const BUSY_RETRY_SECONDS: Vector2 = Vector2(0.5, 2.0)
## As falas passam pelo reverb da taverna se o projeto tiver esse barramento, senão pelo de efeitos.
const REVERB_BUS: StringName = &"TavernReverb"
const EFFECTS_BUS: StringName = &"Effects"
## No jogo, um corpo de freguês por quadro ao chegar perto: todos de uma vez travavam a entrada.
const SPAWNS_PER_FRAME: int = 1

@export var day_night: DayNightCycle
## Quem ouve e quem os fregueses precisam ver chegando (o jogador).
var listener: Node3D
var soundscape: Soundscape
## Falas por arquétipo (villager, adventurer, bard), as que o TavernVoices achou; sem fala, ri.
var lines_by_archetype: Dictionary[StringName, Array] = {}
## Hora do dia, noite e duração real do dia: o _process lê do ciclo; os testes escrevem direto.
var time_of_day: float = 0.25
var night_index: int = 0
var real_seconds_per_day: float = 1440.0

var _guests: Array[TavernGuest] = []
var _bard: TavernGuest
var _has_shown_guests: bool = false
var _music: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _murmur: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
## Um tocador e um relógio de fala por freguês (pelo nome dele).
var _voices: Dictionary[StringName, AudioStreamPlayer3D] = {}
var _voice_left: Dictionary[StringName, float] = {}
var _clock: float = 0.0
var _floor_free_at: float = 0.0
var _music_level: float = 0.0
var _inside_amount: float = 0.0
var _last_music_db: float = SILENT_DB
var _last_murmur_db: float = MURMUR_EMPTY_DB
var _last_murmur_cutoff: float = MURMUR_OPEN_CUTOFF_HZ
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_random.seed = hash(name)
	lines_by_archetype = TavernVoices.load_clips()
	_build_guests()
	_build_music()
	_build_murmur()
	_build_voices()


func _process(delta: float) -> void:
	if day_night == null:
		return

	time_of_day = day_night.time_of_day()
	real_seconds_per_day = day_night.cycle_seconds() / maxf(day_night.time_scale, 0.001)
	night_index = TavernSchedule.night_index(
		day_night.game_seconds, day_night.cycle_seconds(), day_night.start_time_of_day
	)
	step_frame(delta)


## Um quadro do jogo: limita a criação de corpos novos a SPAWNS_PER_FRAME por quadro.
func step_frame(delta: float) -> void:
	advance(delta, SPAWNS_PER_FRAME)


## Um passo: fregueses, música, burburinho e falas, para a hora e o jogador de agora.
## spawn_budget < 0 monta todos os fregueses devidos de uma vez (testes).
func advance(delta: float, spawn_budget: int = -1) -> void:
	var listener_position: Vector3 = _listener_position()
	var is_open: bool = TavernSchedule.is_open(time_of_day)
	var is_inside: bool = HALL_BOUNDS.has_point(listener_position)
	var distance: float = listener_position.distance_to(HALL_CENTER)

	_update_guests(distance, spawn_budget)
	_advance_music(delta, is_open and is_inside and _bard_is_settled())
	_advance_murmur(delta, is_open, is_inside, distance)
	_advance_voices(delta, is_open, distance)


## A música só toca dentro, de noite; o burburinho de fora e o dos grupos seguem a hora.
func is_music_playing() -> bool:
	return _music.playing


## O tocador 3D da música (preso ao menestrel; fica onde ele senta).
func music_player() -> AudioStreamPlayer3D:
	return _music


func guest_count_tonight() -> int:
	return TavernSchedule.headcount_for(night_index, GUEST_COUNT.x, GUEST_COUNT.y)


## Quantos fregueses estão dentro e sentados (ou de pé no lugar) agora.
func guests_inside() -> int:
	var count: int = guest_count_tonight()
	var inside: int = 0

	for guest in _guests:
		if (
			guest.slot < count
			and guest.phase(time_of_day, real_seconds_per_day) == TavernSchedule.Phase.INSIDE
		):
			inside += 1

	return inside


func guests() -> Array[TavernGuest]:
	return _guests


func is_murmur_playing() -> bool:
	return _murmur.playing


func murmur_db() -> float:
	return _murmur.volume_db


func murmur_cutoff_hz() -> float:
	return _murmur.attenuation_filter_cutoff_hz


func _listener_position() -> Vector3:
	if listener == null:
		return Vector3(INF, INF, INF)

	return to_local(listener.global_position)


func _is_settled(guest: TavernGuest) -> bool:
	return (
		guest.phase(time_of_day, real_seconds_per_day) == TavernSchedule.Phase.INSIDE
		and (guest.slot < guest_count_tonight())
	)


func _update_guests(distance: float, spawn_budget: int = -1) -> void:
	if distance > TavernGuest.WALKING_SHOWN_DISTANCE and not _has_shown_guests:
		return

	var count: int = guest_count_tonight()
	var any_shown: bool = false
	var spawned: int = 0

	for guest in _guests:
		var had_model: bool = guest.has_model()

		if not had_model and spawn_budget >= 0 and spawned >= spawn_budget:
			continue

		guest.update(time_of_day, real_seconds_per_day, guest.slot < count, distance)

		if guest.has_model():
			any_shown = true

			if not had_model:
				spawned += 1

	_has_shown_guests = any_shown


func _advance_music(delta: float, is_wanted: bool) -> void:
	var wanted: float = 1.0 if is_wanted else 0.0
	var next_level: float = move_toward(_music_level, wanted, delta / MUSIC_FADE_SECONDS)
	var level_changed: bool = next_level != _music_level

	_music_level = next_level

	if level_changed:
		var next_db: float = MUSIC_DB + linear_to_db(maxf(_music_level, 0.0001))

		if next_db != _last_music_db:
			_last_music_db = next_db
			_music.volume_db = next_db

	if _music_level > 0.0 and not _music.playing:
		_music.play()

	if _music_level <= 0.0 and _music.playing:
		_music.stop()

	if soundscape != null:
		var duck_db: float = SOUNDSCAPE_DUCK_DB * _music_level

		if soundscape.interior_duck_db != duck_db:
			soundscape.interior_duck_db = duck_db


func _advance_murmur(delta: float, is_open: bool, is_inside: bool, distance: float) -> void:
	var target_inside: float = 1.0 if is_inside else 0.0

	_inside_amount = move_toward(_inside_amount, target_inside, delta / DOOR_FADE_SECONDS)

	if not is_open or distance >= HEARING_DISTANCE:
		if _murmur.playing:
			_murmur.stop()

		return

	var fullness: float = float(guests_inside()) / float(GUEST_COUNT.y)
	var is_heard: bool = fullness > 0.0
	var inside_db: float = lerpf(MURMUR_EMPTY_DB, MURMUR_FULL_DB, fullness)
	var next_db: float = inside_db - MURMUR_OUTSIDE_LOSS_DB * (1.0 - _inside_amount)
	var next_cutoff: float = lerpf(
		MURMUR_CLOSED_CUTOFF_HZ, MURMUR_OPEN_CUTOFF_HZ, _inside_amount
	)

	if next_db != _last_murmur_db:
		_last_murmur_db = next_db
		_murmur.volume_db = next_db

	if next_cutoff != _last_murmur_cutoff:
		_last_murmur_cutoff = next_cutoff
		_murmur.attenuation_filter_cutoff_hz = next_cutoff

	if is_heard and not _murmur.playing:
		_murmur.play(_random.randf() * MURMUR_STREAM.get_length())

	if not is_heard and _murmur.playing:
		_murmur.stop()


func _advance_voices(delta: float, is_open: bool, distance: float) -> void:
	_clock += delta

	if not (is_open and distance < HEARING_DISTANCE):
		return

	var count: int = guest_count_tonight()

	for guest in _guests:
		if (
			guest.slot < count
			and guest.phase(time_of_day, real_seconds_per_day) == TavernSchedule.Phase.INSIDE
		):
			_advance_voice(guest, delta)


## O relógio de fala do freguês só corre sentado e com o jogador perto.
func _advance_voice(guest: TavernGuest, delta: float) -> void:
	_voice_left[guest.name] -= delta

	if _voice_left[guest.name] > 0.0:
		return

	if _clock < _floor_free_at:
		_voice_left[guest.name] = _random.randf_range(BUSY_RETRY_SECONDS.x, BUSY_RETRY_SECONDS.y)
	else:
		_say(guest)


## Quantos fregueses estão falando agora (no relógio da taverna); nunca passa de um.
func speaking_now() -> int:
	return 1 if _clock < _floor_free_at else 0


## O relógio da taverna: a soma dos passos de advance.
func clock() -> float:
	return _clock


## A fala sorteada do arquétipo e, com o corpo, só a da voz dele (homem ou mulher); sem fala para
## ele (o clipe ainda não foi gerado), a risada.
func voice_for(archetype: StringName, body: StringName = &"") -> AudioStream:
	var lines: Array = lines_by_archetype.get(archetype, [])

	if body != &"" and TavernVoices.VOICES.has(archetype):
		lines = TavernVoices.clips_of_body(lines, archetype, body)

	if lines.is_empty():
		return LAUGH_STREAM

	return lines.pick_random()


func _say(guest: TavernGuest) -> void:
	var player: AudioStreamPlayer3D = _voices[guest.name]
	var stream: AudioStream = voice_for(guest.archetype, guest.body)

	_voice_left[guest.name] = _random.randf_range(VOICE_GAP_SECONDS.x, VOICE_GAP_SECONDS.y)
	_floor_free_at = _clock + stream.get_length() / player.pitch_scale + FLOOR_GAP_SECONDS
	player.stream = stream
	player.play()
	guest_spoke.emit(guest, stream)


func _build_guests() -> void:
	var seats: Array[Dictionary] = TavernSeats.roster()

	for index in seats.size():
		_add_guest(seats[index], index)


func _add_guest(seat: Dictionary, index: int) -> void:
	var guest: TavernGuest = TavernGuest.new()
	var way: PackedVector3Array = PackedVector3Array(
		[TavernSeats.STREET_EAST if index % 2 == 1 else TavernSeats.STREET_WEST]
	)

	way.append_array([TavernSeats.DOOR_OUTSIDE, TavernSeats.DOOR_INSIDE])
	way.append_array(PackedVector3Array(seat["way"]))
	way.append(seat["seat"])
	guest.name = "Guest%02d" % index
	guest.slot = index
	guest.path = way
	guest.group = seat["group"]
	guest.archetype = seat["archetype"]
	guest.body = seat["body"]
	guest.body_scene = BODY_SCENES[seat["body"]]
	guest.plays_lute = seat["archetype"] == BARD
	guest.hair_color = seat["hair"]
	guest.seat_animation = seat["animation"]
	guest.seat_facing = seat["facing"]
	guest.seated_at = _random.randf_range(
		TavernSchedule.SEATED_WINDOW.x, TavernSchedule.SEATED_WINDOW.y
	)
	guest.leaves_at = _random.randf_range(
		TavernSchedule.LEAVE_WINDOW.x, TavernSchedule.LEAVE_WINDOW.y
	)
	add_child(guest)
	_guests.append(guest)

	if guest.plays_lute:
		_bard = guest


func _build_music() -> void:
	var stream: AudioStreamOggVorbis = MUSIC_STREAM.duplicate() as AudioStreamOggVorbis

	stream.loop = true
	_music.stream = stream
	_music.bus = &"Music"
	_music.volume_db = SILENT_DB
	_music.unit_size = MUSIC_UNIT_SIZE
	_music.max_db = MUSIC_CEILING_DB
	_music.max_distance = MUSIC_MAX_DISTANCE
	_music.attenuation_filter_cutoff_hz = MUSIC_OPEN_CUTOFF_HZ
	_music.position = _bard_seat() + Vector3.UP * MUSIC_HEIGHT
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_music)


## O menestrel (o freguês que toca alaúde); nulo se o roteiro não tem um.
func bard() -> TavernGuest:
	return _bard


## Onde o menestrel senta (no meio do salão, sem menestrel).
func _bard_seat() -> Vector3:
	var player: TavernGuest = bard()

	return HALL_CENTER if player == null else player.path[-1]


## A música só começa com o menestrel sentado no palco: sem ele, o palco está vazio.
func _bard_is_settled() -> bool:
	var player: TavernGuest = bard()

	return player != null and _is_settled(player)


func _build_murmur() -> void:
	var stream: AudioStreamOggVorbis = MURMUR_STREAM.duplicate() as AudioStreamOggVorbis

	stream.loop = true
	_murmur.stream = stream
	_murmur.bus = &"Ambient"
	_murmur.volume_db = MURMUR_EMPTY_DB
	_murmur.unit_size = 8.0
	_murmur.max_distance = HEARING_DISTANCE
	_murmur.position = HALL_CENTER
	add_child(_murmur)


## Um tocador por freguês, no lugar dele.
func _build_voices() -> void:
	for guest in _guests:
		_add_voice(guest)


func _add_voice(guest: TavernGuest) -> void:
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	var bus: StringName = REVERB_BUS if AudioServer.get_bus_index(REVERB_BUS) >= 0 else EFFECTS_BUS

	player.name = "Voice_%s" % guest.name
	player.bus = bus
	player.volume_db = VOICE_DB
	player.unit_size = 4.0
	player.max_distance = HEARING_DISTANCE
	player.pitch_scale = 1.0 + _random.randf_range(-VOICE_PITCH_SPREAD, VOICE_PITCH_SPREAD)
	player.position = guest.path[-1] + Vector3.UP * VOICE_HEIGHT
	add_child(player)
	_voices[guest.name] = player
	_voice_left[guest.name] = _random.randf_range(VOICE_GAP_SECONDS.x, VOICE_GAP_SECONDS.y)
