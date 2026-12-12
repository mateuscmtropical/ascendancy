class_name Soundscape
extends Node
## Trilha e ambiente do mundo, escolhidos por onde o jogador está e pela hora: dentro da vila toca a
## música e o burburinho dela; no mundo aberto, a música de exploração com vento, pássaros e cantos
## soltos de dia, grilos e coruja à noite, e vento sempre (fraco dentro dos muros); logo depois de
## uma magia, a música de luta, e quando a explosão máxima cai, o acorde orquestral por cima dela.
## As músicas trocam por um cruzamento lento entre dois tocadores; as camadas de ambiente sobem e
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
## Quanto a música de luta segue tocando depois da última magia.
const BATTLE_SECONDS: float = 25.0
const MUSIC_FADE_SECONDS: float = 4.0
const MUSIC_DB: float = -12.0
const SILENT_DB: float = -60.0
## Quanto o volume das camadas de ambiente anda por segundo rumo ao alvo (0 a 1 da camada).
const LAYER_FADE_PER_SECOND: float = 0.4
const LAYER_DB: float = -14.0
## Quanto do vento passa por cima dos muros da vila.
const TOWN_WIND_SHARE: float = 0.3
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
## Quanto a trilha abaixa (dB, negativo) enquanto outra música toca por cima: a da taverna.
var interior_duck_db: float = 0.0
var mood: Mood = Mood.TOWN

var _music_players: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _playing_index: int = 0
var _music_tween: Tween
var _layer_players: Dictionary[Layer, AudioStreamPlayer] = {}
var _layer_weights: Dictionary[Layer, float] = {}
var _battle_left: float = 0.0
var _birds: AmbientCalls = AmbientCalls.new()
var _owls: AmbientCalls = AmbientCalls.new()
var _stinger_player: AudioStreamPlayer = AudioStreamPlayer.new()
## Volume de cada tocador de música no cruzamento (dB), antes do abaixar da explosão.
var _music_fade_db: Array[float] = [SILENT_DB, SILENT_DB]
## Segundos até o acorde (entra junto com a volta da música depois do estrondo); negativo, nenhum.
var _stinger_left: float = -1.0
var _hearing: ExplosionHearing = ExplosionHearing.new()
var _cleave_hearing: CleaveHearing = CleaveHearing.new()


func _ready() -> void:
	add_to_group(GROUP)
	# A música segue tocando com o jogo pausado (inventário aberto), como no Genshin.
	for player in _music_players:
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.bus = &"Music"
		player.volume_db = SILENT_DB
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
	_play_music(music_by_mood.get(mood))


func _process(delta: float) -> void:
	var day_amount: float = _day_amount()
	var is_in_town: bool = _is_in_town()
	var outside: float = float(not is_in_town)
	var wanted: Mood

	_battle_left = maxf(_battle_left - delta, 0.0)
	wanted = mood_for(is_in_town, day_amount, _battle_left > 0.0)

	if wanted != mood:
		mood = wanted
		_play_music(music_by_mood.get(mood))

	_fade_layers(layer_weights_for(is_in_town, day_amount), delta)
	_duck_music()
	_count_down_stinger(delta / maxf(Engine.time_scale, ExplosionHearing.MIN_TIME_SCALE))
	_birds.advance(delta, day_amount * outside)
	_owls.advance(delta, (1.0 - day_amount) * outside)


## Clima da música: luta se houve magia há pouco, noite, vila ou, se nada disso, mundo aberto.
static func mood_for(is_in_town: bool, day_amount: float, is_fighting: bool) -> Mood:
	var wanted: Dictionary[Mood, bool] = {
		Mood.BATTLE: is_fighting,
		Mood.NIGHT: day_amount < NIGHT_BELOW_DAY_AMOUNT,
		Mood.TOWN: is_in_town,
	}

	for candidate in MOOD_PRIORITY:
		if wanted[candidate]:
			return candidate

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


## Segura a música do mundo parada no ponto (a loja toca a dela) e a solta de onde parou.
func hold_music(is_held: bool) -> void:
	for player in _music_players:
		player.stream_paused = is_held


## Liga a música de luta às magias de quem conjura: cada disparo renova o tempo dela.
func listen_to_spells(caster: SpellCaster) -> void:
	var spells: Array[Node] = [caster.explosion_spell, caster.cleave_spell, caster.fireball_spell]

	for spell in spells:
		if spell != null:
			spell.released.connect(_on_spell_released)

	if caster.explosion_spell != null:
		caster.explosion_spell.blasted.connect(_on_explosion_blasted)
		_hearing.listen_to(caster.explosion_spell)

	if caster.cleave_spell != null:
		_cleave_hearing.listen_to(caster.cleave_spell)


## Quem cuida do silêncio e do abafado da explosão.
func hearing() -> ExplosionHearing:
	return _hearing


## Segundos até o acorde do estrondo entrar (negativo: nenhum esperando).
func stinger_wait() -> float:
	return _stinger_left


func _on_spell_released(_energy: float) -> void:
	_battle_left = BATTLE_SECONDS


func _on_explosion_blasted(impact: Impact) -> void:
	if not plays_stinger_for(impact.energy) or stinger == null:
		return

	_battle_left = BATTLE_SECONDS
	_stinger_left = ExplosionHearing.MUSIC_RETURN_DELAY_SECONDS


func _set_listener(value: Node3D) -> void:
	listener = value
	_birds.listener = value
	_owls.listener = value


func _day_amount() -> float:
	if day_night == null:
		return 1.0

	return DayNightCycle.day_amount_for(SkyClock.sun_direction(day_night.time_of_day()).y)


func _is_in_town() -> bool:
	if listener == null or clearing == null:
		return listener == null

	return clearing.is_excluded(listener.global_position.x, listener.global_position.z)


## Cruza para stream no tocador livre; sem música para o clima, só apaga a que toca.
func _play_music(stream: AudioStream) -> void:
	var leaving: AudioStreamPlayer = _music_players[_playing_index]
	var entering: AudioStreamPlayer = _music_players[1 - _playing_index]

	if _music_tween != null:
		_music_tween.kill()

	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_method(
		_set_music_fade.bind(_playing_index),
		_music_fade_db[_playing_index],
		SILENT_DB,
		MUSIC_FADE_SECONDS
	)
	_music_tween.chain().tween_callback(leaving.stop)

	if stream == null:
		return

	_playing_index = 1 - _playing_index
	entering.stream = stream
	_set_music_fade(SILENT_DB, _playing_index)
	entering.play()
	_music_tween.tween_method(
		_set_music_fade.bind(_playing_index), SILENT_DB, MUSIC_DB, MUSIC_FADE_SECONDS
	)


func _set_music_fade(volume_db: float, index: int) -> void:
	_music_fade_db[index] = volume_db
	_music_players[index].volume_db = maxf(
		volume_db + _hearing.music_duck_db() + interior_duck_db, SILENT_DB
	)


## A música segue o abaixar da explosão a cada quadro (o cruzamento só mexe no próprio volume).
func _duck_music() -> void:
	for index in _music_players.size():
		_set_music_fade(_music_fade_db[index], index)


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


func _fade_layers(targets: Dictionary[Layer, float], delta: float) -> void:
	for layer: Layer in _layer_players:
		var weight: float = move_toward(
			_layer_weights[layer], targets[layer], LAYER_FADE_PER_SECOND * delta
		)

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
