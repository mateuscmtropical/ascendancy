class_name DayNightCycle
extends Node
## Dia e noite da cidade: gira o sol (e de noite a lua) na mesma luz direcional, muda cor e
## energia dela, a luz ambiente, a névoa, a exposição e o céu (art/shaders/sky.gdshader), acende
## os postes ao anoitecer e passa ao céu as estrelas cadentes e os eclipses sorteados por
## SkyEvents. Tudo sai de um número só, o tempo de jogo: quem tem o mesmo tempo e a mesma semente
## vê o mesmo céu.
##
## Iluminação: a cidade não tem GI assado por hora do dia. Quem acompanha o ciclo é a luz
## direcional, a luz ambiente vinda do céu (radiância do Sky, refeita conforme o shader muda), a
## névoa e a exposição; as luzes locais (postes, lojas) são fixas e só os postes apagam de dia.
## Por dentro dos salões do casarão a luz ambiente do céu não vale à noite: cada salão tem sua sonda
## de ambiência (grupo interior_ambience), acesa só à noite com um branco quente e neutro, em vez do
## azul do céu.
## Debaixo da terra (SunlessZone com a câmera dentro) a luz direcional apaga: nem sol nem lua
## chegam lá.
## A radiância custa caro: o tempo que move nuvens e estrelas vai no global `sky_time` (não suja o
## material) e sol, lua e quantidades só são reescritos no material quando a mudança aparece.
##
## Argumentos (depois de --): --time-of-day=0.8 congela o relógio nessa hora (prints);
## --sky-event=shower|solar|lunar força um evento para conferir o visual.

enum ForcedEvent { NONE, METEOR_SHOWER, SOLAR_ECLIPSE, LUNAR_ECLIPSE }

const NIGHT_LIGHTS_GROUP: StringName = &"night_lights"
const INTERIOR_AMBIENCE_GROUP: StringName = &"interior_ambience"
## Metadado da sonda de um salão que quer o seu próprio nível de ambiente à noite.
const NIGHT_AMBIENT_META: StringName = &"night_ambient_energy"
## Lâmpadas que só valem de dia: a luz do dia que se espalha pelos salões do casarão.
const DAY_LIGHTS_GROUP: StringName = &"day_lights"
const BASE_ENERGY_META: StringName = &"day_night_base_energy"
const TIME_ARGUMENT: String = "--time-of-day="
const EVENT_ARGUMENT: String = "--sky-event="
const EVENT_BY_NAME: Dictionary[String, ForcedEvent] = {
	"shower": ForcedEvent.METEOR_SHOWER,
	"solar": ForcedEvent.SOLAR_ECLIPSE,
	"lunar": ForcedEvent.LUNAR_ECLIPSE,
}
const FORCED_ECLIPSE: Dictionary[ForcedEvent, Vector2] = {
	ForcedEvent.SOLAR_ECLIPSE: Vector2(1.0, 0.0),
	ForcedEvent.LUNAR_ECLIPSE: Vector2(0.0, 1.0),
}
const METEOR_SLOTS: int = 8
const FROZEN_SHOWER_SECONDS: float = 0.5
const SUN_ENERGY: float = 1.35
## Noite legível como a de Elden Ring e Zelda (céu azul-escuro, bichos recortados contra o chão):
## em 0,16, com a lua baixa no começo e no fim da noite, não se via bicho nenhum (o dono: "de noite
## está muito escuro, não consigo identificar nada dos monstros"). O luar nunca cai abaixo de
## MOON_FLOOR (o brilho do céu faz de luz mesmo com a lua no horizonte).
const MOON_ENERGY: float = 0.3
const MOON_FLOOR: float = 0.5
const MOON_MIN_HEIGHT: float = 0.45
const NOON_SUN_COLOR: Color = Color(1.0, 0.902, 0.769)
const LOW_SUN_COLOR: Color = Color(1.0, 0.6, 0.36)
const MOON_LIGHT_COLOR: Color = Color(0.62, 0.72, 0.95)
const BLOOD_MOON_COLOR: Color = Color(0.85, 0.4, 0.3)
const DAY_AMBIENT: Color = Color(0.663, 0.784, 0.941)
const TWILIGHT_AMBIENT: Color = Color(0.85, 0.62, 0.55)
const NIGHT_AMBIENT: Color = Color(0.22, 0.28, 0.46)
const DAY_FOG: Color = Color(0.48, 0.64, 0.86)
const TWILIGHT_FOG: Color = Color(0.93, 0.68, 0.52)
const NIGHT_FOG: Color = Color(0.05, 0.07, 0.12)
const DAY_EXPOSURE: float = 0.95
const NIGHT_EXPOSURE: float = 1.6
const NIGHT_AMBIENT_ENERGY: float = 0.7
## Quanto da luz ambiente vem do céu (o resto é NIGHT_AMBIENT/DAY_AMBIENT): de dia 0,75 como nas
## cenas; de noite o céu é preto e 0,75 apagava as sombras das árvores, então a cor do luar manda.
const DAY_SKY_CONTRIBUTION: float = 0.75
const NIGHT_SKY_CONTRIBUTION: float = 0.3
## Ambiente de dentro dos salões do casarão à noite: branco quente das velas, parelho nos cantos.
const INTERIOR_NIGHT_AMBIENT: Color = Color(1.0, 0.98, 0.95)
const INTERIOR_NIGHT_AMBIENT_ENERGY: float = 0.36
## Postes acendem quando o céu escurece abaixo disto e chegam ao máximo na noite fechada.
const LAMPS_ON_DAY_AMOUNT: Vector2 = Vector2(0.15, 0.45)
## Estrela que começou na fatia anterior ainda pode estar riscando o céu.
const SLOT_LOOKBACK: int = 1
## Tempestade (Storm) fechada: quanto sobra do sol e da lua, quanto a luz ambiente cai, as cores
## frias dela e da névoa, quantas vezes a névoa engrossa e quanto o clarão de um raio acende a cena.
const STORM_SUN_LOSS: float = 0.9
const STORM_AMBIENT_LOSS: float = 0.62
const STORM_AMBIENT: Color = Color(0.42, 0.5, 0.64)
const STORM_FOG: Color = Color(0.2, 0.23, 0.29)
const STORM_FOG_DENSITY: float = 3.2
const STORM_FLASH_AMBIENT: float = 1.6
## Com as nuvens pretas os postes acendem como no fim da tarde.
const STORM_LAMPS: float = 0.75
const SKY_TIME_GLOBAL: StringName = &"sky_time"
## O céu é reescrito quando o sol anda mais que isso (radianos; ~0,46 s de jogo) ou uma quantidade
## (dia, crepúsculo, eclipses) muda mais que SKY_REFRESH_AMOUNT.
const SKY_REFRESH_ANGLE: float = 0.002
const SKY_REFRESH_AMOUNT: float = 0.004

@export var sun: DirectionalLight3D
@export var world_environment: WorldEnvironment
## Ciclo inteiro em minutos de jogo: metade dia claro, metade noite (pedido: 10 a 15 min cada).
@export var cycle_minutes: float = 24.0
## Hora em que o jogo começa (0 nascer, 0,25 meio-dia, 0,5 pôr do sol, 0,75 meia-noite).
@export_range(0.0, 1.0) var start_time_of_day: float = 0.18
@export var world_seed: int = 1
@export var time_scale: float = 1.0
@export var forced_event: ForcedEvent = ForcedEvent.NONE

var game_seconds: float = 0.0
## Direção que aponta para o sol agora e a força da luz dele (0 de noite, menor no eclipse);
## lidas pelos vitrais da catedral (SunThroughGlass).
var sun_direction_now: Vector3 = Vector3.UP
var sunlight: float = 1.0

## Escritos pela tempestade: 0 a 1, o quanto o tempo fechou e a força do clarão do raio agora.
var storm_amount: float = 0.0
var storm_flash: float = 0.0

var _clear_fog_density: float = 0.0
var _sky_material: ShaderMaterial
var _meteors_by_slot: Dictionary[int, Array] = {}
var _eclipses_by_day: Dictionary[int, SkyEclipse] = {}
var _forced_meteors: Array[SkyMeteor] = []
var _visible_meteors: Array[SkyMeteor] = []
var _meteor_heads: PackedVector4Array = PackedVector4Array()
var _meteor_tails: PackedVector4Array = PackedVector4Array()
var _lamp_amount: float = -1.0
var _interior_probes: Array[ReflectionProbe] = []
var _sunless_zones: Array[SunlessZone] = []
var _sent_sun_direction: Vector3 = Vector3.ZERO
var _sent_sky_amounts: Vector4 = -Vector4.ONE
var _sent_meteor_count: int = 0
var _last_meteor_slot: int = -1


func _ready() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()

	_meteor_heads.resize(METEOR_SLOTS)
	_meteor_tails.resize(METEOR_SLOTS)
	_interior_probes.assign(get_tree().get_nodes_in_group(INTERIOR_AMBIENCE_GROUP))
	_sunless_zones.assign(get_tree().get_nodes_in_group(SunlessZone.GROUP))
	_read_arguments(arguments)

	if world_environment:
		_clear_fog_density = world_environment.environment.fog_density

	if world_environment and world_environment.environment.sky:
		_sky_material = world_environment.environment.sky.sky_material as ShaderMaterial

	if forced_event == ForcedEvent.METEOR_SHOWER:
		_start_shower_next_frame()

	apply_sky()


func _process(delta: float) -> void:
	game_seconds += delta * time_scale
	apply_sky()


func cycle_seconds() -> float:
	return cycle_minutes * 60.0


## Quanto as luzes da noite estão acesas agora: 0 de dia, 1 na noite fechada.
func lamp_amount() -> float:
	return maxf(_lamp_amount, 0.0)


func time_of_day() -> float:
	return SkyClock.time_of_day(game_seconds, cycle_seconds(), start_time_of_day)


## Pula o relógio para uma hora do dia (mantém o dia corrente).
func set_time_of_day(day_time: float) -> void:
	var day: int = SkyClock.day_index(game_seconds, cycle_seconds(), start_time_of_day)

	game_seconds = (day + day_time - start_time_of_day) * cycle_seconds()
	apply_sky()


## Solta agora uma chuva de meteoros saindo do céu à frente da câmera (vídeo, print). Com o relógio
## parado os riscos saem quase juntos, para aparecerem todos na mesma imagem.
func start_meteor_shower() -> void:
	var is_day: bool = SkyClock.is_daytime(time_of_day())
	var is_frozen: bool = is_zero_approx(time_scale)
	var spread: float = FROZEN_SHOWER_SECONDS if is_frozen else SkyEvents.SHOWER_SECONDS
	var start: float = game_seconds - spread if is_frozen else game_seconds
	var camera: Camera3D = get_viewport().get_camera_3d()
	var looking: Vector3 = -camera.global_basis.z if camera else Vector3.ZERO
	var radiant: Vector3 = (
		Vector3(looking.x, maxf(looking.y, 0.8), looking.z) if camera else looking
	)

	_forced_meteors = SkyEvents.meteor_shower_at(world_seed, start, is_day, spread, radiant)


## Quanto o céu está claro (0 noite fechada, 1 dia) para a altura do sol.
static func day_amount_for(sun_height: float) -> float:
	return smoothstep(-0.12, 0.1, sun_height)


## Quanto do laranja do nascer/pôr do sol aparece: máximo com o sol rente ao horizonte.
static func twilight_amount_for(sun_height: float) -> float:
	return clampf(1.0 - absf(sun_height - 0.02) / 0.22, 0.0, 1.0)


## Fração da energia dos postes: zero de dia, cheia de noite.
static func lamp_amount_for(day_amount: float) -> float:
	return 1.0 - smoothstep(LAMPS_ON_DAY_AMOUNT.x, LAMPS_ON_DAY_AMOUNT.y, day_amount)


func apply_sky() -> void:
	var day_time: float = time_of_day()
	var sun_direction: Vector3 = SkyClock.sun_direction(day_time)
	var moon_direction: Vector3 = SkyClock.moon_direction(day_time)
	var day_amount: float = day_amount_for(sun_direction.y)
	var twilight_amount: float = twilight_amount_for(sun_direction.y)
	var eclipse: Vector2 = _eclipse_coverage()
	var sky_amounts: Vector4 = Vector4(day_amount, twilight_amount, eclipse.x, eclipse.y)
	var meteor_count: int

	_light_with_sun_or_moon(sun_direction, moon_direction, eclipse)
	_tint_environment(day_amount, twilight_amount, eclipse.x)
	_switch_night_lights(day_amount * (1.0 - 0.8 * eclipse.x) * (1.0 - STORM_LAMPS * storm_amount))
	meteor_count = _fill_meteor_slots()
	RenderingServer.global_shader_parameter_set(SKY_TIME_GLOBAL, game_seconds)

	if _sky_material == null:
		return

	if is_sky_change_visible(_sent_sun_direction, sun_direction, _sent_sky_amounts, sky_amounts):
		_send_sky_state(sun_direction, moon_direction, sky_amounts)

	if meteor_count > 0 or _sent_meteor_count > 0:
		_sky_material.set_shader_parameter(&"meteor_count", meteor_count)
		_sky_material.set_shader_parameter(&"meteor_heads", _meteor_heads)
		_sky_material.set_shader_parameter(&"meteor_tails", _meteor_tails)
		_sent_meteor_count = meteor_count


## Verdadeiro quando o sol andou ou uma quantidade do céu (dia, crepúsculo, eclipses) mudou o
## bastante para aparecer; antes disso reescrever o material só refaria a radiância à toa.
static func is_sky_change_visible(
	sent_sun: Vector3, sun_direction: Vector3, sent_amounts: Vector4, amounts: Vector4
) -> bool:
	var amount_change: Vector4 = (amounts - sent_amounts).abs()
	var largest_change: float = maxf(
		maxf(amount_change.x, amount_change.y), maxf(amount_change.z, amount_change.w)
	)

	if sent_sun.is_zero_approx():
		return true

	return (
		sent_sun.angle_to(sun_direction) > SKY_REFRESH_ANGLE or largest_change > SKY_REFRESH_AMOUNT
	)


func _send_sky_state(sun_direction: Vector3, moon_direction: Vector3, amounts: Vector4) -> void:
	_sky_material.set_shader_parameter(&"sun_direction", sun_direction)
	_sky_material.set_shader_parameter(&"moon_direction", moon_direction)
	_sky_material.set_shader_parameter(&"day_amount", amounts.x)
	_sky_material.set_shader_parameter(&"twilight_amount", amounts.y)
	_sky_material.set_shader_parameter(&"solar_eclipse", amounts.z)
	_sky_material.set_shader_parameter(&"lunar_eclipse", amounts.w)
	_sent_sun_direction = sun_direction
	_sent_sky_amounts = amounts


## Cobertura do eclipse solar (x) e lunar (y) agora: sorteado por dia, ou forçado por argumento.
func _eclipse_coverage() -> Vector2:
	var day: int = SkyClock.day_index(game_seconds, cycle_seconds(), start_time_of_day)
	var seconds_into_day: float = (
		(start_time_of_day + game_seconds / cycle_seconds() - day) * cycle_seconds()
	)
	var eclipse: SkyEclipse
	var coverage: float

	if FORCED_ECLIPSE.has(forced_event):
		return FORCED_ECLIPSE[forced_event]

	if not _eclipses_by_day.has(day):
		_eclipses_by_day[day] = SkyEvents.eclipse_of_day(world_seed, day, cycle_seconds())

	eclipse = _eclipses_by_day[day]

	if eclipse == null:
		return Vector2.ZERO

	coverage = eclipse.coverage_at(seconds_into_day)

	return (
		Vector2(coverage, 0.0) if eclipse.kind == SkyEclipse.Kind.SOLAR else Vector2(0.0, coverage)
	)


## A mesma luz direcional é o sol de dia e a lua de noite; troca de astro com o sol no horizonte,
## quando a energia dos dois está perto de zero.
func _light_with_sun_or_moon(
	sun_direction: Vector3, moon_direction: Vector3, eclipse: Vector2
) -> void:
	var is_sun_up: bool = sun_direction.y > -0.03
	var source_direction: Vector3 = sun_direction if is_sun_up else moon_direction
	var sun_strength: float = smoothstep(-0.03, 0.18, sun_direction.y) * (1.0 - 0.85 * eclipse.x)
	var moon_height: float = smoothstep(0.0, 0.25, moon_direction.y)
	var moon_strength: float = lerpf(MOON_FLOOR, 1.0, moon_height) * (1.0 - 0.5 * eclipse.y)
	var sun_tint: Color = LOW_SUN_COLOR.lerp(NOON_SUN_COLOR, smoothstep(0.02, 0.4, sun_direction.y))
	var moon_tint: Color = MOON_LIGHT_COLOR.lerp(BLOOD_MOON_COLOR, eclipse.y)

	var storm_cover: float = 1.0 - STORM_SUN_LOSS * storm_amount

	sun_direction_now = sun_direction
	sunlight = sun_strength * storm_cover

	if sun == null:
		return

	sun.light_color = sun_tint if is_sun_up else moon_tint
	sun.light_energy = SUN_ENERGY * sun_strength if is_sun_up else MOON_ENERGY * moon_strength
	sun.light_energy *= storm_cover
	sun.visible = sun.light_energy > 0.001 and not _is_camera_sunless()

	# De noite o luar vem sempre de cima o bastante para clarear o chão, mesmo com a lua baixa.
	if not is_sun_up:
		source_direction.y = maxf(source_direction.y, MOON_MIN_HEIGHT)
		source_direction = source_direction.normalized()

	if source_direction.y <= 0.0:
		return

	sun.global_basis = Basis.looking_at(-source_direction, Vector3.UP)


func _is_camera_sunless() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()

	if camera == null:
		return false

	for zone in _sunless_zones:
		if zone.contains(camera.global_position):
			return true

	return false


func _tint_environment(day_amount: float, twilight_amount: float, solar_eclipse: float) -> void:
	var environment: Environment = world_environment.environment if world_environment else null
	var ambient: Color = NIGHT_AMBIENT.lerp(DAY_AMBIENT, day_amount)
	var fog: Color = NIGHT_FOG.lerp(DAY_FOG, day_amount)
	var darkening: float = (1.0 - 0.6 * solar_eclipse) * (1.0 - STORM_AMBIENT_LOSS * storm_amount)
	var storm_light: float = lerpf(0.25, 1.0, day_amount)

	if environment == null:
		return

	ambient = ambient.lerp(TWILIGHT_AMBIENT, twilight_amount * 0.45)
	fog = fog.lerp(TWILIGHT_FOG, twilight_amount * 0.6)
	environment.ambient_light_color = ambient.lerp(STORM_AMBIENT * storm_light, storm_amount)
	environment.ambient_light_energy = (
		lerpf(NIGHT_AMBIENT_ENERGY, 1.0, day_amount) * darkening + STORM_FLASH_AMBIENT * storm_flash
	)
	environment.fog_light_color = (fog * darkening).lerp(STORM_FOG * storm_light, storm_amount)
	environment.fog_density = _clear_fog_density * lerpf(1.0, STORM_FOG_DENSITY, storm_amount)
	environment.tonemap_exposure = lerpf(NIGHT_EXPOSURE, DAY_EXPOSURE, day_amount)
	environment.ambient_light_sky_contribution = lerpf(
		NIGHT_SKY_CONTRIBUTION, DAY_SKY_CONTRIBUTION, day_amount
	)


## Postes e demais luzes do grupo night_lights (a energia original é guardada na primeira vez) e
## o brilho das janelas (global night_glow, art/shaders/window_glass.gdshader).
func _switch_night_lights(day_amount: float) -> void:
	var lamp_amount: float = lamp_amount_for(day_amount)

	if is_equal_approx(lamp_amount, _lamp_amount):
		return

	_lamp_amount = lamp_amount
	RenderingServer.global_shader_parameter_set(&"night_glow", lamp_amount)
	_light_interiors(lamp_amount)

	_scale_light_group(NIGHT_LIGHTS_GROUP, lamp_amount)
	_scale_light_group(DAY_LIGHTS_GROUP, 1.0 - lamp_amount)


## Energia original (guardada na primeira vez) vezes a fração; apagada abaixo de 1%.
func _scale_light_group(group: StringName, fraction: float) -> void:
	for node in get_tree().get_nodes_in_group(group):
		var group_light: Light3D = node as Light3D

		if not group_light.has_meta(BASE_ENERGY_META):
			group_light.set_meta(BASE_ENERGY_META, group_light.light_energy)

		group_light.light_energy = group_light.get_meta(BASE_ENERGY_META) * fraction
		group_light.visible = fraction > 0.01


## De dia as sondas ficam apagadas e o salão recebe o ambiente do céu, como antes; ao acender dos
## postes o ambiente de dentro passa do do céu para o das velas.
func _light_interiors(lamp_amount: float) -> void:
	var environment: Environment = world_environment.environment if world_environment else null
	var is_lit: bool = lamp_amount > 0.01

	if environment == null:
		return

	for probe in _interior_probes:
		var night_energy: float = probe.get_meta(NIGHT_AMBIENT_META, INTERIOR_NIGHT_AMBIENT_ENERGY)

		probe.visible = is_lit
		probe.ambient_color = environment.ambient_light_color.lerp(
			INTERIOR_NIGHT_AMBIENT, lamp_amount
		)
		probe.ambient_color_energy = lerpf(
			environment.ambient_light_energy, night_energy, lamp_amount
		)


## Até METEOR_SLOTS estrelas cadentes no céu agora, das fatias atual e anterior; devolve quantas.
func _fill_meteor_slots() -> int:
	var slot: int = SkyEvents.slot_of(game_seconds)
	var count: int

	_visible_meteors.clear()
	_append_visible_meteors(_forced_meteors)

	for recent_slot in range(slot - SLOT_LOOKBACK, slot + 1):
		_append_visible_meteors(_meteors_of_slot(recent_slot))

	count = mini(_visible_meteors.size(), METEOR_SLOTS)

	if count > 0 or _sent_meteor_count > 0:
		_write_meteor_buffers(count)

	if slot != _last_meteor_slot:
		_last_meteor_slot = slot
		_forget_old_slots(slot)

	return count


func _append_visible_meteors(meteors: Array) -> void:
	for meteor: SkyMeteor in meteors:
		if _visible_meteors.size() >= METEOR_SLOTS:
			return

		if meteor.is_visible_at(game_seconds):
			_visible_meteors.append(meteor)


func _write_meteor_buffers(count: int) -> void:
	for slot_index in METEOR_SLOTS:
		var meteor: SkyMeteor = _visible_meteors[slot_index] if slot_index < count else null

		_meteor_heads[slot_index] = _meteor_vector(meteor, true)
		_meteor_tails[slot_index] = _meteor_vector(meteor, false)


func _meteors_of_slot(slot: int) -> Array:
	var slot_time: float
	var is_day: bool

	if not _meteors_by_slot.has(slot):
		slot_time = slot * SkyEvents.SLOT_SECONDS
		is_day = SkyClock.is_daytime(
			SkyClock.time_of_day(slot_time, cycle_seconds(), start_time_of_day)
		)
		_meteors_by_slot[slot] = SkyEvents.meteors_in_slot(world_seed, slot, is_day)

	return _meteors_by_slot[slot]


func _forget_old_slots(slot: int) -> void:
	for cached_slot in _meteors_by_slot.keys():
		if cached_slot < slot - SLOT_LOOKBACK:
			_meteors_by_slot.erase(cached_slot)


func _meteor_vector(meteor: SkyMeteor, is_head: bool) -> Vector4:
	var direction: Vector3

	if meteor == null:
		return Vector4(0.0, 1.0, 0.0, 0.0)

	direction = meteor.head_at(game_seconds) if is_head else meteor.tail_at(game_seconds)

	return Vector4(direction.x, direction.y, direction.z, meteor.glow_at(game_seconds))


## A câmera do print ou do vídeo só fica atual depois do primeiro quadro da cena.
func _start_shower_next_frame() -> void:
	await get_tree().process_frame

	start_meteor_shower()


func _read_arguments(arguments: PackedStringArray) -> void:
	for argument in arguments:
		if argument.begins_with(TIME_ARGUMENT):
			time_scale = 0.0
			set_time_of_day(argument.trim_prefix(TIME_ARGUMENT).to_float())

		if argument.begins_with(EVENT_ARGUMENT):
			forced_event = EVENT_BY_NAME.get(argument.trim_prefix(EVENT_ARGUMENT), ForcedEvent.NONE)
