class_name CleaveEffect
extends Node3D
## Visual da magia de corte em linha: clarão curto na saída e uma lâmina em meia-lua que voa de
## origin até origin + direction * length. De trás do ombro (a câmera do jogador) a lâmina é o arco
## largo em pé (Wave), de frente para o rumo, com o fio aceso deitado de lado a lado; de cima e de
## lado, a meia-lua deitada. Atrás dela ficam faíscas, uma luz que corre junto e poeira levantada do
## chão. Em cada coisa que ela cruza: estouro de poeira, lascas e faíscas, e um risco de luz pintado
## na superfície (decal) que some devagar, e um tranco nas câmeras do tamanho da energia. Nada
## fica deitado ao longo do rumo: visto de trás, encurtaria num espeto. Largura, brilho e duração
## crescem com a energia (a mesma escala logarítmica 300..3000 de ExplosionEffect).
## Com o golpe inclinado (Impact.roll) a lâmina, as faíscas e o risco inclinam junto; a poeira segue
## no chão. Só visual: a quebra é o Impact de quem chama. O nó precisa estar na árvore antes de
## play e se apaga sozinho no fim.
## Nenhuma partícula troca de visível, nem no golpe nem no que a lâmina cruza: GPUParticles3D que
## passa a visível pergunta à thread de desenho se está parada e o jogo espera a resposta. A cena já
## nasce à vista com tudo o que se vê escondido (clarão, lâmina, luzes) e as partículas paradas, e
## os estouros do que ela cruza (MAX_HITS) são montados antes, parados e já à vista.

## Metros por segundo da lâmina: 25 m em meio segundo, devagar o bastante para se ver passar.
const SLASH_SPEED: float = 50.0
## Largura da lâmina, em metros.
const WEAK_WIDTH: float = 4.0
const STRONG_WIDTH: float = 8.0
const WEAK_GLOW: float = 0.75
const STRONG_GLOW: float = 1.3
## Espessura do fio da lâmina, em metros (halo incluído).
const WEAK_LINE_THICKNESS: float = 0.22
const STRONG_LINE_THICKNESS: float = 0.42
const EDGE_THICKNESS_SHARE: float = 1.6
## Quanto o risco de luz nas superfícies cortadas demora para sumir depois que a lâmina passou.
const WEAK_LINGER_SECONDS: float = 1.2
const STRONG_LINGER_SECONDS: float = 1.8
## Parte final do voo em que a lâmina se desfaz.
const SLASH_FADE_SHARE: float = 0.3
const FLASH_SECONDS: float = 0.16
const FLASH_LIGHT_ENERGY: float = 8.0
const GLOW_LIGHT_ENERGY: float = 3.0
const WEAK_DUST_RATIO: float = 0.5
## As faíscas nascem ao longo do fio da lâmina: meia largura dela e a folga em altura e no rumo.
const SPARKLE_SPREAD_SHARE: float = 0.45
const SPARKLE_HEIGHT: float = 0.08
const SPARKLE_DEPTH: float = 0.25
## O risco nas superfícies: fundura da projeção ao longo do rumo (pega a face cortada e o que fica
## logo atrás dela) e altura da faixa pela espessura do fio.
const SCAR_DEPTH: float = 3.0
const SCAR_THICKNESS_SHARE: float = 0.7
const SCAR_EMISSION_ENERGY: float = 2.6
## O que a lâmina cruza (mundo e quebráveis) solta poeira, lascas e faíscas, até MAX_HITS vezes.
const HIT_MASK: int = Destruction.WORLD_LAYER | Destruction.BREAKABLE_LAYER
const MAX_HITS: int = 6
## Depois de cruzar uma coisa, a próxima é procurada daqui para a frente.
const HIT_STEP: float = 1.5
## A poeira do caminho nasce no chão, se houver chão até esta distância abaixo da lâmina.
const GROUND_PROBE: float = 4.0
const DUST_ABOVE_GROUND: float = 0.15
## A linha que procura o que a lâmina cruza passa este tanto acima do corte: no plano exato do
## corte ela correria pela junta de um morro já fatiado sem tocar em nada.
const HIT_PROBE_LIFT: float = 0.12
## O tranco de cada coisa cruzada, em relação ao de uma explosão da mesma energia: a lâmina corta,
## não estoura.
const HIT_SHAKE_SHARE: float = 0.1

## Alvo travado: o voo da lâmina curva de leve até ele (FireballPath.curved_toward).
var homing_target: Node3D
## Falso no corte riscado: a lâmina dele é uma só (CleaveRibbon), e aqui ficam só o clarão, a
## poeira, as faíscas e o risco nas superfícies de cada trecho.
var shows_blade: bool = true

var _has_played: bool = false
var _linger_seconds: float = WEAK_LINGER_SECONDS
var _energy: float = 0.0
## O risco das superfícies olha ao longo do rumo: X de lado a lado, -Y para a frente (decal
## projeta em -Y).
var _scar_basis: Basis = Basis.IDENTITY
var _direction: Vector3 = Vector3.FORWARD
var _up: Vector3 = Vector3.UP
var _length: float = 0.0
var _travelled: float = 0.0
## Os estouros do que a lâmina cruza, prontos e parados, e quantos já saíram.
var _bursts: Array[Node3D] = []
var _used_bursts: int = 0

@onready var _flash: MeshInstance3D = $Flash
@onready var _light: OmniLight3D = $Light
@onready var _slash: Node3D = $Slash
@onready var _crescent: MeshInstance3D = $Slash/Crescent
@onready var _wave: MeshInstance3D = $Slash/Wave
@onready var _edge: MeshInstance3D = $Slash/Edge
@onready var _wake: Node3D = $Wake
@onready var _glow: OmniLight3D = $Wake/Glow
@onready var _dust: GPUParticles3D = $Wake/Dust
@onready var _sparkles: GPUParticles3D = $Wake/Sparkles
@onready var _hit: Node3D = $Hit
@onready var _scar: Decal = $Scar


func _ready() -> void:
	set_physics_process(false)
	_bursts.append(_hit)


func _physics_process(delta: float) -> void:
	var step: float = minf(SLASH_SPEED * delta, _length - _travelled)
	var slash_scale: Vector3 = _slash.scale
	var rate: float = CleaveSpell.HOMING_DEGREES_PER_SECOND
	var next: Vector3
	var up: Vector3

	if not is_instance_valid(homing_target) or not homing_target.is_inside_tree():
		homing_target = null

	_direction = FireballPath.curved_toward(
		_slash.global_position, _direction, homing_target, delta, rate
	)
	next = _slash.global_position + _direction * step
	up = Vector3.FORWARD if absf(_direction.dot(_up)) > 0.99 else _up
	_slash.look_at_from_position(next, next + _direction, up)
	_slash.scale = slash_scale
	_wake.global_position = next
	_travelled += step

	if _travelled >= _length:
		set_physics_process(false)


## Largura da lâmina em meia-lua com essa energia; o golpe (CleaveSpell) corta a mesma faixa.
static func width_of(energy: float) -> float:
	return lerpf(WEAK_WIDTH, STRONG_WIDTH, ExplosionEffect.strength_of(energy))


## Energia do tranco nas câmeras em cada coisa que a lâmina dessa energia cruza.
static func hit_shake_energy(energy: float) -> float:
	return energy * HIT_SHAKE_SHARE


## Os MAX_HITS estouros do que a lâmina cruza já estão montados?
func has_all_bursts() -> bool:
	return _bursts.size() >= MAX_HITS


## Monta mais um estouro (três partículas paradas, já à vista). Quem guarda a lâmina pronta
## (CleaveEffectStock) chama um por passo; play monta os que faltarem.
func build_burst() -> void:
	var burst: Node3D = _hit.duplicate()

	add_child(burst)
	_bursts.append(burst)


## Solta a lâmina de impact: da saída dela ao longo do rumo (deitado, não vertical) até o fim.
func play(impact: Impact) -> void:
	var origin: Vector3 = impact.origin
	var direction: Vector3 = impact.direction
	var length: float = impact.length
	var energy: float = impact.energy
	var strength: float = ExplosionEffect.strength_of(energy)
	var travel_seconds: float = length / SLASH_SPEED
	var width: float = impact.half_width * 2.0
	var glow: float = lerpf(WEAK_GLOW, STRONG_GLOW, strength)
	var thickness: float = lerpf(WEAK_LINE_THICKNESS, STRONG_LINE_THICKNESS, strength)
	var sparkle_process: ParticleProcessMaterial = _sparkles.process_material
	var side: Vector3 = impact.side_axis()
	var up: Vector3 = impact.blade_plane().normal
	var tween: Tween

	if _has_played:
		return

	while not has_all_bursts():
		build_burst()

	_has_played = true
	_energy = energy
	_linger_seconds = lerpf(WEAK_LINGER_SECONDS, STRONG_LINGER_SECONDS, strength)
	_scar_basis = Basis(side, -direction, side.cross(-direction))
	look_at_from_position(origin, origin + direction, up)
	_flash.visible = true
	_light.visible = true
	_glow.visible = true
	_slash.visible = shows_blade

	_slash.scale = Vector3.ONE * width
	_edge.set_instance_shader_parameter(&"thickness", thickness * EDGE_THICKNESS_SHARE)
	_scar.size = Vector3(width, SCAR_DEPTH, thickness * SCAR_THICKNESS_SHARE)
	_scar.emission_energy = SCAR_EMISSION_ENERGY * glow
	sparkle_process.emission_box_extents = Vector3(
		width * SPARKLE_SPREAD_SHARE, SPARKLE_HEIGHT, SPARKLE_DEPTH
	)
	_lay_dust_on_ground(origin, direction)
	_set_glow(glow)
	_dust.amount_ratio = lerpf(WEAK_DUST_RATIO, 1.0, strength)
	_dust.emitting = true
	_sparkles.emitting = true
	_light.light_energy = FLASH_LIGHT_ENERGY * glow

	tween = create_tween()
	tween.set_parallel(true)
	_burst_where_it_crosses(tween, origin + up * HIT_PROBE_LIFT, direction, length)
	tween.tween_method(_set_parameter.bind(_flash, &"strength"), 1.0, 0.0, FLASH_SECONDS)
	tween.tween_property(_light, "light_energy", 0.0, FLASH_SECONDS * 2.0)

	if is_instance_valid(homing_target) and homing_target.is_inside_tree():
		_direction = direction
		_up = up
		_length = length
		_travelled = 0.0
		set_physics_process(true)
	else:
		tween.tween_property(_slash, "position:z", -length, travel_seconds)
		tween.tween_property(_wake, "position:z", -length, travel_seconds)

	_set_slash_fade(1.0)
	tween.tween_method(_set_slash_fade, 1.0, 0.0, travel_seconds * SLASH_FADE_SHARE).set_delay(
		travel_seconds * (1.0 - SLASH_FADE_SHARE)
	)
	tween.tween_callback(_end_slash).set_delay(travel_seconds)
	tween.tween_interval(travel_seconds + _linger_seconds)
	tween.chain().tween_callback(queue_free)


## A lâmina chegou ao fim: some, e poeira e faíscas param de nascer (as que já saíram terminam).
func _end_slash() -> void:
	set_physics_process(false)
	_slash.visible = false
	_glow.light_energy = 0.0
	_dust.emitting = false
	_sparkles.emitting = false


## A poeira do caminho fica em pé e desce para o chão que houver debaixo da saída do corte.
func _lay_dust_on_ground(origin: Vector3, direction: Vector3) -> void:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + Vector3.DOWN * GROUND_PROBE, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	var at: Vector3 = origin

	if not hit.is_empty():
		at = hit.position + Vector3.UP * DUST_ABOVE_GROUND

	_dust.global_transform = Transform3D(Basis.looking_at(direction), at)


## Marca um estouro e um risco de luz em cada superfície que a linha do corte cruza, para o
## instante em que a lâmina chega lá.
func _burst_where_it_crosses(
	tween: Tween, start: Vector3, direction: Vector3, length: float
) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var end: Vector3 = start + direction * length
	var travelled: float = 0.0

	for hit_index in MAX_HITS:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			start + direction * travelled, end, HIT_MASK
		)
		var hit: Dictionary = space.intersect_ray(query)

		if hit.is_empty():
			return

		travelled = start.distance_to(hit.position)
		tween.tween_callback(_burst_at.bind(hit.position)).set_delay(travelled / SLASH_SPEED)
		travelled += HIT_STEP

		if travelled >= length:
			return


func _burst_at(point: Vector3) -> void:
	var burst: Node3D = _bursts[_used_bursts]
	var scar: Decal = _scar.duplicate()
	var tween: Tween = create_tween().set_parallel(true)

	_used_bursts += 1
	burst.global_position = point

	for particles: GPUParticles3D in burst.get_children():
		particles.restart()

	Destruction.shake_cameras(point, hit_shake_energy(_energy), self)
	add_child(scar)
	scar.global_transform = Transform3D(_scar_basis, point)
	scar.visible = true
	(
		tween
		. tween_property(scar, "emission_energy", 0.0, _linger_seconds)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_IN)
	)
	tween.tween_property(scar, "modulate:a", 0.0, _linger_seconds).set_ease(Tween.EASE_IN)


func _set_glow(glow: float) -> void:
	_crescent.set_instance_shader_parameter(&"glow", glow)
	_wave.set_instance_shader_parameter(&"glow", glow)
	_edge.set_instance_shader_parameter(&"glow", glow)


func _set_slash_fade(fade: float) -> void:
	_crescent.set_instance_shader_parameter(&"fade", fade)
	_wave.set_instance_shader_parameter(&"fade", fade)
	_edge.set_instance_shader_parameter(&"fade", fade)
	_glow.light_energy = GLOW_LIGHT_ENERGY * fade


func _set_parameter(value: float, instance: GeometryInstance3D, parameter: StringName) -> void:
	instance.set_instance_shader_parameter(parameter, value)
