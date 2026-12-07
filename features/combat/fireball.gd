class_name Fireball
extends Node3D
## A bola de fogo da FireballSpell. Na mão cresce com a carga (set_charge), esquenta do amarelo ao
## laranja e ao vermelho e suga energia do ar num vórtice de fitas espirais (FireballSwirl);
## arremessada (launch) voa reta, movida por script com um raio por passo de física, e explode no
## que tocar (mundo ou quebrável) ou no fim do alcance: Impact em Destruction com a energia da
## carga, estouro curto e seco de fogo (flipbook simulado de art/vfx/flipbooks, que esfria em
## fumaça), clarão, faíscas e luz, e, se bateu num BlastGround, uma cova chamuscada do tamanho da
## energia; em qualquer outra superfície, uma mancha de carvão com brasa que esfria (ScorchMark). No
## voo solta brasas que ficam no rastro, larga anéis de vento em volta (Wind) e, carregada, incha no
## voo até FLIGHT_GROWTH vezes o tamanho da mão e queima a grama por baixo (FireballTrail); o
## estouro abre uma bola de fogo redonda (Core) no meio das labaredas e deixa brasas subindo e
## fumaça. Antes de launch não anda nem bate em nada (EffectPrewarm pode acender tudo). Apaga-se
## sozinha quando a última brasa e a fumaça somem.

signal exploded(impact: Impact)

const HIT_MASK: int = Destruction.WORLD_LAYER | Destruction.BREAKABLE_LAYER
## Metros por segundo e até onde voa antes de estourar no ar.
const SPEED: float = 40.0
const MAX_RANGE: float = 120.0
## Raio do estrago (metros) da carga mais fraca e da cheia: cresce com a carga igual à bola na mão.
const WEAK_RADIUS: float = 1.2
const STRONG_RADIUS: float = 8.0
## Raio da bola, da carga mínima à cheia (a bola inteira tem 80% da altura do personagem masculino),
## e o quad do disco em relação a ele.
const MIN_BALL_RADIUS: float = 0.07
const MAX_BALL_RADIUS: float = 0.72
const ORB_QUAD_SHARE: float = 2.2
const MIN_GLOW_ENERGY: float = 0.6
const MAX_GLOW_ENERGY: float = 2.5
## O clarão de quando a carga chega ao máximo: a luz da bola sobe até aqui a mais e volta.
const FLARE_ENERGY: float = 3.0
const FLARE_SECONDS: float = 0.35
const MIN_GLOW_RANGE: float = 2.0
const MAX_GLOW_RANGE: float = 5.0
## A cor da carga: quanto a bola desce no gradiente de fogo (fireball_orb.gdshader), de clara e
## amarela na faísca a laranja e vermelha cheia, e a luz dela junto.
const HEAT_SHIFT: Vector2 = Vector2(0.1, -0.5)
const FAINT_GLOW_COLOR: Color = Color(1.0, 0.78, 0.4)
const FULL_GLOW_COLOR: Color = Color(1.0, 0.28, 0.08)
## Pedido do dono: cheia, a bola sai da mão e incha no trajeto até ~3 vezes o tamanho da carga.
## Cresce em GROWTH_SECONDS; de GROWTH_MIN_CHARGE para baixo não cresce, e entre os dois é parcial.
const FLIGHT_GROWTH: float = 3.0
const GROWTH_MIN_CHARGE: float = 0.7
const GROWTH_SECONDS: float = 0.5
## Anéis de vento do voo: diâmetro pelo raio atual da bola.
const WIND_SIZE_SHARE: float = 3.0
## Bola de fogo redonda do estouro, com as espirais da carga em volta (BurstSwirl): raio pelo raio
## do estrago (cheia: ~9 m de diâmetro, umas 5 alturas do personagem, pedido do dono), quanto leva
## para abrir, quanto fica acesa e quanto leva para sumir.
const CORE_RADIUS_SHARE: float = 0.56
## Pedido do dono: uma bola de poder, não um estouro qualquer que some: abre, fica pulsando com as
## espirais girando em volta e só então se desfaz devagar, inchando e apagando.
const CORE_OPEN_SECONDS: float = 0.3
const CORE_HOLD_SECONDS: float = 1.5
const CORE_FADE_SECONDS: float = 1.5
const CORE_PULSE_HZ: float = 2.5
const CORE_PULSE_SHARE: float = 0.06
const CORE_DISSIPATE_GROWTH: float = 1.3
## A bola de poder fica por cima do fogo redondo (para a fumaça dele não a cobrir) e surge de dentro
## do clarão branco dele entre esses instantes, sem apagar o miolo branco do primeiro instante.
const CORE_EMERGE_SECONDS: Vector2 = Vector2(0.1, 0.3)
const SWIRL_DRIFT_SHARE: float = 1.4
## Bola de fogo redonda do estouro (flipbook) em volta da bola de poder, pelo raio do estrago: nasce
## menor e abre depressa. O dono pediu a redonda de volta no lugar do núcleo girando em vórtice.
const BURST_SIZE_SHARE: float = 3.0
const BURST_START_SHARE: float = 0.55
const BURST_SECONDS: float = 1.3
const FLASH_SIZE_SHARE: float = 1.2
const FLASH_SECONDS: float = 0.14
## Labaredas que saltam do estouro: espalhadas e do tamanho pelo raio do estrago.
const BLOB_SPREAD_SHARE: float = 0.25
const BLOB_SIZE_SHARE: float = 0.45
const LIGHT_ENERGY: float = 8.0
const LIGHT_RANGE_SHARE: float = 4.0
const LIGHT_SECONDS: float = 0.5
## O estouro sai um pouco para fora da superfície atingida, para não nascer metade enterrado.
const BURST_LIFT_SHARE: float = 0.25
## Cova no BlastGround: raio e fundura pelo raio do estrago; o queimado vai um pouco além.
const CRATER_SHARE: float = 0.45
const CRATER_DEPTH_SHARE: float = 0.12
const SCORCH_SHARE: float = 0.9
const SCORCH_AMOUNT: float = 0.8
## Folga sem queimado em volta de quem lançou.
const CASTER_SAFE_RADIUS: float = 1.5
## O tranco nas câmeras é menor que o de uma explosão da mesma energia: o estouro é pequeno.
const SHAKE_SHARE: float = 0.3
## Brasas e fumaça que ficam depois do estouro: onde nascem e o tamanho, pelo raio do estrago, e
## quanto a bola ainda vive para elas terminarem.
const EMBER_SPREAD_SHARE: float = 0.4
const SMOKE_SPREAD_SHARE: float = 0.3
const SMOKE_SIZE_SHARE: float = 0.7
const LINGER_SECONDS: float = 3.6
## O estouro cai até MAX_RANGE longe de quem jogou: sem cair de volume nem ficar abafado até lá
## (o dono não ouvia o estouro: a 100 m o filtro de distância comia todo o agudo).
const BOOM_UNIT_SIZE: float = MAX_RANGE
## O dono achou o estouro baixo: acima dos outros estrondos (o limitador do Master segura o pico).
const BOOM_BOOST_DB: float = 8.0
## O rastro dentro da cratera sai: a caixa do decalque cortada pela cratera aparecia como quadrado.
const TRAIL_CLEAR_SHARE: float = 1.3

## Curva atrás do alvo travado: leve (referência: as magias de Elden Ring e o Magic Missile de
## Diablo/Skyrim curvam pouco; míssil teleguiado de verdade tira a mira do jogo).
const HOMING_DEGREES_PER_SECOND: float = 60.0
const HOMING_GIVE_UP_DEGREES: float = 80.0
const HOMING_AIM_HEIGHT: float = 0.6

var energy: float = 0.0
## Quem arremessou: fica fora do queimado.
var caster: Node3D
## Raio da tempestade (LightningStrikes): o estrago da bola, mas sem a bola de poder nem o estouro
## dela (pedido do dono); fica o clarão, as faíscas e a fumaça, e o trovão é da Storm.
var is_bolt: bool = false

## Alvo travado: o voo curva de leve até ele (HOMING_DEGREES_PER_SECOND), sem virar um míssil.
var homing_target: Node3D

var _direction: Vector3 = Vector3.FORWARD
var _travelled: float = 0.0
var _has_exploded: bool = false
var _trail: FireballTrail
var _charge_ratio: float = 0.0
## O clarão do aviso de carga cheia (1 no início, volta a 0).
var _flare: float = 0.0
var _flight_seconds: float = 0.0
var _core_start_scale: Vector3 = Vector3.ONE
var _core_end_scale: Vector3 = Vector3.ONE

@onready var _orb: MeshInstance3D = $Orb
@onready var _glow: OmniLight3D = $Glow
@onready var _flames: GPUParticles3D = $Flames
@onready var _trail_embers: GPUParticles3D = $Embers
@onready var _wind: GPUParticles3D = $Wind
@onready var _swirl: FireballSwirl = $Swirl
@onready var _burst: Node3D = $Burst
@onready var _fire: MeshInstance3D = $Burst/Fire
@onready var _core: MeshInstance3D = $Burst/Core
@onready var _burst_swirl: FireballSwirl = $Burst/BurstSwirl
@onready var _flash: MeshInstance3D = $Burst/Flash
@onready var _blobs: GPUParticles3D = $Burst/Blobs
@onready var _sparks: GPUParticles3D = $Burst/Sparks
@onready var _burst_embers: GPUParticles3D = $Burst/Embers
@onready var _smoke: GPUParticles3D = $Burst/Smoke
@onready var _light: OmniLight3D = $Burst/Light


func _ready() -> void:
	set_physics_process(false)
	set_charge(0.0)
	_burst_swirl.stop()


## Anda um passo e testa o caminho dele com um raio: o que tocar explode a bola ali.
func _physics_process(delta: float) -> void:
	var step: float = SPEED * delta
	var from: Vector3 = global_position

	_direction = curved_toward(from, _direction, homing_target, delta)

	var to: Vector3 = from + _direction * step
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, HIT_MASK)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	if not hit.is_empty():
		explode(hit.position, hit.normal, hit.collider)

		return

	global_position = to
	_travelled += step
	_grow(delta)
	if _trail:
		_trail.advance(step)

	if _travelled >= MAX_RANGE:
		explode(to, -_direction, null)


## Vira direction até target, no máximo degrees_per_second; alvo atrás (já passou), colado ou morto
## devolve direction sem mudar.
static func curved_toward(
	from: Vector3,
	direction: Vector3,
	target: Node3D,
	delta: float,
	degrees_per_second: float = HOMING_DEGREES_PER_SECOND
) -> Vector3:
	var to_target: Vector3
	var angle: float

	if target == null or not is_instance_valid(target):
		return direction

	to_target = target.global_position + Vector3.UP * HOMING_AIM_HEIGHT - from
	angle = direction.angle_to(to_target)

	if (
		to_target.is_zero_approx()
		or is_zero_approx(angle)
		or angle > deg_to_rad(HOMING_GIVE_UP_DEGREES)
	):
		return direction

	return direction.slerp(
		to_target.normalized(), minf(deg_to_rad(degrees_per_second) * delta / angle, 1.0)
	)


## Raio do estrago dessa energia.
static func radius_for(blast_energy: float) -> float:
	return lerpf(WEAK_RADIUS, STRONG_RADIUS, FireballSpell.charge_for(blast_energy))


## Raio da bola na mão com a carga de 0 a 1: nasce uma faísca na palma e cresce por igual enquanto
## segura, até o tamanho máximo na carga cheia.
static func ball_radius_for(charge_ratio: float) -> float:
	return lerpf(MIN_BALL_RADIUS, MAX_BALL_RADIUS, clampf(charge_ratio, 0.0, 1.0))


## Quantas vezes a bola dessa carga (0 a 1) incha no voo: nada até GROWTH_MIN_CHARGE, FLIGHT_GROWTH
## cheia.
static func flight_growth_for(charge_ratio: float) -> float:
	var share: float = clampf(inverse_lerp(GROWTH_MIN_CHARGE, 1.0, charge_ratio), 0.0, 1.0)

	return lerpf(1.0, FLIGHT_GROWTH, share)


## Raio da bola dessa carga depois de seconds de voo: sai do tamanho da mão e incha depressa no
## começo, devagar no fim.
static func flight_radius_for(charge_ratio: float, seconds: float) -> float:
	var progress: float = clampf(seconds / GROWTH_SECONDS, 0.0, 1.0)
	var eased: float = 1.0 - (1.0 - progress) * (1.0 - progress)

	return ball_radius_for(charge_ratio) * lerpf(1.0, flight_growth_for(charge_ratio), eased)


## Quanto a bola desce no gradiente de fogo com a carga (0 a 1): sobe (amarela) no começo e desce
## (vermelha) cheia, devagar nas pontas e depressa no meio da carga.
static func heat_shift_for(charge_ratio: float) -> float:
	var heating: float = smoothstep(0.0, 1.0, charge_ratio)

	return lerpf(HEAT_SHIFT.x, HEAT_SHIFT.y, heating)


static func glow_color_for(charge_ratio: float) -> Color:
	return FAINT_GLOW_COLOR.lerp(FULL_GLOW_COLOR, clampf(charge_ratio, 0.0, 1.0))


## Tamanho, cor e brilho da bola na mão pela carga (0 a 1).
func set_charge(charge_ratio: float) -> void:
	var radius: float = ball_radius_for(charge_ratio)
	var heat_shift: float = heat_shift_for(charge_ratio)

	_set_ball_radius(radius)
	_orb.set_instance_shader_parameter(&"heat_shift", heat_shift)
	_flames.set_instance_shader_parameter(&"heat_shift", heat_shift)
	_swirl.set_charge(charge_ratio, radius, heat_shift)
	_glow.light_energy = (
		lerpf(MIN_GLOW_ENERGY, MAX_GLOW_ENERGY, charge_ratio) + _flare * FLARE_ENERGY
	)
	_glow.omni_range = lerpf(MIN_GLOW_RANGE, MAX_GLOW_RANGE, charge_ratio)
	_glow.light_color = glow_color_for(charge_ratio)


## Clarão rápido da luz da bola (o aviso de carga cheia): sobe de uma vez e volta devagar.
func flare() -> void:
	_flare = 1.0
	create_tween().tween_property(self, ^"_flare", 0.0, FLARE_SECONDS).set_ease(Tween.EASE_OUT)


## Solta a bola rumo a direction com a energia da carga; daí em diante ela voa sozinha.
func launch(direction: Vector3, launch_energy: float, thrower: Node3D) -> void:
	var charge_ratio: float = FireballSpell.charge_for(launch_energy)
	var up: Vector3 = Vector3.FORWARD if absf(direction.normalized().y) > 0.99 else Vector3.UP

	_direction = direction.normalized()
	energy = launch_energy
	caster = thrower
	_charge_ratio = charge_ratio
	_swirl.stop()
	# Os anéis nascem de frente para o voo (quad de frente para +Z do nó).
	_wind.global_basis = Basis.looking_at(_direction, up)
	_wind.emitting = true

	# Bola fraca não queima o chão: sem FireballTrail, o voo não procura grama.
	if FireballTrail.leaves_trail(charge_ratio):
		_trail = FireballTrail.new(self, ball_radius_for(charge_ratio), thrower)
		_trail.open_ground(
			_direction, ball_radius_for(charge_ratio) * flight_growth_for(charge_ratio), MAX_RANGE
		)

	_trail_embers.emitting = true
	set_physics_process(true)


## Quem arremessou, se ainda existe: a bola voa sozinha e pode estourar depois que ele saiu (o
## caster solto apontaria para um nó já apagado, e guardá-lo num Node3D tipado é erro).
func live_caster() -> Node3D:
	return caster if is_instance_valid(caster) else null


## Raio da bola: o disco, as labaredas, os anéis de vento e o alcance do queimado.
func _set_ball_radius(radius: float) -> void:
	var flame_process: ParticleProcessMaterial = _flames.process_material
	var wind_process: ParticleProcessMaterial = _wind.process_material

	_orb.scale = Vector3.ONE * radius * ORB_QUAD_SHARE
	flame_process.emission_sphere_radius = radius * 0.6
	flame_process.scale_min = radius * 0.9
	flame_process.scale_max = radius * 1.6
	wind_process.scale_min = radius * WIND_SIZE_SHARE
	wind_process.scale_max = radius * WIND_SIZE_SHARE * 1.2

	if _trail:
		_trail.ball_radius = radius


func _grow(delta: float) -> void:
	_flight_seconds += delta

	if _flight_seconds > GROWTH_SECONDS + delta:
		return

	_set_ball_radius(flight_radius_for(_charge_ratio, _flight_seconds))


## Estoura em point (normal = para fora da superfície atingida; collider = o que foi atingido, ou
## null no ar). Chamar no passo de física.
func explode(point: Vector3, normal: Vector3, collider: Object) -> void:
	var radius: float = radius_for(energy)
	var impact: Impact = Impact.new(point, _direction, radius, energy)

	if _has_exploded:
		return

	_has_exploded = true
	set_physics_process(false)
	global_position = point
	Destruction.strike(impact, self)

	if _trail:
		_trail.finish()

	ScorchTrail.clear_around(get_tree(), point, radius * TRAIL_CLEAR_SHARE)
	Destruction.shake_cameras(point, energy * SHAKE_SHARE, self)
	_mark_surface(collider, point, normal, radius)

	if is_bolt:
		_play_bolt_hit(radius, normal)

		return

	_play_boom(point)
	_play_burst(radius, normal)
	exploded.emit(impact)


## Cova chamuscada no chão de cratera, se foi nele que a bola bateu; noutra superfície, mancha de
## queimado. No ar não marca nada.
func _mark_surface(collider: Object, point: Vector3, normal: Vector3, radius: float) -> void:
	var body: Node = collider as Node
	var ground: BlastGround = body.get_parent() as BlastGround if body != null else null

	if body == null:
		return

	if ground == null:
		ScorchMark.place(get_tree().root, point, normal, radius)

		return

	ground.keep_clear_of = live_caster()
	ground.keep_clear_radius = CASTER_SAFE_RADIUS
	ground.dig_crater(point, radius * CRATER_SHARE, radius * CRATER_DEPTH_SHARE)
	ground.scorch(point, radius * SCORCH_SHARE, SCORCH_AMOUNT)
	Destruction.release_unsupported(point, radius * CRATER_SHARE * BlastGround.RIM_REACH, self)


## Onde o raio bate: clarão, luz, faíscas, brasas e fumaça, sem fogo nem bola de poder.
func _play_bolt_hit(radius: float, normal: Vector3) -> void:
	var tween: Tween = create_tween()

	_orb.visible = false
	_glow.visible = false
	_swirl.stop()
	_flames.emitting = false
	_trail_embers.emitting = false
	_wind.emitting = false
	_flash.visible = true
	_light.visible = true
	_burst.global_position = global_position + normal * radius * BURST_SIZE_SHARE * BURST_LIFT_SHARE
	_flash.scale = Vector3.ONE * radius * FLASH_SIZE_SHARE
	_light.omni_range = radius * LIGHT_RANGE_SHARE
	_light.light_energy = LIGHT_ENERGY
	_sparks.restart()
	_burst_embers.restart()
	_smoke.restart()
	tween.tween_method(_set_flash, 1.0, 0.0, FLASH_SECONDS)
	tween.parallel().tween_property(_light, "light_energy", 0.0, FLASH_SECONDS)
	tween.tween_interval(LINGER_SECONDS)
	tween.tween_callback(queue_free)


func _play_burst(radius: float, normal: Vector3) -> void:
	var size: float = radius * BURST_SIZE_SHARE
	var blob_process: ParticleProcessMaterial = _blobs.process_material
	var ember_process: ParticleProcessMaterial = _burst_embers.process_material
	var smoke_process: ParticleProcessMaterial = _smoke.process_material
	var tween: Tween = create_tween().set_parallel(true)
	var core_life: float = CORE_OPEN_SECONDS + CORE_HOLD_SECONDS + CORE_FADE_SECONDS

	_orb.visible = false
	_glow.visible = false
	_swirl.stop()
	_flames.emitting = false
	_trail_embers.emitting = false
	_wind.emitting = false
	# As partículas do estouro já estão visíveis, sem nada aceso: partícula que fica visível
	# pergunta à thread de desenho se está parada e espera por ela (GPUParticles3D, 4.7).
	_fire.visible = true
	_core.visible = true
	_core_start_scale = _orb.scale
	_core_end_scale = Vector3.ONE * radius * CORE_RADIUS_SHARE * ORB_QUAD_SHARE
	_core.set_instance_shader_parameter(&"heat_shift", HEAT_SHIFT.y)
	_burst_swirl.set_charge(1.0, _orb.scale.x / ORB_QUAD_SHARE, HEAT_SHIFT.y)
	_burst_swirl.visible = true
	_burst_swirl.set_process(true)
	_flash.visible = true
	_light.visible = true
	_burst.global_position = global_position + normal * size * BURST_LIFT_SHARE
	_fire.scale = Vector3.ONE * size * BURST_START_SHARE
	_flash.scale = Vector3.ONE * radius * FLASH_SIZE_SHARE
	_light.omni_range = radius * LIGHT_RANGE_SHARE
	_shape_power_ball(0.0)
	blob_process.emission_sphere_radius = radius * BLOB_SPREAD_SHARE
	blob_process.scale_min = radius * BLOB_SIZE_SHARE
	blob_process.scale_max = radius * BLOB_SIZE_SHARE * 1.8
	ember_process.emission_sphere_radius = radius * EMBER_SPREAD_SHARE
	smoke_process.emission_sphere_radius = radius * SMOKE_SPREAD_SHARE
	smoke_process.scale_min = radius * SMOKE_SIZE_SHARE
	smoke_process.scale_max = radius * SMOKE_SIZE_SHARE * 1.8
	_blobs.restart()
	_sparks.restart()
	_burst_embers.restart()

	(
		tween
		. tween_property(_fire, "scale", Vector3.ONE * size, BURST_SECONDS * 0.4)
		. set_trans(Tween.TRANS_EXPO)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_method(_shape_power_ball, 0.0, core_life, core_life)
	tween.tween_method(_set_fire.bind(&"age"), 0.0, 1.0, BURST_SECONDS)
	(
		tween
		. tween_method(_set_fire.bind(&"frame_progress"), 0.0, 1.0, BURST_SECONDS)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_OUT)
	)
	# No fim do flipbook o fogo já sumiu: o quad deixa de ser desenhado em vez de ficar transparente
	# na tela até a bola sair.
	tween.tween_callback(_fire.hide).set_delay(BURST_SECONDS)
	# A fumaça só quando a bola de poder começa a sumir: antes ela a cobria de marrom.
	tween.tween_callback(_smoke.restart).set_delay(CORE_OPEN_SECONDS + CORE_HOLD_SECONDS)
	tween.tween_method(_set_flash, 1.0, 0.0, FLASH_SECONDS)
	tween.tween_interval(LINGER_SECONDS)
	tween.chain().tween_callback(queue_free)


func _set_fire(value: float, parameter: StringName) -> void:
	_fire.set_instance_shader_parameter(parameter, value)


## A bola de poder do estouro seconds depois de bater: abre rápido do tamanho da bola em voo ao do
## estrago, pulsa acesa com as espirais girando em volta e a luz batendo junto, e no fim incha e
## apaga devagar, as espirais um pouco depois, abrindo para fora.
func _shape_power_ball(seconds: float) -> void:
	var opening: float = clampf(seconds / CORE_OPEN_SECONDS, 0.0, 1.0)
	var opened: float = 1.0 - pow(1.0 - opening, 3.0)
	var fade_start: float = CORE_OPEN_SECONDS + CORE_HOLD_SECONDS
	var fading: float = smoothstep(0.0, 1.0, (seconds - fade_start) / CORE_FADE_SECONDS)
	var pulse: float = 1.0 + sin(seconds * TAU * CORE_PULSE_HZ) * CORE_PULSE_SHARE * (1.0 - fading)
	var growth: float = lerpf(1.0, CORE_DISSIPATE_GROWTH, fading)
	var core_scale: Vector3 = _core_start_scale.lerp(_core_end_scale, opened) * pulse * growth
	var swirl_reach: float = FireballSwirl.reach_for(core_scale.x / ORB_QUAD_SHARE)
	var flash: float = lerpf(1.0, 0.5, opening)
	var emerging: float = smoothstep(CORE_EMERGE_SECONDS.x, CORE_EMERGE_SECONDS.y, seconds)

	_core.scale = core_scale
	_core.set_instance_shader_parameter(&"opacity", emerging * (1.0 - fading))
	_burst_swirl.scale = Vector3.ONE * swirl_reach * lerpf(1.0, SWIRL_DRIFT_SHARE, fading)
	_burst_swirl.set_instance_shader_parameter(&"opacity", 1.0 - smoothstep(0.1, 1.0, fading))
	_light.light_energy = LIGHT_ENERGY * flash * pulse * (1.0 - fading)


func _play_boom(point: Vector3) -> void:
	var boom: AudioStreamPlayer3D = Destruction.play_sound_at(
		FireballSounds.burst_for(FireballSpell.charge_for(energy)), point, energy, self
	)

	boom.unit_size = BOOM_UNIT_SIZE
	Destruction.boost(boom, BOOM_BOOST_DB)
	boom.attenuation_filter_db = 0.0


func _set_flash(strength: float) -> void:
	_flash.set_instance_shader_parameter(&"strength", strength)
