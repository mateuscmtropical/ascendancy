class_name Storm
extends Node3D
## Tempestade: o tempo fecha (gather), chove forte com vento, raio e trovão, e abre de novo
## (clear). Serve para o clima de qualquer andar e para as magias de área (listen_to: a explosão e
## o dragão), que fecham o tempo enquanto carregam. Escurece o dia pelo DayNightCycle, fecha as
## nuvens pelos globais `storm_amount` e `storm_flash` (sky.gdshader) e leva junto da câmera a
## chuva (RainFall), o granizo (HailFall) e os raios (StormBolts). Com o céu aberto nada disso
## roda. Os sons tocam em Efeitos, não em Ambiente: o ambiente some na carga da explosão, e é justo
## aí que o temporal tem de ser ouvido; o silêncio antes do estrondo e o abafado valem para ele
## também.

const AMOUNT_GLOBAL: StringName = &"storm_amount"
const FLASH_GLOBAL: StringName = &"storm_flash"
const GATHER_SECONDS: float = 2.2
const CLEAR_SECONDS: float = 18.0
## Depois do estouro cheio o temporal ainda cai inteiro por este tempo.
const HOLD_SECONDS: float = 14.0
## O temporal em degraus, pelo quanto as nuvens fecharam: chove, relampeja dentro das nuvens, o raio
## cai no chão e, no limite, granizo.
const RAIN_FROM: float = 0.3
const FLASHES_FROM: float = 0.36
const BOLTS_FROM: float = 0.58
const HAIL_FROM: float = 0.8
const BOLT_GAP_SECONDS: Vector2 = Vector2(0.3, 1.5)
const FLASH_SECONDS: float = 0.5
## Clarão dentro das nuvens: a que distância, e quão mais fraco que o do raio que cai.
const CLOUD_FLASH_METERS: Vector2 = Vector2(400.0, 1400.0)
const CLOUD_FLASH_STRENGTH: float = 0.6
## Som do raio: estala até NEAR_THUNDER metros; mais longe só o ronco, atrasado pela distância.
const SOUND_SPEED: float = 340.0
const NEAR_THUNDER: float = 320.0
const NEAR_THUNDER_DB: float = 0.0
const FAR_THUNDER_DB: float = -5.0
## Enquanto a magia toca e THUNDER_HUSH_SECONDS depois do estouro o trovão baixa isto: tão alto
## quanto o estouro, ele sumia no meio.
const THUNDER_HUSH_DB: float = -9.0
const THUNDER_HUSH_SECONDS: float = 5.0
const ROOF_CHECK_SECONDS: float = 0.25
const ROOF_HEIGHT: float = 60.0
const ROOF_FADE_PER_SECOND: float = 4.0
const SILENT_DB: float = -60.0
const RAIN_DB: float = -8.0
const WIND_DB: float = -13.0
const HAIL_DB: float = -9.0
## Debaixo de um teto a chuva cai só lá fora e chega abafada.
const UNDER_ROOF_DB: float = -10.0
const SOUND_BUS: StringName = &"Effects"
const RAIN_SOUND: AudioStream = preload("res://art/audio/storm/rain_loop.ogg")
const WIND_SOUND: AudioStream = preload("res://art/audio/storm/storm_wind_loop.ogg")
const HAIL_SOUND: AudioStream = preload("res://art/audio/storm/hail_loop.ogg")
const NEAR_THUNDER_SOUND: AudioStream = preload("res://art/audio/storm/thunder_near.tres")
const FAR_THUNDER_SOUND: AudioStream = preload("res://art/audio/storm/thunder_far.tres")

var day_night: DayNightCycle
## Os raios que caem no chão e nas árvores perto de quem joga; sem eles todos ficam ao longe.
var strikes: LightningStrikes
## 0 céu aberto, 1 temporal fechado.
var amount: float = 0.0

var _weather: float = 0.0
var _spell: AreaSpell
var _blast_strength: float = 0.0
var _hold_left: float = 0.0
var _thunder_hush_left: float = 0.0
var _flash: float = 0.0
var _flash_direction: Vector3 = Vector3.UP
var _bolt_wait: float = 0.0
var _roof_wait: float = 0.0
var _is_under_roof: bool = false
var _openness: float = 1.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _rain: RainFall = RainFall.new()
var _hail: HailFall = HailFall.new()
var _bolts: StormBolts = StormBolts.new()
var _rain_player: AudioStreamPlayer = AudioStreamPlayer.new()
var _wind_player: AudioStreamPlayer = AudioStreamPlayer.new()
var _hail_player: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	add_to_group(Destruction.RESTORABLE_GROUP)
	_rain.name = "Rain"
	add_child(_rain)
	_hail.name = "Hail"
	add_child(_hail)
	_bolts.name = "Bolts"
	add_child(_bolts)
	_add_loop(_rain_player, RAIN_SOUND)
	_add_loop(_wind_player, WIND_SOUND)
	_add_loop(_hail_player, HAIL_SOUND)
	_rest()


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()

	_hold_left = maxf(_hold_left - delta, 0.0)
	_thunder_hush_left = maxf(_thunder_hush_left - delta, 0.0)
	_flash = maxf(_flash - delta / FLASH_SECONDS, 0.0)
	amount = amount_after(amount, wanted(), delta)

	if camera != null:
		_shelter(camera, delta)
		_rain.fall(rain_share(amount) * _openness)
		_hail.fall(hail_share(amount) * _openness)
		_count_down_bolt(camera, delta)

	_fade_loops()
	_send()

	if amount <= 0.0 and _flash <= 0.0 and wanted() <= 0.0 and not _is_charging():
		_rest()


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(AMOUNT_GLOBAL, 0.0)
	RenderingServer.global_shader_parameter_set(FLASH_GLOBAL, Vector4.ZERO)


## Um raio, um risco de chuva e duas pedras de granizo ficam prontos debaixo de host: o primeiro
## raio de cada sessão segurava a tela 170 ms.
func warm_under(host: Node3D) -> void:
	var samples: Node3D = Node3D.new()

	samples.name = "WarmStorm"
	samples.add_child(_bolts.bolt_of(0))
	samples.add_child(_rain.sample())
	_hail.samples().map(samples.add_child)
	EffectPrewarm.keep(samples, host)


## O tempo fecha até strength (0 a 1) e fica assim até clear.
func gather(strength: float = 1.0) -> void:
	_weather = clampf(strength, 0.0, 1.0)
	_wake()


func clear() -> void:
	_weather = 0.0


## A tempestade que o estouro deixou acaba agora (os raios dela quebrariam o mundo refeito).
func restore() -> void:
	_hold_left = 0.0
	amount = _weather


## O tempo fecha com a carga da magia, segue fechado até o estouro e depois dele, e abre devagar.
func listen_to(spell: AreaSpell) -> void:
	spell.charge_started.connect(_on_charge_started.bind(spell))
	spell.released.connect(_on_released.bind(spell))
	spell.blasted.connect(_on_blasted)


## Quanto o tempo quer fechar agora: o maior entre o clima, a carga e o que sobrou do estouro.
func wanted() -> float:
	var from_spell: float = _spell.charge_ratio() if _is_charging() else 0.0
	var from_blast: float = _blast_strength if _hold_left > 0.0 else 0.0

	return maxf(_weather, maxf(from_spell, from_blast))


## Próximo valor de amount rumo a target: fecha depressa, abre devagar.
static func amount_after(now: float, target: float, delta: float) -> float:
	var seconds: float = GATHER_SECONDS if target > now else CLEAR_SECONDS

	return move_toward(now, target, delta / seconds)


static func rain_share(storm: float) -> float:
	return smoothstep(RAIN_FROM, 1.0, storm)


static func hail_share(storm: float) -> float:
	return smoothstep(HAIL_FROM, 1.0, storm)


## Segundos entre o clarão de um raio a distance metros e o trovão dele.
static func thunder_delay(distance: float) -> float:
	return distance / SOUND_SPEED


func is_awake() -> bool:
	return is_processing()


func _wake() -> void:
	if is_processing():
		return

	_bolt_wait = BOLT_GAP_SECONDS.x
	_rain_player.play()
	_wind_player.play()
	_hail_player.play()
	set_process(true)


func _rest() -> void:
	_rain_player.stop()
	_wind_player.stop()
	_hail_player.stop()
	_rain.fall(0.0)
	_hail.fall(0.0)
	_send()
	set_process(false)


func _is_charging() -> bool:
	return is_instance_valid(_spell) and _spell.is_charging


func _on_charge_started(spell: AreaSpell) -> void:
	_spell = spell
	_wake()


func _on_released(_energy: float, spell: AreaSpell) -> void:
	_blast_strength = spell.charge_ratio()
	_hold_left = spell.flight_seconds()
	_thunder_hush_left = spell.flight_seconds() + THUNDER_HUSH_SECONDS


func _on_blasted(impact: Impact) -> void:
	_blast_strength = ExplosionEffect.strength_of(impact.energy)
	_hold_left = HOLD_SECONDS * _blast_strength
	_thunder_hush_left = THUNDER_HUSH_SECONDS
	_wake()


## Teto por cima da câmera: a chuva some dali e o som dela abafa.
func _shelter(camera: Camera3D, delta: float) -> void:
	_roof_wait -= delta

	if _roof_wait <= 0.0:
		_roof_wait = ROOF_CHECK_SECONDS
		_is_under_roof = _has_roof_over(camera.global_position)

	_openness = move_toward(_openness, float(not _is_under_roof), delta * ROOF_FADE_PER_SECOND)


func _has_roof_over(spot: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		spot, spot + Vector3.UP * ROOF_HEIGHT, Destruction.WORLD_LAYER
	)

	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _count_down_bolt(camera: Camera3D, delta: float) -> void:
	var heading: float = atan2(-camera.global_basis.z.x, -camera.global_basis.z.z)

	_bolt_wait -= delta * inverse_lerp(FLASHES_FROM, 1.0, amount)

	if amount < FLASHES_FROM or _bolt_wait > 0.0:
		return

	_bolt_wait = _random.randf_range(BOLT_GAP_SECONDS.x, BOLT_GAP_SECONDS.y)

	if amount < BOLTS_FROM:
		_flash_inside_clouds(camera.global_position, heading)
	else:
		_strike(camera.global_position, heading)


## O clarão acende as nuvens em volta de quem olha, sem raio nenhum descer, e o trovão vem de longe.
func _flash_inside_clouds(viewer: Vector3, heading: float) -> void:
	var distance: float = _random.randf_range(CLOUD_FLASH_METERS.x, CLOUD_FLASH_METERS.y)
	var side: float = heading + _random.randf_range(-PI, PI) * 0.5
	var flat: Vector3 = Vector3(sin(side), 0.0, cos(side)) * distance

	_light_up(viewer + flat, viewer, CLOUD_FLASH_STRENGTH)


func _strike(viewer: Vector3, heading: float) -> void:
	var landing: Vector3 = strikes.pick(viewer, heading) if strikes != null else Vector3.INF
	var foot: Vector3 = landing if landing.is_finite() else _bolts.far_spot(viewer, heading)

	_bolts.strike(foot)

	if landing.is_finite():
		strikes.land(landing)

	_light_up(foot, viewer, 1.0)


## O clarão do raio que está por cima de foot e, depois, o trovão dele.
func _light_up(foot: Vector3, viewer: Vector3, strength: float) -> void:
	var distance: float = Vector2(foot.x - viewer.x, foot.z - viewer.z).length()

	_flash = strength
	_flash_direction = (foot + Vector3.UP * StormBolts.CLOUD_HEIGHT - viewer).normalized()
	get_tree().create_timer(thunder_delay(distance), false).timeout.connect(
		_thunder.bind(distance < NEAR_THUNDER)
	)


## Volume do trovão agora: baixo enquanto uma magia carrega, voa ou acabou de estourar.
func thunder_db(is_near: bool) -> float:
	var is_hushed: bool = _is_charging() or _thunder_hush_left > 0.0

	return (
		(NEAR_THUNDER_DB if is_near else FAR_THUNDER_DB) + (THUNDER_HUSH_DB if is_hushed else 0.0)
	)


func _thunder(is_near: bool) -> void:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()

	player.stream = NEAR_THUNDER_SOUND if is_near else FAR_THUNDER_SOUND
	player.volume_db = thunder_db(is_near)
	player.bus = SOUND_BUS
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


func _add_loop(player: AudioStreamPlayer, sound: AudioStream) -> void:
	player.stream = sound
	player.bus = SOUND_BUS
	player.volume_db = SILENT_DB
	add_child(player)


func _fade_loops() -> void:
	var shelter_db: float = UNDER_ROOF_DB * (1.0 - _openness)

	_rain_player.volume_db = _loop_db(rain_share(amount), RAIN_DB + shelter_db)
	_wind_player.volume_db = _loop_db(amount, WIND_DB + shelter_db)
	_hail_player.volume_db = _loop_db(hail_share(amount), HAIL_DB + shelter_db)


func _loop_db(share: float, loud_db: float) -> float:
	return maxf(linear_to_db(maxf(share, 0.0001)) + loud_db, SILENT_DB)


func _send() -> void:
	var flash: float = _flash * _flash
	var direction: Vector3 = _flash_direction

	RenderingServer.global_shader_parameter_set(AMOUNT_GLOBAL, amount)
	RenderingServer.global_shader_parameter_set(
		FLASH_GLOBAL, Vector4(direction.x, direction.y, direction.z, flash)
	)

	if day_night != null:
		day_night.storm_amount = amount
		day_night.storm_flash = flash
