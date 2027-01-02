class_name Soundscape
extends Node
## Trilha e ambiente do mundo, escolhidos por onde o jogador está e pela hora: dentro da vila toca a
## música e o burburinho dela; no mundo aberto, a música de exploração com vento, pássaros e cantos
## soltos de dia, grilos e coruja à noite, e vento sempre (fraco dentro dos muros); logo depois de
## em combate (PlayerCombat.is_fighting: um bicho caçando o jogador), a música de ação, e quando a
## explosão máxima cai, o acorde orquestral por cima dela. Só uma música soa por vez: a que sai
## apaga inteira antes da outra entrar, e cada uma volta de onde parou (pedido do dono: "deveria
## ter 1 música apenas"). As camadas de ambiente sobem e
## descem sozinhas. Na carga da explosão a música e o ambiente somem e depois do estrondo o ouvido
## fica abafado (ExplosionHearing, filho deste nó): a música abaixa aqui, nos tocadores, para o
## acorde, no mesmo barramento, entrar inteiro quando ela volta.

enum Mood { TOWN, WILDS, NIGHT, BATTLE }
enum Layer { TOWN, MEADOW, NIGHT, WIND }

## Quem ganha quando vale mais de um clima, do mais forte ao mais fraco (WILDS é o que sobra).
## Quem quer segurar a música (a loja, com a própria trilha) acha a paisagem por este grupo.
const GROUP: StringName = &"soundscape"
const MOOD_PRIORITY: Array[Mood] = [Mood.BATTLE, Mood.NIGHT, Mood.TOWN]
## Abaixo dessa luz do dia (DayNightCycle.day_amount_for) já é noite para a música.
const NIGHT_BELOW_DAY_AMOUNT: float = 0.3
const MUSIC_FADE_OUT_SECONDS: float = 1.2
const MUSIC_FADE_IN_SECONDS: float = 2.0
## How fast what plays gives way to a theme that breaks in.
const SUDDEN_FADE_SECONDS: float = 0.5
const MUSIC_DB: float = -12.0
## The theme of a legendary spell stands in front of everything, in battle too (dB over MUSIC_DB),
## and dies away slowly when the weapon goes.
const THEME_DB: float = 9.5
const THEME_OUT_SECONDS: float = 2.8
const SILENT_DB: float = -60.0
## Quanto o volume das camadas de ambiente anda por segundo rumo ao alvo (0 a 1 da camada).
const LAYER_FADE_PER_SECOND: float = 0.4
const LAYER_DB: float = -14.0
## Quanto do vento passa por cima dos muros da vila.
const TOWN_WIND_SHARE: float = 0.3
const INDOOR_WIND: float = 0.12
## Cantos de pássaro (de dia, no campo) e de coruja (de noite, no campo): espera (s), anel (m) e
## altura (m).
const BIRD_GAP_SECONDS: Vector2 = Vector2(3.0, 10.0)
const BIRD_REACH: Vector2 = Vector2(12.0, 40.0)
const BIRD_HEIGHT: float = 6.0
const OWL_GAP_SECONDS: Vector2 = Vector2(14.0, 34.0)
const OWL_REACH: Vector2 = Vector2(25.0, 60.0)
const OWL_HEIGHT: float = 9.0
const OWL_UNIT_SIZE: float = 18.0
const STINGER_DB: float = -3.0
## The player's fall lowers the music this much (dB) over FALL_DUCK_SECONDS; waking brings it back
## over FALL_RETURN_SECONDS.
const FALL_DUCK_DB: float = -18.0
const FALL_DUCK_SECONDS: float = 1.0
const FALL_RETURN_SECONDS: float = 2.0

@export_range(-20.0, 0.0, 0.5, "suffix:dB") var combat_music_db: float = -6.0
@export var music_by_mood: Dictionary[Mood, AudioStream] = {}
@export var ambience_by_layer: Dictionary[Layer, AudioStream] = {}
@export var bird_calls: Array[AudioStream] = []
@export var owl_calls: Array[AudioStream] = []
## Acorde orquestral que cai junto com a explosão máxima (ExplosionSpell.MAX_BOOM_ENERGY).
@export var stinger: AudioStream
@export var day_night: DayNightCycle

## Quem ouve (o jogador) e a vila (sem ela, tudo conta como mundo aberto).
var listener: Node3D:
	set = _set_listener
var clearing: WildsClearing
## Quem diz se o jogador está em combate (a música de ação); sem ele, nunca.
var combat: PlayerCombat
## Quanto a trilha abaixa (dB, negativo) enquanto outra música toca por cima: a da taverna.
var interior_duck_db: float = 0.0
## O mesmo para a musicista do coreto (BandstandBard), conforme o jogador chega perto dela.
var street_duck_db: float = 0.0
## The world's music is held still (hold_music): whoever plays a tune in the street stops too.
var is_music_held: bool = false
## Debaixo de um teto fechado (KeepGloom): os pássaros, os grilos e o campo calam, do vento sobra
## INDOOR_WIND, e a música é a da noite a qualquer hora.
var is_indoors: bool = false
var mood: Mood = Mood.TOWN

var _spell_theme: AudioStream
## The last one there was: it is still loud while it dies away.
var _last_theme: AudioStream
var _boss: BossScore = BossScore.new()
var _music_players: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _playing_index: int = 0
var _music_tween: Tween
var _layer_players: Dictionary[Layer, AudioStreamPlayer] = {}
var _layer_weights: Dictionary[Layer, float] = {}
var _layer_targets: Dictionary[Layer, float] = {}
## Onde cada música parou (s), para voltar dali e não do começo.
var _resume_by_stream: Dictionary[AudioStream, float] = {}
var _birds: AmbientCalls = AmbientCalls.new()
var _owls: AmbientCalls = AmbientCalls.new()
var _stinger_player: AudioStreamPlayer = AudioStreamPlayer.new()
## Volume de cada tocador de música no cruzamento (dB), antes do abaixar da explosão.
var _music_fade_db: Array[float] = [SILENT_DB, SILENT_DB]
var _music_sent_db: Array[float] = [SILENT_DB, SILENT_DB]
## Segundos até o acorde (entra junto com a volta da música depois do estrondo); negativo, nenhum.
var _stinger_left: float = -1.0
var _hearing: ExplosionHearing = ExplosionHearing.new()
var _cleave_hearing: CleaveHearing = CleaveHearing.new()
var _fireball_hearing: FireballHearing = FireballHearing.new()
## How far the fall has lowered the music now (dB, 0 or negative).
var _fall_duck_db: float = 0.0
var _fall_tween: Tween


func _ready() -> void:
	add_to_group(GROUP)
	# A música segue tocando com o jogo pausado (inventário aberto), como no Genshin.
	for index in _music_players.size():
		var player: AudioStreamPlayer = _music_players[index]

		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.bus = &"Music"
		player.volume_db = SILENT_DB
		player.finished.connect(_on_music_finished.bind(index))
		add_child(player)

	for layer: Layer in ambience_by_layer:
		_add_layer(layer, ambience_by_layer[layer])

	_add_calls(_birds, bird_calls, BIRD_GAP_SECONDS, BIRD_REACH, BIRD_HEIGHT)
	_owls.unit_size = OWL_UNIT_SIZE
	_add_calls(_owls, owl_calls, OWL_GAP_SECONDS, OWL_REACH, OWL_HEIGHT)
	_stinger_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_stinger_player.bus = &"Music"
	_stinger_player.volume_db = STINGER_DB
	_stinger_player.stream = stinger
	add_child(_stinger_player)
	add_child(_hearing)
	add_child(_cleave_hearing)
	add_child(_fireball_hearing)
	_play_music(music_by_mood.get(mood))


func _process(delta: float) -> void:
	var day_amount: float = 0.0 if is_indoors else _day_amount()
	var is_in_town: bool = _is_in_town() and not is_indoors
	var outside: float = float(not is_in_town and not is_indoors)
	var wanted: Mood

	wanted = mood_for(is_in_town, day_amount, combat != null and combat.is_fighting())

	if wanted != mood:
		mood = wanted

		if _spell_theme == null and not _boss.is_active():
			_play_music(music_by_mood.get(mood))

	_fill_layer_targets(is_in_town, day_amount)
	_fade_layers(_layer_targets, delta)
	_duck_music()
	_count_down_stinger(delta / maxf(Engine.time_scale, ExplosionHearing.MIN_TIME_SCALE))
	_birds.advance(delta, day_amount * outside)
	_owls.advance(delta, (1.0 - day_amount) * outside)


## Clima da música: combate, noite, vila ou, se nada disso, mundo aberto.
static func mood_for(is_in_town: bool, day_amount: float, is_fighting: bool) -> Mood:
	if is_fighting:
		return Mood.BATTLE

	if day_amount < NIGHT_BELOW_DAY_AMOUNT:
		return Mood.NIGHT

	if is_in_town:
		return Mood.TOWN

	return Mood.WILDS


## Peso (0 a 1) de cada camada de ambiente: a vila por dentro dela; fora, o campo de dia e os
## grilos de noite, cruzando com a luz; o vento cheio fora e TOWN_WIND_SHARE dentro dos muros.
static func layer_weights_for(is_in_town: bool, day_amount: float) -> Dictionary[Layer, float]:
	var outside: float = float(not is_in_town)

	return {
		Layer.TOWN: float(is_in_town),
		Layer.MEADOW: outside * day_amount,
		Layer.NIGHT: outside * (1.0 - day_amount),
		Layer.WIND: lerpf(TOWN_WIND_SHARE, 1.0, outside),
	}


## Só a explosão de carga quase cheia (a do estrondo gigante) ganha o acorde orquestral.
static func plays_stinger_for(energy: float) -> bool:
	return energy >= ExplosionSpell.MAX_BOOM_ENERGY


## A legendary spell borrows the same two players. The mood still follows the fight,
## so putting the weapon away returns to the right track even inside a boss arena.
## is_sudden: it comes in at once and from its beginning, for a theme that goes with the gesture.
func spell_theme(theme: AudioStream, is_sudden: bool = false) -> void:
	if _spell_theme == theme:
		return

	_spell_theme = theme

	if theme != null:
		_last_theme = theme

	if is_sudden and theme != null:
		_break_in(theme)
	else:
		_play_music(theme if theme != null else _boss.desired(music_by_mood.get(mood)))


## Starts a boss theme from 0 s (opening), replacing world music without overlap.
func start_boss_music(stream: AudioStream, gain: float = 1.0) -> void:
	_boss.start(self, stream, gain)


## Escalates an active boss theme (phase 3 climax), keeping sync when already past sync_from.
func shift_boss_music(stream: AudioStream, sync_from: float = 0.0) -> void:
	_boss.shift(self, stream, sync_from)


## Ends the boss theme: plays a one-shot victory coda, silences on fall until wake, or restores.
func stop_boss_music(coda: AudioStream = null, is_fall: bool = false) -> void:
	_boss.stop(self, coda, is_fall)


## Segura a música do mundo parada no ponto (a loja toca a dela) e a solta de onde parou.
func hold_music(is_held: bool) -> void:
	is_music_held = is_held

	for player in _music_players:
		player.stream_paused = is_held


## The player fell (is_down) or woke: the music goes down under the fall and comes back after.
func duck_for_fall(is_down: bool) -> void:
	if _fall_tween != null:
		_fall_tween.kill()

	_fall_tween = create_tween()
	_fall_tween.tween_property(
		self,
		"_fall_duck_db",
		FALL_DUCK_DB if is_down else 0.0,
		FALL_DUCK_SECONDS if is_down else FALL_RETURN_SECONDS
	)

	if not is_down:
		_boss.wake(self)


## How far the fall has lowered the music now (dB).
func fall_duck_db() -> float:
	return _fall_duck_db


## Liga o acorde do estrondo e o abafado das magias de quem conjura.
func listen_to_spells(caster: SpellCaster) -> void:
	if caster.explosion_spell != null:
		caster.explosion_spell.blasted.connect(_on_explosion_blasted)
		_hearing.listen_to(caster.explosion_spell)

	if caster.dragon_spell != null:
		caster.dragon_spell.blasted.connect(_on_explosion_blasted)
		_hearing.listen_to(caster.dragon_spell)

	if caster.cleave_spell != null:
		_cleave_hearing.listen_to(caster.cleave_spell)

	if caster.fireball_spell != null:
		_fireball_hearing.listen_to(caster.fireball_spell)


## Quem cuida do silêncio e do abafado da explosão.
func hearing() -> ExplosionHearing:
	return _hearing


## Segundos até o acorde do estrondo entrar (negativo: nenhum esperando).
func stinger_wait() -> float:
	return _stinger_left


func _on_explosion_blasted(impact: Impact) -> void:
	if not plays_stinger_for(impact.energy) or stinger == null:
		return

	_stinger_left = ExplosionHearing.MUSIC_RETURN_DELAY_SECONDS


func _set_listener(value: Node3D) -> void:
	listener = value
	_birds.listener = value
	_owls.listener = value


func _day_amount() -> float:
	if day_night == null:
		return 1.0

	return DayNightCycle.day_amount_for(SkyClock.sun_direction(day_night.time_of_day()).y)


## Na vila da clareira ou em qualquer outra cidade segura do andar (PlayerCombat sabe de todas).
func _is_in_town() -> bool:
	if combat != null and combat.is_in_town:
		return true

	if listener == null or clearing == null:
		return listener == null

	return clearing.is_excluded(listener.global_position.x, listener.global_position.z)


## Apaga a que toca e só então entra stream no tocador livre, de onde ela tinha parado; sem
## música para o clima, só apaga. Os dois tocadores nunca soam juntos.
func _play_music(
	stream: AudioStream,
	fade_out_seconds: float = -1.0,
	fade_in_seconds: float = MUSIC_FADE_IN_SECONDS
) -> void:
	var leaving_index: int = _playing_index
	var entering: AudioStreamPlayer = _music_players[1 - leaving_index]
	var base_out: float = (
		fade_out_seconds
		if fade_out_seconds >= 0.0
		else (THEME_OUT_SECONDS if _is_theme(leaving_index) else MUSIC_FADE_OUT_SECONDS)
	)

	if _music_tween != null:
		_music_tween.kill()

	# Um tocador ainda entrando quando o clima troca de novo some na hora.
	_silence(1 - leaving_index)
	_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_method(
		_set_music_fade.bind(leaving_index),
		_music_fade_db[leaving_index],
		SILENT_DB,
		base_out * inverse_lerp(SILENT_DB, MUSIC_DB, _music_fade_db[leaving_index])
	)
	_music_tween.tween_callback(_silence.bind(leaving_index))

	if stream == null:
		return

	_playing_index = 1 - leaving_index
	_music_tween.tween_callback(_enter_music.bind(entering, stream))
	_music_tween.tween_method(
		_set_music_fade.bind(_playing_index), SILENT_DB, MUSIC_DB, fade_in_seconds
	)


func _break_in(stream: AudioStream) -> void:
	var leaving_index: int = _playing_index

	if _music_tween != null:
		_music_tween.kill()

	_playing_index = 1 - leaving_index
	_silence(_playing_index)
	_resume_by_stream.erase(stream)
	_enter_music(_music_players[_playing_index], stream)
	_set_music_fade(MUSIC_DB, _playing_index)
	_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_method(
		_set_music_fade.bind(leaving_index),
		_music_fade_db[leaving_index],
		SILENT_DB,
		SUDDEN_FADE_SECONDS
	)
	_music_tween.tween_callback(_silence.bind(leaving_index))


func _enter_music(player: AudioStreamPlayer, stream: AudioStream) -> void:
	player.stream = stream
	player.play(_boss.entry_position(stream, _resume_by_stream.get(stream, 0.0)))
	player.stream_paused = is_music_held


## Para o tocador guardando onde a música dele parou.
func _silence(index: int) -> void:
	var player: AudioStreamPlayer = _music_players[index]

	if player.playing and player.stream != null:
		_resume_by_stream[player.stream] = player.get_playback_position()

	player.stop()
	_set_music_fade(SILENT_DB, index)


func _is_theme(index: int) -> bool:
	return _last_theme != null and _music_players[index].stream == _last_theme


func _on_music_finished(index: int) -> void:
	_boss.on_finished(self, index)


func _music_offset(index: int) -> float:
	var own_db: float = (
		BossScore.MUSIC_OFFSET_DB
		if _boss.track != null
		else (combat_music_db if mood == Mood.BATTLE else 0.0)
	)

	if _is_theme(index):
		own_db = THEME_DB
	elif _boss.track != null and _music_players[index].stream == _boss.track:
		own_db += _boss.gain_db

	return _hearing.music_duck_db() + interior_duck_db + street_duck_db + _fall_duck_db + own_db


func _set_music_fade(volume_db: float, index: int) -> void:
	var ducked_db: float = maxf(volume_db + _music_offset(index), SILENT_DB)

	_music_fade_db[index] = volume_db

	if ducked_db != _music_sent_db[index]:
		_music_sent_db[index] = ducked_db
		_music_players[index].volume_db = ducked_db


## A música segue o abaixar da explosão a cada quadro (o cruzamento só mexe no próprio volume).
func _duck_music() -> void:
	for index in _music_players.size():
		var ducked_db: float = maxf(_music_fade_db[index] + _music_offset(index), SILENT_DB)

		if ducked_db != _music_sent_db[index]:
			_music_sent_db[index] = ducked_db
			_music_players[index].volume_db = ducked_db


func _count_down_stinger(real_delta: float) -> void:
	if _stinger_left < 0.0:
		return

	_stinger_left -= real_delta

	if _stinger_left < 0.0:
		_stinger_player.play()


func _add_layer(layer: Layer, stream: AudioStream) -> void:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()

	player.stream = stream
	player.bus = &"Ambient"
	player.volume_db = SILENT_DB
	player.autoplay = true
	add_child(player)
	_layer_players[layer] = player
	_layer_weights[layer] = 0.0


func _fill_layer_targets(is_in_town: bool, day_amount: float) -> void:
	var outside: float = float(not is_in_town and not is_indoors)

	_layer_targets[Layer.TOWN] = float(is_in_town)
	_layer_targets[Layer.MEADOW] = outside * day_amount
	_layer_targets[Layer.NIGHT] = outside * (1.0 - day_amount)
	_layer_targets[Layer.WIND] = (
		INDOOR_WIND if is_indoors else lerpf(TOWN_WIND_SHARE, 1.0, outside)
	)


func _fade_layers(targets: Dictionary[Layer, float], delta: float) -> void:
	for layer: Layer in _layer_players:
		var current: float = _layer_weights[layer]
		var weight: float = move_toward(current, targets[layer], LAYER_FADE_PER_SECOND * delta)

		if weight == current:
			continue

		_layer_weights[layer] = weight
		_layer_players[layer].volume_db = lerpf(SILENT_DB, LAYER_DB, sqrt(weight))


func _add_calls(
	calls: AmbientCalls, streams: Array[AudioStream], gap: Vector2, reach: Vector2, lift: float
) -> void:
	calls.calls = streams
	calls.gap_seconds = gap
	calls.reach = reach
	calls.height = lift
	add_child(calls)
