class_name ExplosionHearing
extends Node
## Como a explosão (e o dragão) de quem conjura chega ao ouvido. Na carga a música e o ambiente
## somem aos poucos (pouco na carga fraca, até o silêncio perto da cheia); soltou a carga cheia,
## depois de HUSH_START_SECONDS tudo emudece até o estrondo (carga menor só abaixa); no estrondo o
## ouvido "estoura": o resto do mundo passa por um passa-baixa que abre devagar (de MUFFLE_START_HZ
## até aberto em MUFFLE_SECONDS na carga cheia; mais curto e mais aberto nas menores), um apito
## (TINNITUS_SOUND) toca por cima, e a música só volta depois de MUSIC_RETURN_DELAY_SECONDS. O
## estrondo e o apito tocam no barramento BLAST_BUS (criado aqui, segue o volume de Efeitos), fora
## do silêncio e do abafado. Os efeitos entram nos barramentos em tempo de execução
## (AudioServer.add_bus_effect) e saem quando voltam ao normal: o default_bus_layout.tres não muda.
## Tudo corre no tempo dos quadros sem a escala do Engine.time_scale: a parada do estrondo
## (SpellCaster.HIT_STOP_*) não estica o silêncio, e o Movie Maker segue o relógio do jogo.

enum Phase { IDLE, CHARGING, RELEASED, BLASTED, FIZZLED }

const BLAST_BUS: StringName = &"Blast"
const EFFECTS_BUS: StringName = &"Effects"
const AMBIENT_BUS: StringName = &"Ambient"
const MUSIC_BUS: StringName = &"Music"
## Barramentos que emudecem no silêncio e passam pelo abafado.
const HEARD_BUSES: Array[StringName] = [&"Ambient", &"Effects", &"Music"]
## Abaixar da música e do ambiente na carga: DUCK_FLOOR_DB × carga^DUCK_CURVE (começa devagar e
## chega ao silêncio só perto da carga cheia).
const DUCK_FLOOR_DB: float = -60.0
const DUCK_CURVE: float = 2.5
## O piso do AudioEffectAmplify: silêncio digital.
const SILENT_DB: float = -80.0
## Abaixo disso (dB) o efeito sai do barramento.
const NEUTRAL_DB: float = -0.05
## Silêncio depois de soltar: de HUSH_START_SECONDS até o estrondo (ExplosionSpell.HUSH_SECONDS).
## Carga menor que a cheia só abaixa, até HUSH_DIP_DB perto dela.
const HUSH_START_SECONDS: float = 0.2
const HUSH_DIP_DB: float = -12.0
## Se o estrondo não vier (a magia sumiu no meio), o som volta mesmo assim, este tanto depois da
## hora dele.
const RELEASE_TIMEOUT_SECONDS: float = 1.1
## Volta dos outros efeitos que a magia abaixou (AreaSpell.world_dip_db), depois do estrondo.
const DIP_RETURN_SECONDS: float = 2.5
## Volta do som depois de cancelar ou apagar a carga.
const FIZZLE_RETURN_SECONDS: float = 1.0
## Volta do ambiente depois do estrondo (já pelo abafado) e da música (só depois do atraso, na
## carga cheia; nas menores já no estrondo).
const AMBIENT_RETURN_SECONDS: float = 3.0
const MUSIC_RETURN_DELAY_SECONDS: float = 5.0
const MUSIC_RETURN_SECONDS: float = 3.0
## Passa-baixa do estrondo: corte em escala log de start até OPEN_HZ, pela fração do tempo elevada a
## MUFFLE_CURVE (devagar no começo, rápido no fim). Na carga cheia começa em MUFFLE_START_HZ e abre
## em MUFFLE_SECONDS; abaixo dela vai de WEAK_MUFFLE_START_HZ (fraca) a STRONG_MUFFLE_START_HZ e de
## WEAK_MUFFLE_SECONDS a STRONG_MUFFLE_SECONDS pela força.
const MUFFLE_START_HZ: float = 600.0
const MUFFLE_SECONDS: float = 8.0
const WEAK_MUFFLE_START_HZ: float = 8000.0
const STRONG_MUFFLE_START_HZ: float = 2000.0
const WEAK_MUFFLE_SECONDS: float = 0.8
const STRONG_MUFFLE_SECONDS: float = 2.0
const OPEN_HZ: float = 20000.0
const MUFFLE_CURVE: float = 1.5
const MUFFLE_RESONANCE: float = 0.4
## Apito de ouvido, só na carga cheia: entra TINNITUS_DELAY_SECONDS depois do estrondo.
const TINNITUS_SOUND: AudioStream = preload("res://art/audio/explosion_tinnitus.wav")
const TINNITUS_DELAY_SECONDS: float = 0.3
const TINNITUS_VOLUME_DB: float = -6.0
## Engine.time_scale abaixo disso conta como este (a conta divide por ele).
const MIN_TIME_SCALE: float = 0.001

var phase: Phase = Phase.IDLE

var _spell: AreaSpell
var _clock: float = 0.0
var _energy: float = 0.0
## Abaixar no instante em que a carga acabou (soltou ou apagou), de onde o som volta.
var _held_duck_db: float = 0.0
## O mesmo com o que a magia abaixou dos outros efeitos.
var _held_dip_db: float = 0.0
var _held_ambient_db: float = 0.0
var _ambient_duck_db: float = 0.0
var _music_duck_db: float = 0.0
var _hush_db: float = 0.0
var _muffle_clock: float = 0.0
var _muffle_energy: float = 0.0
var _is_muffling: bool = false
var _cutoff_hz: float = OPEN_HZ
var _tinnitus_left: float = -1.0
var _tinnitus_player: AudioStreamPlayer = AudioStreamPlayer.new()
var _amplifiers: Dictionary[StringName, AudioEffectAmplify] = {}
var _filters: Dictionary[StringName, AudioEffectLowPassFilter] = {}
## Efeitos que estão num barramento agora (sem procurar no AudioServer a cada quadro).
var _attached: Dictionary[AudioEffect, bool] = {}
var _bus_indices: Dictionary[StringName, int] = {}
var _blast_bus_index: int = -1
var _effects_bus_index: int = -1
var _last_effects_db: float = INF
var _last_effects_muted: bool = false
var _has_synced_effects: bool = false
var _levels_by_phase: Dictionary[Phase, Callable] = {
	Phase.IDLE: _idle_levels,
	Phase.CHARGING: _charging_levels,
	Phase.RELEASED: _released_levels,
	Phase.BLASTED: _blasted_levels,
	Phase.FIZZLED: _fizzled_levels,
}


func _ready() -> void:
	_ensure_blast_bus()
	_blast_bus_index = AudioServer.get_bus_index(BLAST_BUS)
	_effects_bus_index = AudioServer.get_bus_index(EFFECTS_BUS)

	for bus in HEARD_BUSES:
		_amplifiers[bus] = AudioEffectAmplify.new()
		_filters[bus] = _new_muffle_filter()
		_bus_indices[bus] = AudioServer.get_bus_index(bus)

	_tinnitus_player.stream = TINNITUS_SOUND
	_tinnitus_player.bus = boom_bus()
	_tinnitus_player.volume_db = TINNITUS_VOLUME_DB
	add_child(_tinnitus_player)
	GameSettings.setting_changed.connect(_on_setting_changed)
	_follow_effects_volume()
	set_process(false)


func _process(delta: float) -> void:
	if _is_quiet():
		_follow_effects_volume()
		set_process(false)

		return

	var real_delta: float = delta / maxf(Engine.time_scale, MIN_TIME_SCALE)
	var levels: Callable = _levels_by_phase[phase]

	_clock += delta if _is_far_from_blow() else real_delta
	levels.call()
	_advance_muffle(real_delta)
	_advance_tinnitus(real_delta)
	_apply_to_buses()
	_follow_effects_volume()

	if _is_quiet():
		set_process(false)


func _exit_tree() -> void:
	for bus in _amplifiers:
		_detach(bus, _amplifiers[bus])
		_detach(bus, _filters[bus])


## Barramento do estrondo e do apito: o próprio, se existir; senão o de Efeitos.
static func boom_bus() -> StringName:
	return BLAST_BUS if AudioServer.get_bus_index(BLAST_BUS) >= 0 else EFFECTS_BUS


## Quanto a música e o ambiente abaixam (dB) com a carga de 0 a 1.
static func duck_db_for(charge_ratio: float) -> float:
	return DUCK_FLOOR_DB * pow(clampf(charge_ratio, 0.0, 1.0), DUCK_CURVE)


## Força da explosão de 0 (a mais fraca) a 1 (a do estrondo gigante,
## ExplosionSpell.MAX_BOOM_ENERGY).
static func strength_for(energy: float) -> float:
	return clampf(
		inverse_lerp(ExplosionSpell.MIN_ENERGY, ExplosionSpell.MAX_BOOM_ENERGY, energy), 0.0, 1.0
	)


static func is_full(energy: float) -> bool:
	return energy >= ExplosionSpell.MAX_BOOM_ENERGY


## Quanto tudo abaixa (dB) seconds depois de soltar, até o estrondo: nada antes de
## HUSH_START_SECONDS; depois, silêncio na carga cheia ou só um abaixar nas menores.
static func hush_db_at(seconds_since_release: float, energy: float) -> float:
	if seconds_since_release < HUSH_START_SECONDS:
		return 0.0

	if is_full(energy):
		return SILENT_DB

	return HUSH_DIP_DB * strength_for(energy)


## Quanto dura o abafado depois do estrondo dessa energia.
static func muffle_seconds_for(energy: float) -> float:
	if is_full(energy):
		return MUFFLE_SECONDS

	return lerpf(WEAK_MUFFLE_SECONDS, STRONG_MUFFLE_SECONDS, strength_for(energy))


## Corte do passa-baixa (Hz) seconds depois do estrondo dessa energia; OPEN_HZ quando abriu.
static func muffle_cutoff_at(seconds_since_blast: float, energy: float) -> float:
	var start_hz: float = MUFFLE_START_HZ
	var share: float = clampf(seconds_since_blast / muffle_seconds_for(energy), 0.0, 1.0)

	if not is_full(energy):
		start_hz = lerpf(WEAK_MUFFLE_START_HZ, STRONG_MUFFLE_START_HZ, strength_for(energy))

	return start_hz * pow(OPEN_HZ / start_hz, pow(share, MUFFLE_CURVE))


## Abaixar que volta a zero em seconds de return_seconds, depois de delay (devagar no começo).
static func returning_db(
	held_db: float, seconds: float, return_seconds: float, delay: float = 0.0
) -> float:
	var share: float = clampf((seconds - delay) / return_seconds, 0.0, 1.0)

	return held_db * (1.0 - share) * (1.0 - share)


## Abaixar da música seconds depois do estrondo: na carga cheia segura até
## MUSIC_RETURN_DELAY_SECONDS e volta em MUSIC_RETURN_SECONDS.
static func music_db_after_blast(held_db: float, seconds: float, energy: float) -> float:
	var delay: float = MUSIC_RETURN_DELAY_SECONDS if is_full(energy) else 0.0

	return returning_db(held_db, seconds, MUSIC_RETURN_SECONDS, delay)


## Passa a ouvir a explosão de quem conjura.
func listen_to(spell: AreaSpell) -> void:
	_spell = spell
	spell.charge_started.connect(_on_charge_started.bind(spell))
	spell.released.connect(_on_released)
	spell.fizzled.connect(_on_fizzled)
	spell.blasted.connect(_on_blasted)


## O voo até perto do estouro anda no tempo do jogo: a roda de itens, que o deixa lento, não adianta
## o silêncio.
func _is_far_from_blow() -> bool:
	return (
		phase == Phase.RELEASED and _clock < _spell.flight_seconds() - ExplosionSpell.HUSH_SECONDS
	)


## Abaixar (dB) que a música soma ao volume dela agora: o Soundscape aplica nos tocadores, para o
## acorde do estrondo, no mesmo barramento, não abaixar junto.
func music_duck_db() -> float:
	return _music_duck_db


## Volume (dB) somado agora ao barramento de ambiente (abaixar da carga e silêncio).
func ambient_db() -> float:
	return maxf(_ambient_duck_db + _hush_db, SILENT_DB)


func effects_db() -> float:
	return _hush_db


## Corte do abafado agora (OPEN_HZ quando não há).
func cutoff_hz() -> float:
	return _cutoff_hz


func is_muffling() -> bool:
	return _is_muffling


func _on_charge_started(spell: AreaSpell) -> void:
	_spell = spell
	# O que a magia de antes ainda abaixava segue voltando por baixo desta carga.
	_held_duck_db = _music_duck_db
	_held_ambient_db = _ambient_duck_db
	_held_dip_db = _hush_db
	_enter(Phase.CHARGING)


func _on_released(energy: float) -> void:
	_energy = energy
	_held_duck_db = duck_db_for(_spell.charge_ratio())
	_enter(Phase.RELEASED)


func _on_fizzled() -> void:
	_held_duck_db = _music_duck_db
	_held_dip_db = _hush_db
	_enter(Phase.FIZZLED)


func _on_blasted(impact: Impact) -> void:
	_energy = impact.energy
	_held_dip_db = _spell.world_dip_db() if _spell != null else 0.0
	_enter(Phase.BLASTED)
	_hush_db = 0.0
	_muffle_clock = 0.0
	_muffle_energy = impact.energy
	_is_muffling = true
	_tinnitus_left = TINNITUS_DELAY_SECONDS if is_full(impact.energy) else -1.0


func _enter(next: Phase) -> void:
	phase = next
	_clock = 0.0

	if next != Phase.IDLE:
		set_process(true)


func _is_quiet() -> bool:
	return phase == Phase.IDLE and not _is_muffling and _tinnitus_left < 0.0 and _attached.is_empty()


func _on_setting_changed(setting: GameSettings.Setting) -> void:
	if setting == GameSettings.Setting.EFFECTS_VOLUME:
		_follow_effects_volume()


func _idle_levels() -> void:
	_ambient_duck_db = 0.0
	_music_duck_db = 0.0
	_hush_db = 0.0


func _charging_levels() -> void:
	var ratio: float = _spell.charge_ratio() if _spell != null else 0.0

	var duck_db: float = duck_db_for(ratio)
	var dip_db: float = _spell.world_dip_db() if _spell != null else 0.0

	_ambient_duck_db = minf(duck_db, returning_db(_held_ambient_db, _clock, AMBIENT_RETURN_SECONDS))
	_music_duck_db = minf(duck_db, returning_db(_held_duck_db, _clock, MUSIC_RETURN_SECONDS))
	_hush_db = minf(dip_db, returning_db(_held_dip_db, _clock, DIP_RETURN_SECONDS))


func _released_levels() -> void:
	_ambient_duck_db = _held_duck_db
	_music_duck_db = _held_duck_db
	_hush_db = minf(
		_spell.world_dip_db(),
		hush_db_at(_clock + ExplosionSpell.HUSH_SECONDS - _spell.flight_seconds(), _energy)
	)

	if _clock > _spell.flight_seconds() + RELEASE_TIMEOUT_SECONDS:
		_on_fizzled()


func _blasted_levels() -> void:
	_ambient_duck_db = returning_db(_held_duck_db, _clock, AMBIENT_RETURN_SECONDS)
	_music_duck_db = music_db_after_blast(_held_duck_db, _clock, _energy)
	_hush_db = returning_db(_held_dip_db, _clock, DIP_RETURN_SECONDS)

	if _music_duck_db == 0.0 and _ambient_duck_db == 0.0:
		_enter(Phase.IDLE)


func _fizzled_levels() -> void:
	_ambient_duck_db = returning_db(_held_duck_db, _clock, FIZZLE_RETURN_SECONDS)
	_music_duck_db = _ambient_duck_db
	_hush_db = returning_db(_held_dip_db, _clock, FIZZLE_RETURN_SECONDS)

	if _clock >= FIZZLE_RETURN_SECONDS:
		_enter(Phase.IDLE)


func _advance_muffle(real_delta: float) -> void:
	if not _is_muffling:
		return

	_muffle_clock += real_delta
	_cutoff_hz = muffle_cutoff_at(_muffle_clock, _muffle_energy)
	_is_muffling = _muffle_clock < muffle_seconds_for(_muffle_energy)

	if not _is_muffling:
		_cutoff_hz = OPEN_HZ


func _advance_tinnitus(real_delta: float) -> void:
	if _tinnitus_left < 0.0:
		return

	_tinnitus_left -= real_delta

	if _tinnitus_left < 0.0:
		_tinnitus_player.bus = boom_bus()
		_tinnitus_player.play()


func _apply_to_buses() -> void:
	_set_amplifier(AMBIENT_BUS, ambient_db())
	_set_amplifier(EFFECTS_BUS, _hush_db)
	_set_amplifier(MUSIC_BUS, _hush_db)

	for bus in _filters:
		_set_filter(bus)


func _set_amplifier(bus: StringName, volume_db: float) -> void:
	var amplifier: AudioEffectAmplify = _amplifiers[bus]

	if volume_db > NEUTRAL_DB:
		_detach(bus, amplifier)

		return

	amplifier.volume_db = volume_db
	_attach(bus, amplifier)


func _set_filter(bus: StringName) -> void:
	var filter: AudioEffectLowPassFilter = _filters[bus]

	if not _is_muffling:
		_detach(bus, filter)

		return

	filter.cutoff_hz = _cutoff_hz
	_attach(bus, filter)


func _attach(bus: StringName, effect: AudioEffect) -> void:
	var bus_index: int

	if _attached.has(effect):
		return

	bus_index = _bus_indices.get(bus, AudioServer.get_bus_index(bus))

	if bus_index < 0:
		return

	AudioServer.add_bus_effect(bus_index, effect)
	_attached[effect] = true


func _detach(bus: StringName, effect: AudioEffect) -> void:
	var bus_index: int
	var effect_index: int

	if not _attached.has(effect):
		return

	bus_index = _bus_indices.get(bus, AudioServer.get_bus_index(bus))

	if bus_index < 0:
		return

	_attached.erase(effect)
	effect_index = _effect_index(bus_index, effect)

	if effect_index >= 0:
		AudioServer.remove_bus_effect(bus_index, effect_index)


func _effect_index(bus_index: int, effect: AudioEffect) -> int:
	for effect_index in AudioServer.get_bus_effect_count(bus_index):
		if AudioServer.get_bus_effect(bus_index, effect_index) == effect:
			return effect_index

	return -1


## O barramento do estrondo segue o volume e o mudo de Efeitos (aba Audio do Esc).
func _follow_effects_volume() -> void:
	var effects_db: float
	var effects_muted: bool

	if _blast_bus_index < 0 or _effects_bus_index < 0:
		return

	effects_db = AudioServer.get_bus_volume_db(_effects_bus_index)
	effects_muted = AudioServer.is_bus_mute(_effects_bus_index)

	if (
		_has_synced_effects
		and effects_db == _last_effects_db
		and effects_muted == _last_effects_muted
	):
		return

	_has_synced_effects = true
	_last_effects_db = effects_db
	_last_effects_muted = effects_muted
	AudioServer.set_bus_volume_db(_blast_bus_index, effects_db)
	AudioServer.set_bus_mute(_blast_bus_index, effects_muted)


func _ensure_blast_bus() -> void:
	var bus_index: int = AudioServer.bus_count

	if AudioServer.get_bus_index(BLAST_BUS) >= 0:
		return

	AudioServer.add_bus(bus_index)
	AudioServer.set_bus_name(bus_index, BLAST_BUS)
	AudioServer.set_bus_send(bus_index, &"Master")


func _new_muffle_filter() -> AudioEffectLowPassFilter:
	var filter: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()

	filter.db = AudioEffectFilter.FILTER_12DB
	filter.resonance = MUFFLE_RESONANCE
	filter.cutoff_hz = OPEN_HZ

	return filter
