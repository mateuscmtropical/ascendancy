class_name Fireball
extends Node3D
## A bola de fogo da FireballSpell. Na mão cresce com a carga (set_charge), esquenta do amarelo ao
## laranja e ao vermelho e suga energia do ar num vórtice de fitas espirais (FireballSwirl);
## arremessada (launch) voa
## reta, movida por script com um raio por passo de física, e explode no que tocar (mundo ou
## quebrável) ou no fim do alcance: Impact em Destruction com a energia da carga, estouro curto e
## seco de fogo (flipbook simulado de art/vfx/flipbooks, que esfria em fumaça), clarão, faíscas e
## luz, e, se bateu num BlastGround, uma cova chamuscada do tamanho da energia; em qualquer outra
## superfície, uma mancha de carvão com brasa que esfria (ScorchMark). No voo solta brasas que ficam
## no rastro e, carregada e baixa sobre a grama, queima o chão (FireballTrail); o estouro deixa brasas subindo
## e fumaça. Antes de launch não anda nem bate em nada
## (EffectPrewarm pode acender tudo). Apaga-se sozinha quando a última brasa e a fumaça somem.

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
const MIN_GLOW_RANGE: float = 2.0
const MAX_GLOW_RANGE: float = 5.0
## A cor da carga: quanto a bola desce no gradiente de fogo (fireball_orb.gdshader), de clara e
## amarela na faísca a laranja e vermelha cheia, e a luz dela junto.
const HEAT_SHIFT: Vector2 = Vector2(0.1, -0.5)
const FAINT_GLOW_COLOR: Color = Color(1.0, 0.78, 0.4)
const FULL_GLOW_COLOR: Color = Color(1.0, 0.28, 0.08)
## Estouro visível em relação ao raio do estrago: o fogo nasce menor e abre depressa.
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
const LINGER_SECONDS: float = 3.4
const BOOM_SOUND: AudioStream = preload("res://art/audio/fireball_boom.tres")

var energy: float = 0.0
## Quem arremessou: fica fora do queimado.
var caster: Node3D

var _direction: Vector3 = Vector3.FORWARD
var _travelled: float = 0.0
var _has_exploded: bool = false
var _trail: FireballTrail

@onready var _orb: MeshInstance3D = $Orb
@onready var _glow: OmniLight3D = $Glow
@onready var _flames: GPUParticles3D = $Flames
@onready var _trail_embers: GPUParticles3D = $Embers
@onready var _swirl: FireballSwirl = $Swirl
@onready var _burst: Node3D = $Burst
@onready var _fire: MeshInstance3D = $Burst/Fire
@onready var _flash: MeshInstance3D = $Burst/Flash
@onready var _blobs: GPUParticles3D = $Burst/Blobs
@onready var _sparks: GPUParticles3D = $Burst/Sparks
@onready var _burst_embers: GPUParticles3D = $Burst/Embers
@onready var _smoke: GPUParticles3D = $Burst/Smoke
@onready var _light: OmniLight3D = $Burst/Light


func _ready() -> void:
	set_physics_process(false)
	set_charge(0.0)


## Anda um passo e testa o caminho dele com um raio: o que tocar explode a bola ali.
func _physics_process(delta: float) -> void:
	var step: float = SPEED * delta
	var from: Vector3 = global_position
	var to: Vector3 = from + _direction * step
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, HIT_MASK)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	if not hit.is_empty():
		explode(hit.position, hit.normal, hit.collider)

		return

	global_position = to
	_travelled += step
	if _trail:
		_trail.advance(step)

	if _travelled >= MAX_RANGE:
		explode(to, -_direction, null)


## Raio do estrago dessa energia.
static func radius_for(blast_energy: float) -> float:
	return lerpf(WEAK_RADIUS, STRONG_RADIUS, FireballSpell.charge_for(blast_energy))


## Raio da bola na mão com a carga de 0 a 1: nasce uma faísca na palma e cresce por igual enquanto
## segura, até o tamanho máximo na carga cheia.
static func ball_radius_for(charge_ratio: float) -> float:
	return lerpf(MIN_BALL_RADIUS, MAX_BALL_RADIUS, clampf(charge_ratio, 0.0, 1.0))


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
	var flame_process: ParticleProcessMaterial = _flames.process_material

	_orb.scale = Vector3.ONE * radius * ORB_QUAD_SHARE
	_orb.set_instance_shader_parameter(&"heat_shift", heat_shift)
	_flames.set_instance_shader_parameter(&"heat_shift", heat_shift)
	_swirl.set_charge(charge_ratio, radius, heat_shift)
	_glow.light_energy = lerpf(MIN_GLOW_ENERGY, MAX_GLOW_ENERGY, charge_ratio)
	_glow.omni_range = lerpf(MIN_GLOW_RANGE, MAX_GLOW_RANGE, charge_ratio)
	_glow.light_color = glow_color_for(charge_ratio)
	flame_process.emission_sphere_radius = radius * 0.6
	flame_process.scale_min = radius * 0.9
	flame_process.scale_max = radius * 1.6


## Solta a bola rumo a direction com a energia da carga; daí em diante ela voa sozinha.
func launch(direction: Vector3, launch_energy: float, thrower: Node3D) -> void:
	var charge_ratio: float = FireballSpell.charge_for(launch_energy)

	_direction = direction.normalized()
	energy = launch_energy
	caster = thrower
	_swirl.stop()

	# Bola fraca não queima o chão: sem FireballTrail, o voo não procura grama.
	if FireballTrail.leaves_trail(charge_ratio):
		_trail = FireballTrail.new(self, ball_radius_for(charge_ratio), thrower)

	_trail_embers.emitting = true
	set_physics_process(true)


## Quem arremessou, se ainda existe: a bola voa sozinha e pode estourar depois que ele saiu (o
## caster solto apontaria para um nó já apagado, e guardá-lo num Node3D tipado é erro).
func live_caster() -> Node3D:
	return caster if is_instance_valid(caster) else null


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
	Destruction.play_sound_at(BOOM_SOUND, point, energy, self)
	Destruction.shake_cameras(point, energy * SHAKE_SHARE, self)
	_mark_surface(collider, point, normal, radius)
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


func _play_burst(radius: float, normal: Vector3) -> void:
	var size: float = radius * BURST_SIZE_SHARE
	var blob_process: ParticleProcessMaterial = _blobs.process_material
	var ember_process: ParticleProcessMaterial = _burst_embers.process_material
	var smoke_process: ParticleProcessMaterial = _smoke.process_material
	var tween: Tween = create_tween().set_parallel(true)

	_orb.visible = false
	_glow.visible = false
	_swirl.stop()
	_flames.emitting = false
	_trail_embers.emitting = false
	# As partículas do estouro já estão visíveis, sem nada aceso: partícula que fica visível
	# pergunta à thread de desenho se está parada e espera por ela (GPUParticles3D, 4.7).
	_fire.visible = true
	_flash.visible = true
	_light.visible = true
	_burst.global_position = global_position + normal * size * BURST_LIFT_SHARE
	_fire.scale = Vector3.ONE * size * BURST_START_SHARE
	_flash.scale = Vector3.ONE * radius * FLASH_SIZE_SHARE
	_light.omni_range = radius * LIGHT_RANGE_SHARE
	_light.light_energy = LIGHT_ENERGY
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
	_smoke.restart()

	(
		tween
		. tween_property(_fire, "scale", Vector3.ONE * size, BURST_SECONDS * 0.4)
		. set_trans(Tween.TRANS_EXPO)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_method(_set_fire.bind(&"age"), 0.0, 1.0, BURST_SECONDS)
	(
		tween
		. tween_method(_set_fire.bind(&"frame_progress"), 0.0, 1.0, BURST_SECONDS)
		. set_trans(Tween.TRANS_SINE)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_method(_set_flash, 1.0, 0.0, FLASH_SECONDS)
	tween.tween_property(_light, "light_energy", 0.0, LIGHT_SECONDS)
	tween.tween_interval(LINGER_SECONDS)
	tween.chain().tween_callback(queue_free)


func _set_fire(value: float, parameter: StringName) -> void:
	_fire.set_instance_shader_parameter(parameter, value)


func _set_flash(strength: float) -> void:
	_flash.set_instance_shader_parameter(&"strength", strength)
