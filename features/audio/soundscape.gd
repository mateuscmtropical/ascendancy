class_name Soundscape
extends Node
## Trilha e ambiente do mundo, escolhidos por onde o jogador está e pela hora: dentro da vila toca a
## música e o burburinho dela; no mundo aberto, a música de exploração com vento, pássaros e cantos
## soltos de dia, e grilos à noite; logo depois de uma magia, a música de luta. As músicas trocam
## por um cruzamento lento entre dois tocadores; as camadas de ambiente sobem e descem sozinhas.

enum Mood { TOWN, WILDS, NIGHT, BATTLE }
enum Layer { TOWN, MEADOW, NIGHT }

## Quem ganha quando vale mais de um clima, do mais forte ao mais fraco (WILDS é o que sobra).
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
## Intervalo entre dois cantos de pássaro soltos, em segundos, e a volta em que soam (metros).
const BIRD_GAP_SECONDS: Vector2 = Vector2(3.0, 10.0)
const BIRD_REACH: Vector2 = Vector2(12.0, 40.0)
const BIRD_HEIGHT: float = 6.0

@export var music_by_mood: Dictionary[Mood, AudioStream] = {}
@export var ambience_by_layer: Dictionary[Layer, AudioStream] = {}
@export var bird_calls: Array[AudioStream] = []
@export var day_night: DayNightCycle

## Quem ouve (o jogador) e a vila (sem ela, tudo conta como mundo aberto).
var listener: Node3D
var clearing: WildsClearing
var mood: Mood = Mood.TOWN

var _music_players: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _playing_index: int = 0
var _music_tween: Tween
var _layer_players: Dictionary[Layer, AudioStreamPlayer] = {}
var _layer_weights: Dictionary[Layer, float] = {}
var _battle_left: float = 0.0
var _bird_wait: float = 0.0
var _bird_player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	for player in _music_players:
		player.bus = &"Music"
		player.volume_db = SILENT_DB
		add_child(player)

	for layer: Layer in ambience_by_layer:
		_add_layer(layer, ambience_by_layer[layer])

	_bird_player.bus = &"Ambient"
	_bird_player.unit_size = 10.0
	_bird_player.max_polyphony = 3
	add_child(_bird_player)
	_random.randomize()
	_bird_wait = _random.randf_range(BIRD_GAP_SECONDS.x, BIRD_GAP_SECONDS.y)
	_play_music(music_by_mood.get(mood))


func _process(delta: float) -> void:
	var day_amount: float = _day_amount()
	var is_in_town: bool = _is_in_town()
	var wanted: Mood

	_battle_left = maxf(_battle_left - delta, 0.0)
	wanted = mood_for(is_in_town, day_amount, _battle_left > 0.0)

	if wanted != mood:
		mood = wanted
		_play_music(music_by_mood.get(mood))

	_fade_layers(layer_weights_for(is_in_town, day_amount), delta)
	_call_birds(delta, day_amount * float(not is_in_town))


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
## grilos de noite, cruzando com a luz.
static func layer_weights_for(is_in_town: bool, day_amount: float) -> Dictionary[Layer, float]:
	var outside: float = float(not is_in_town)

	return {
		Layer.TOWN: float(is_in_town),
		Layer.MEADOW: outside * day_amount,
		Layer.NIGHT: outside * (1.0 - day_amount),
	}


## Liga a música de luta às magias de quem conjura: cada disparo renova o tempo dela.
func listen_to_spells(caster: SpellCaster) -> void:
	var spells: Array[Node] = [caster.explosion_spell, caster.cleave_spell, caster.fireball_spell]

	for spell in spells:
		if spell != null:
			spell.released.connect(_on_spell_released)


func _on_spell_released(_energy: float) -> void:
	_battle_left = BATTLE_SECONDS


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
	_music_tween.tween_property(leaving, "volume_db", SILENT_DB, MUSIC_FADE_SECONDS)
	_music_tween.chain().tween_callback(leaving.stop)

	if stream == null:
		return

	_playing_index = 1 - _playing_index
	entering.stream = stream
	entering.volume_db = SILENT_DB
	entering.play()
	_music_tween.tween_property(entering, "volume_db", MUSIC_DB, MUSIC_FADE_SECONDS)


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


## Canto de pássaro solto em volta de quem ouve, mais frequente quanto mais claro e mais campo.
func _call_birds(delta: float, chance: float) -> void:
	var angle: float = _random.randf() * TAU
	var reach: float = _random.randf_range(BIRD_REACH.x, BIRD_REACH.y)

	_bird_wait -= delta * chance

	if _bird_wait > 0.0 or bird_calls.is_empty() or listener == null:
		return

	_bird_wait = _random.randf_range(BIRD_GAP_SECONDS.x, BIRD_GAP_SECONDS.y)
	_bird_player.global_position = (
		listener.global_position + Vector3(cos(angle) * reach, BIRD_HEIGHT, sin(angle) * reach)
	)
	_bird_player.stream = bird_calls[_random.randi() % bird_calls.size()]
	_bird_player.pitch_scale = _random.randf_range(0.92, 1.08)
	_bird_player.play()
