class_name Fireball
extends Node3D
## A bola de fogo da FireballSpell. Na mão cresce com a carga (set_charge), esquenta do amarelo ao
## laranja e ao vermelho e suga energia do ar num vórtice de fitas espirais (FireballSwirl);
## arremessada (launch) voa reta, movida por script com um raio por passo de física, e explode no
## que tocar (mundo ou quebrável) ou no fim do alcance: Impact em Destruction com a energia da
## carga, uma bola de fogo redonda de verdade (esfera, art/shaders/fireball_sphere.gdshader) que
## abre do ponto do impacto, rola e esfria em fumaça, clarão, anel de choque, faíscas e luz, e, se
## bateu num BlastGround, uma cova chamuscada do tamanho da
## energia; em qualquer outra superfície, uma mancha de carvão com brasa que esfria (ScorchMark). No
## voo solta brasas que ficam no rastro, larga anéis de vento em volta (Wind) e, carregada, incha no
## voo até FLIGHT_GROWTH vezes o tamanho da mão e queima a grama por baixo (FireballTrail); o
## estouro deixa brasas subindo e fumaça. Antes de launch não anda nem bate em nada (EffectPrewarm
## pode acender tudo). Apaga-se
## sozinha quando a última brasa e a fumaça somem.

signal exploded(impact: Impact)

const HIT_MASK: int = Destruction.WORLD_LAYER | Destruction.BREAKABLE_LAYER
## Metros por segundo e até onde voa antes de estourar no ar.
const SPEED: float = 40.0
const MAX_RANGE: float = 120.0
## Raio do estrago (metros) do raio da tempestade (is_bolt), da energia mais fraca à cheia; o da
## bola é de FireballLevels.burst_radius.
const WEAK_BOLT_RADIUS: float = 1.2
const STRONG_BOLT_RADIUS: float = 8.0
## Acima da carga 1 (FireballLevels, do IV em diante) a bola na mão segue crescendo, mais devagar:
## tantos metros por 1,0 de carga a mais.
const OVER_BALL_RADIUS: float = 0.3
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
## Acima da carga 1 o fogo passa do vermelho ao violeta (nível IV) e ao branco-azulado (nível V).
const OVER_GLOW_COLOR: Color = Color(0.35, 0.6, 1.0)
## Pedido do dono: cheia, a bola sai da mão e incha no trajeto até ~3 vezes o tamanho da carga.
## Cresce em GROWTH_SECONDS; de GROWTH_MIN_CHARGE para baixo não cresce, e entre os dois é parcial.
const FLIGHT_GROWTH: float = 3.0
const GROWTH_MIN_CHARGE: float = 0.7
const GROWTH_SECONDS: float = 0.5
## Anéis de vento do voo: diâmetro pelo raio atual da bola.
const WIND_SIZE_SHARE: float = 2.0
## Owner's request (2026-12-13): the burst is a really round ball of fire, a real sphere mesh
## (art/shaders/fireball_sphere.gdshader), not a card facing the camera. Its size and its life are
## those of the level (FireballLevels.burst_radius, burst_seconds; owner, 27/12) and what it hurts
## goes with it, HEAT_REACH times as far: as far as its cinders. Agent's choice: with that a level
## hurts as wide as before the ball grew, and cut to the ball itself a goblin camp beat the pilot of
## test_creature_balance every time. Someone else's burst (show_burst, the powder keg) shows a ball
## of KEG_SPHERE_SHARE of its damage radius, as before.
const HEAT_REACH: float = 1.15
const KEG_SPHERE_SHARE: float = 0.5625
## Everything below is the agent's choice, not the owner's. The ball opens from the impact point,
## from SPHERE_START_SHARE of its radius, in SPHERE_OPEN_SECONDS (expo ease out), white-hot for
## WHITE_HOT_SECONDS and holds its size while the fire rolls; once the fire breaks it swells to
## SPHERE_SWELL and its centre rises SPHERE_RISE_SHARE radii while it cools into smoke and eats
## itself away (from FIRE_BREAK_AGE of its life on). Its centre sits SPHERE_LIFT_SHARE radii out of
## the hit surface. The times are those of a ball that lives SPHERE_SECONDS; a longer or a shorter
## one stretches or shrinks them, but never opens slower than SLOWEST_OPENING times that: the hit
## has to snap however big it is.
const SPHERE_START_SHARE: float = 0.06
const SPHERE_OPEN_SECONDS: float = 0.45
const WHITE_HOT_SECONDS: float = 0.15
const WHITE_HOT_HEAT: float = 0.8
const SPHERE_SWELL: float = 1.3
const SPHERE_RISE_SHARE: float = 0.6
## As it breaks the smoke stretches upward (height over width at the end of its life).
const SPHERE_STRETCH: float = 1.3
const SPHERE_SECONDS: float = 2.6
const SLOWEST_OPENING: float = 1.2
const SPHERE_LIFT_SHARE: float = 0.55
const FIRE_BREAK_AGE: float = 0.3
## Shock ring on the hit surface (shock_ring_material): reach in sphere radii and its seconds.
const SHOCK_REACH_SHARE: float = 2.6
const SHOCK_SECONDS: float = 0.55
## Flash quad side and light reach of the burst, in sphere radii; the light dies with the fire.
## A short white-hot pop that blooms (the review found the old wide 0.28 s halo tinted the whole
## scene mustard and hid the target).
const SPHERE_FLASH_SHARE: float = 1.6
const SPHERE_FLASH_SECONDS: float = 0.12
const SPHERE_LIGHT_ENERGY: float = 24.0
## How much of the flying stuff a charge throws, from the weakest burst to full charge: sparks,
## debris, smoke and ground fire grow with the charge, not only the size (a tap throws no debris).
const SPARK_SHARE_RANGE: Vector2 = Vector2(0.3, 1.0)
const DEBRIS_SHARE_RANGE: Vector2 = Vector2(0.0, 1.0)
const SMOKE_SHARE_RANGE: Vector2 = Vector2(0.35, 1.0)
const DUST_SHARE_RANGE: Vector2 = Vector2(0.4, 1.0)
const LIGHT_SHARE_RANGE: Vector2 = Vector2(0.5, 1.0)
const SPHERE_LIGHT_RANGE_SHARE: float = 6.0
const WHITE_HOT_LIGHT_BOOST: float = 1.5
## Dust thrown along the ground: ring it starts from and puff size, in sphere radii.
const DUST_RING_SHARE: float = 0.4
const DUST_SIZE_SHARE: float = 0.35
## Over stone it is fine dust (stone_dust): as many puffs, this much wider, and they keep to the
## floor (m/s2 upwards). Small and thick they read as popcorn.
const STONE_DUST_SPREAD: float = 4.0
const STONE_DUST_RISE: float = 0.12
## How far above and below a hit on a creature the ground is looked for.
const GROUND_PROBE_METERS: float = 4.0
## Off the surface that was hit, so the probe does not run down inside a wall.
const GROUND_PROBE_LIFT: float = 0.3
## The smoke puffs start rising when the fire starts to break (share of the sphere's life); in a
## hall, where they come up soft, a little before, so the fire never leaves an empty room behind.
const SMOKE_FROM_SHARE: float = 0.32
const HALL_SMOKE_FROM_SHARE: float = 0.2
## The lightning bolt's hit (is_bolt) keeps its old sizes, in damage radii: lift of its centre
## (BURST_SIZE_SHARE * BURST_LIFT_SHARE) and flash quad side. The flash lasts FLASH_SECONDS in both.
const BURST_SIZE_SHARE: float = 3.0
const FLASH_SIZE_SHARE: float = 1.2
const FLASH_SECONDS: float = 0.14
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
## Embers and smoke left by the burst: where they start and their size, in sphere radii (the same
## metres as before at full charge), and how long the ball still lives for them to end.
const EMBER_SPREAD_SHARE: float = 0.7
const SMOKE_SPREAD_SHARE: float = 0.7
const SMOKE_SIZE_SHARE: float = 1.2
const LINGER_SECONDS: float = 3.6
## O estouro cai até MAX_RANGE longe de quem jogou: sem cair de volume nem ficar abafado até lá
## (o dono não ouvia o estouro: a 100 m o filtro de distância comia todo o agudo).
const BOOM_UNIT_SIZE: float = MAX_RANGE
## O dono achou o estouro baixo: acima dos outros estrondos (o limitador do Master segura o pico).
const BOOM_BOOST_DB: float = 7.0
## O rastro dentro da cratera sai: a caixa do decalque cortada pela cratera aparecia como quadrado.
const TRAIL_CLEAR_SHARE: float = 1.3

## The dust over a stone floor: a pale low haze with no outline (stone_dust.gdshader). The brown one
## of the earth hung over the floor of a hall like biscuits.
@export var stone_dust: Material
## The smoke of a burst under the vault of a hall, seen from a few steps away: soft, and lit by the
## lamps there. The drawn puffs of the open (smoke_puff.gdshader) are black paper so close.
@export var hall_smoke: Material

var energy: float = 0.0
## Quem arremessou: fica fora do queimado.
var caster: Node3D
## Raio da tempestade (LightningStrikes): o estrago da bola, mas sem a bola de poder nem o estouro
## dela (pedido do dono); fica o clarão, as faíscas e a fumaça, e o trovão é da Storm.
var is_bolt: bool = false
## Burst inside a closed hall (FireballSpell.is_indoors).
var is_indoors: bool = false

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
## Raio da bola agora (cresce no voo): a grossura com que o caminho é testado.
var _ball_radius: float = 0.0
## The burst sphere: full radius, where it opens from, out of which surface, and its life (s).
var _sphere_radius: float = 1.0
var _light_share: float = 1.0
var _burst_origin: Vector3 = Vector3.ZERO
var _burst_normal: Vector3 = Vector3.UP
var _sphere_seconds: float = SPHERE_SECONDS

@onready var _orb: MeshInstance3D = $Orb
@onready var _glow: OmniLight3D = $Glow
@onready var _flames: GPUParticles3D = $Flames
@onready var _trail_embers: GPUParticles3D = $Embers
@onready var _wind: GPUParticles3D = $Wind
@onready var _swirl: FireballSwirl = $Swirl
@onready var _rings: FireballRings = $Rings
@onready var _burst: Node3D = $Burst
@onready var _sphere: MeshInstance3D = $Burst/Sphere
@onready var _shock: MeshInstance3D = $Burst/Shock
@onready var _flash: MeshInstance3D = $Burst/Flash
@onready var _sparks: GPUParticles3D = $Burst/Sparks
@onready var _burst_embers: GPUParticles3D = $Burst/Embers
@onready var _smoke: GPUParticles3D = $Burst/Smoke
@onready var _dust: GPUParticles3D = $Burst/Dust
@onready var _debris: GPUParticles3D = $Burst/Debris
@onready var _light: OmniLight3D = $Burst/Light


func _ready() -> void:
	set_physics_process(false)
	set_charge(0.0)


## Anda um passo e testa o caminho dele com a grossura da bola (FireballPath): o que tocar
## explode a bola ali.
func _physics_process(delta: float) -> void:
	var step: float = SPEED * delta
	var from: Vector3 = global_position

	if not is_instance_valid(homing_target) or not homing_target.is_inside_tree():
		homing_target = null

	_direction = FireballPath.curved_toward(from, _direction, homing_target, delta)

	var to: Vector3 = from + _direction * step
	var hit: Dictionary = FireballPath.first_hit(
		get_world_3d().direct_space_state, get_tree(), from, to, _ball_radius, live_caster()
	)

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


## Raio do estrago de uma bola com essa energia.
static func radius_for(blast_energy: float) -> float:
	return seen_radius_for(blast_energy) * HEAT_REACH


## Raio da bola de fogo que se vê no estouro.
static func seen_radius_for(blast_energy: float) -> float:
	return FireballLevels.table().burst_radius_after(
		FireballSpell.charge_for(blast_energy) * FireballSpell.FULL_CHARGE_SECONDS
	)


## Quanto a bola de fogo desse estouro dura (segundos).
static func burst_seconds_for(blast_energy: float) -> float:
	return FireballLevels.table().burst_seconds_after(
		FireballSpell.charge_for(blast_energy) * FireballSpell.FULL_CHARGE_SECONDS
	)


## Raio do estrago do raio da tempestade com essa energia.
static func bolt_radius_for(blast_energy: float) -> float:
	return lerpf(
		WEAK_BOLT_RADIUS, STRONG_BOLT_RADIUS, minf(FireballSpell.charge_for(blast_energy), 1.0)
	)


## Raio da bola na mão com a carga de 0 a 1: nasce uma faísca na palma e cresce por igual enquanto
## segura; acima da carga 1, mais devagar.
static func ball_radius_for(charge_ratio: float) -> float:
	return (
		lerpf(MIN_BALL_RADIUS, MAX_BALL_RADIUS, clampf(charge_ratio, 0.0, 1.0))
		+ maxf(charge_ratio - 1.0, 0.0) * OVER_BALL_RADIUS
	)


## Quanto do fogo já é azul (0 até a carga 1, 1 no topo do último nível): cresce mais no fim, para o
## IV ficar violeta e o V azul.
static func blue_heat_for(charge_ratio: float) -> float:
	return pow(FireballSpell.over_share(charge_ratio), 1.4)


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
	return FAINT_GLOW_COLOR.lerp(FULL_GLOW_COLOR, clampf(charge_ratio, 0.0, 1.0)).lerp(
		OVER_GLOW_COLOR, blue_heat_for(charge_ratio)
	)


## Tamanho, cor e brilho da bola na mão pela carga (0 a 1).
func set_charge(charge_ratio: float) -> void:
	var radius: float = ball_radius_for(charge_ratio)
	var heat_shift: float = heat_shift_for(charge_ratio)
	var blue: float = blue_heat_for(charge_ratio)
	var glow: Color = FAINT_GLOW_COLOR.lerp(
		FULL_GLOW_COLOR, clampf(charge_ratio, 0.0, 1.0)
	).lerp(OVER_GLOW_COLOR, blue)

	_set_ball_radius(radius)
	_orb.set_instance_shader_parameter(&"heat_shift", heat_shift)
	_flames.set_instance_shader_parameter(&"heat_shift", heat_shift)
	_swirl.set_charge(charge_ratio, radius, heat_shift)
	_set_blue_heat(blue)
	_rings.follow(radius, glow)
	_glow.light_energy = (
		lerpf(MIN_GLOW_ENERGY, MAX_GLOW_ENERGY, charge_ratio) + _flare * FLARE_ENERGY
	)
	_glow.omni_range = lerpf(MIN_GLOW_RANGE, MAX_GLOW_RANGE, charge_ratio)
	_glow.light_color = glow


## A carga chegou a este nível (FireballLevels): os anéis dele em volta da bola.
func show_level(level: int) -> void:
	_rings.show_level(level)


## Clarão rápido da luz da bola (o aviso de nível e de carga cheia): sobe de uma vez e volta
## devagar.
func flare(strength: float = 1.0) -> void:
	_flare = strength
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
	_rings.stop()
	_set_blue_heat(blue_heat_for(charge_ratio))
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


## O azul do fogo na bola, nas labaredas, no vórtice e no estouro.
func _set_blue_heat(share: float) -> void:
	for part: GeometryInstance3D in [_orb, _flames, _swirl, _sphere]:
		part.set_instance_shader_parameter(&"blue_heat", share)


## Raio da bola: o disco, as labaredas, os anéis de vento e o alcance do queimado.
func _set_ball_radius(radius: float) -> void:
	var flame_process: ParticleProcessMaterial = _flames.process_material
	var wind_process: ParticleProcessMaterial = _wind.process_material

	_ball_radius = radius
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
	var radius: float = bolt_radius_for(energy) if is_bolt else radius_for(energy)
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

	if _is_surface(collider):
		_play_burst(seen_radius_for(energy), point, normal)
	else:
		_play_burst(seen_radius_for(energy), _ground_below(point), Vector3.UP)

	FireballCinders.scatter(self, point, seen_radius_for(energy))
	exploded.emit(impact)


## Só a imagem e o som do estouro, sem golpe nenhum: o barril de pólvora (PowderKeg) faz o dele.
func show_burst(point: Vector3, radius: float) -> void:
	_has_exploded = true
	set_physics_process(false)
	global_position = point
	_play_boom(point)
	_play_burst(radius * KEG_SPHERE_SHARE, _ground_below(point), Vector3.UP)


## A hit on the world (ground, wall) opens the burst out of that surface; a creature, a breakable
## piece, a physics animal or the end of the range in the air is not a surface, so the burst stands
## up from the ground under it instead of leaning out toward the thrower (and its shock ring lies
## on the ground, not upright).
static func _is_surface(collider: Object) -> bool:
	var body: CollisionObject3D = collider as CollisionObject3D

	return body != null and body.collision_layer & Destruction.WORLD_LAYER != 0


func _ground_below(point: Vector3) -> Vector3:
	return _floor_at(point).get("position", point)


func _floor_at(point: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * GROUND_PROBE_METERS,
		point + Vector3.DOWN * GROUND_PROBE_METERS,
		Destruction.WORLD_LAYER
	)

	return get_world_3d().direct_space_state.intersect_ray(query)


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


## Flash, a round ball of fire that opens from the hit point and rolls, a shock ring on the hit
## surface, light on the surroundings; then the ball cools into smoke and embers and smoke puffs
## rise. radius: of the ball that is seen.
func _play_burst(radius: float, origin: Vector3, normal: Vector3) -> void:
	var ember_process: ParticleProcessMaterial = _burst_embers.process_material
	var smoke_process: ParticleProcessMaterial = _smoke.process_material
	var dust_process: ParticleProcessMaterial = _dust.process_material
	var tween: Tween = create_tween().set_parallel(true)
	var pace: float = burst_seconds_for(energy) / SPHERE_SECONDS
	var snap: float = minf(pace, SLOWEST_OPENING)
	var below: Dictionary = _floor_at(origin + normal * GROUND_PROBE_LIFT)
	var along: Transform3D = Transform3D(Basis(Quaternion(Vector3.UP, normal)), origin)
	var dust_size: float = radius * DUST_SIZE_SHARE
	var smoke_delay: float

	# In a hall the ring and the dust run along its floor, whatever the ball hit: upright, on a wall
	# of niches and pillars, the ring showed as white panes.
	if is_indoors:
		along = Transform3D(Basis.IDENTITY, below.get("position", origin))

	_sphere_radius = radius
	_sphere_seconds = SPHERE_SECONDS * pace
	_burst_origin = origin
	_burst_normal = normal
	smoke_delay = _sphere_seconds * (HALL_SMOKE_FROM_SHARE if is_indoors else SMOKE_FROM_SHARE)
	_orb.visible = false
	_glow.visible = false
	_swirl.stop()
	_flames.emitting = false
	_trail_embers.emitting = false
	_wind.emitting = false
	# Burst particles are already visible with nothing lit: a particle that becomes visible asks the
	# render thread whether it is idle and waits for it (GPUParticles3D, 4.7).
	_sphere.visible = true
	_shock.visible = not is_indoors or not below.is_empty()
	_flash.visible = true
	_light.visible = true
	_burst.global_position = _burst_origin + normal * _sphere_radius * SPHERE_LIFT_SHARE
	_shock.global_transform = along.translated_local(Vector3.UP * 0.05)
	_flash.scale = Vector3.ONE * _sphere_radius * SPHERE_FLASH_SHARE
	_light.omni_range = _sphere_radius * SPHERE_LIGHT_RANGE_SHARE
	_sphere.set_instance_shader_parameter(&"indoors", float(is_indoors))
	# Before the first shape: it lights the burst with the charge's light share.
	_set_charge_amounts(FireballSpell.charge_for(energy))
	_shape_sphere(0.0)
	_shape_shock(0.0)
	ember_process.emission_sphere_radius = _sphere_radius * EMBER_SPREAD_SHARE
	smoke_process.emission_sphere_radius = _sphere_radius * SMOKE_SPREAD_SHARE
	smoke_process.scale_min = _sphere_radius * SMOKE_SIZE_SHARE
	smoke_process.scale_max = _sphere_radius * SMOKE_SIZE_SHARE * 1.8
	# From the ball's middle: the puffs fill the volume the ball leaves as it eats itself away.
	_smoke.global_position = _burst.global_position
	_smoke.speed_scale = 1.0 / pace
	_smoke.material_override = hall_smoke if is_indoors else null
	_dust.material_override = _dust_over(below.get("collider"))

	if _dust.material_override != null:
		dust_size *= STONE_DUST_SPREAD
		dust_process.gravity = Vector3.UP * STONE_DUST_RISE

	_dust.global_position = along * (Vector3.UP * 0.3)
	_dust.speed_scale = 1.0 / pace
	dust_process.emission_ring_radius = _sphere_radius * DUST_RING_SHARE
	dust_process.scale_min = dust_size
	dust_process.scale_max = dust_size * 1.8
	_sparks.restart()
	_burst_embers.restart()
	_debris.global_position = _burst_origin + normal * 0.3
	_dust.restart()
	_debris.restart()

	tween.tween_method(_shape_sphere, 0.0, 1.0, _sphere_seconds)
	tween.tween_method(_shape_shock, 0.0, 1.0, SHOCK_SECONDS * snap)
	tween.tween_method(_set_flash, 1.0, 0.0, SPHERE_FLASH_SECONDS * snap)
	tween.tween_callback(_smoke.restart).set_delay(smoke_delay)
	tween.tween_callback(_sphere.hide).set_delay(_sphere_seconds)
	tween.tween_callback(_shock.hide).set_delay(SHOCK_SECONDS * snap)
	tween.tween_interval(maxf(LINGER_SECONDS, smoke_delay + _smoke.lifetime * pace))
	tween.chain().tween_callback(queue_free)


func _dust_over(ground: Object) -> Material:
	return stone_dust if GroundSurface.of(ground) == GroundSurface.Kind.STONE else null


## The burst sphere at age (0 to 1 of its life): opens fast from the hit point, white-hot for an
## instant, then swells and rises while the shader cools it into smoke; the light dies with the
## fire.
func _shape_sphere(age: float) -> void:
	var seconds: float = age * _sphere_seconds
	var snap: float = minf(_sphere_seconds / SPHERE_SECONDS, SLOWEST_OPENING)
	var opening: float = clampf(seconds / (SPHERE_OPEN_SECONDS * snap), 0.0, 1.0)
	var opened: float = 1.0 - pow(1.0 - opening, 3.0)
	var white_hot: float = 1.0 - smoothstep(0.0, WHITE_HOT_SECONDS * snap, seconds)
	var breaking: float = smoothstep(FIRE_BREAK_AGE, 1.0, age)
	var radius: float = (
		_sphere_radius * lerpf(SPHERE_START_SHARE, 1.0, opened) * lerpf(1.0, SPHERE_SWELL, breaking)
	)
	var rise: float = _sphere_radius * SPHERE_RISE_SHARE * breaking

	_sphere.global_position = (
		_burst_origin + _burst_normal * radius * SPHERE_LIFT_SHARE + Vector3.UP * rise
	)
	_sphere.scale = Vector3(1.0, lerpf(1.0, SPHERE_STRETCH, breaking), 1.0) * radius
	_sphere.set_instance_shader_parameter(&"age", age)
	_sphere.set_instance_shader_parameter(&"heat_boost", white_hot * WHITE_HOT_HEAT)
	_light.light_energy = (
		SPHERE_LIGHT_ENERGY
		* _light_share
		* (1.0 + white_hot * WHITE_HOT_LIGHT_BOOST)
		* (1.0 - smoothstep(0.1, 0.7, age))
	)


## The shock ring at progress (0 to 1): runs out fast along the hit surface and fades.
func _shape_shock(progress: float) -> void:
	var eased: float = 1.0 - pow(1.0 - progress, 3.0)

	_shock.scale = Vector3.ONE * maxf(_sphere_radius * SHOCK_REACH_SHARE * eased, 0.01)
	_shock.set_instance_shader_parameter(&"fade", 1.0 - smoothstep(0.35, 1.0, progress))


func _play_boom(point: Vector3) -> void:
	var boom: AudioStreamPlayer3D = Destruction.play_sound_at(
		FireballSounds.burst_for(FireballSpell.charge_for(energy)), point, energy, self
	)

	boom.pitch_scale *= FireballSounds.pitch_for(FireballSpell.charge_for(energy))
	boom.unit_size = BOOM_UNIT_SIZE
	Destruction.boost(boom, BOOM_BOOST_DB)
	boom.attenuation_filter_db = 0.0
	FireballPowerVoice.add_weight(
		FireballPowerVoice.OVER_BURST,
		FireballSpell.over_share(FireballSpell.charge_for(energy)),
		boom
	)


func _set_charge_amounts(charge_ratio: float) -> void:
	var charge: float = minf(charge_ratio, 1.0)

	_sparks.amount_ratio = lerpf(SPARK_SHARE_RANGE.x, SPARK_SHARE_RANGE.y, charge)
	_debris.amount_ratio = lerpf(DEBRIS_SHARE_RANGE.x, DEBRIS_SHARE_RANGE.y, charge)
	_smoke.amount_ratio = lerpf(SMOKE_SHARE_RANGE.x, SMOKE_SHARE_RANGE.y, charge)
	_dust.amount_ratio = lerpf(DUST_SHARE_RANGE.x, DUST_SHARE_RANGE.y, charge)
	_light_share = lerpf(LIGHT_SHARE_RANGE.x, LIGHT_SHARE_RANGE.y, charge)


func _set_flash(strength: float) -> void:
	_flash.set_instance_shader_parameter(&"strength", strength)
