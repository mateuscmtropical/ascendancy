class_name MushroomCloud
extends Node3D
## Cogumelo da explosão lendária, do tamanho de uma detonação de verdade. Fogo e fumaça são
## flipbooks simulados (tools_src/bake_explosion_flipbooks.py, flipbook_smoke.gdshader) em poucos
## quads enormes, não novelos pequenos: a bola de fogo estoura; o corpo do cogumelo (flipbook
## mushroom: a simulação inteira da bolha quente que sobe, enrola o chapéu e puxa a coluna de poeira
## pelo meio) dá a silhueta num quad só, em pé; por cima dele o chapéu ganha volume com
## CapPuffLayout (anel de novelos grandes que rolam para fora por cima e para dentro por baixo);
## bolas de fumaça desenhadas (SmokeBalls) rolam para fora do pé e empilham a coluna escura debaixo
## do chapéu; a onda de choque e o anel de condensação abrem; e um clarão branco acende a cena
## inteira. Tudo em estilo desenhado: recorte duro com contorno, faixas chapadas de fogo e de luz e,
## na carga forte, a bola de fogo e o chapéu fecham em crosta de lava esfriando
## (crust_strength_for). O pilar de fogo (art/shaders/fire_pillar.gdshader) rasga o céu no disparo.
## play(força) mede tudo pela força da magia (0 a 1): a fraca é uma fração da cheia. Só visual.
## Depois de lifetime_for(força) segundos o nó se esconde (quem o contém o apaga). Antes do play só
## _look se esconde: partícula que fica visível espera a thread de desenho.

## Raio da bola de fogo, em metros; todo o resto é medido em raios dela. A cheia cai a 200 m de
## quem conjura (ExplosionSpell.MAX_CAST_DISTANCE) e, da câmera de trás do ombro, enche mais da
## metade da largura da tela no primeiro segundo, com o chapéu saindo pelo topo.
const WEAK_FIREBALL_RADIUS: float = 22.0
const STRONG_FIREBALL_RADIUS: float = 150.0
## A explosão fraca passa depressa; a cheia dura CLOUD_SECONDS.
const WEAK_PACE: float = 0.45
const STRONG_PACE: float = 1.0
## Topo e largura do chapéu no fim da subida, e de onde ele parte dentro da bola de fogo.
const CAP_TOP: float = 5.4
const CAP_WIDTH: float = 3.2
const CAP_START_TOP: float = 1.5
const CAP_START_WIDTH: float = 1.5
## Corpo do cogumelo: fração da altura do quadro do flipbook em que o topo do chapéu está no
## primeiro e no último quadro (medido no atlas), e quanto o quad alarga enquanto o chapéu abre.
const BODY_TOP_SHARE: Vector2 = Vector2(0.19, 0.95)
const BODY_STRETCH: Vector2 = Vector2(1.0, 1.6)
## Alcance da onda de choque.
const SHOCK_REACH: float = 7.5
const CONDENSATION_HEIGHT: float = 2.4
const CONDENSATION_REACH: float = 3.6
## Lado do quad da bola de fogo, em raios.
const FIREBALL_SIDE: float = 3.4
## A bola de fogo nasce com FIREBALL_START_SHARE do tamanho e incha até FIREBALL_END_SHARE em
## FIREBALL_GROW_SECONDS (no ritmo 1), assentada no chão: uma bola inteira com borda, ~40% da
## largura da tela da câmera do ombro a 200 m (como na referência); maior saía pelo alto do quadro.
const FIREBALL_START_SHARE: float = 0.3
const FIREBALL_END_SHARE: float = 0.5
const FIREBALL_GROW_SECONDS: float = 5.0
## A crosta de lava só aparece da metade da força para cima e fica inteira perto da carga cheia.
const CRUST_FROM_STRENGTH: float = 0.5
const CRUST_FULL_STRENGTH: float = 0.75
## A linha do anel do chapéu fica CAP_PUFF_DROP larguras abaixo do topo; o anel dá CAP_ROLL_TURNS
## voltas enquanto a nuvem dura (depressa no começo) e o flipbook dos novelos CAP_PUFF_LOOPS.
const CAP_PUFF_DROP: float = 0.27
const CAP_ROLL_TURNS: float = 1.7
const CAP_PUFF_LOOPS: float = 3.0
## Fogo do pé: novelos de fogo num anel rente ao chão que sobem devagar e esfriam em fumaça,
## alimentando o pé da coluna depois que a bola de fogo some. Tamanho e anel em raios da bola de
## fogo, subida em raios por segundo, tempos no ritmo 1.
const BASE_FIRE_PUFFS: int = 24
const BASE_FIRE_SIDE: Vector2 = Vector2(2.0, 3.2)
const BASE_FIRE_RING: float = 0.7
const BASE_FIRE_RISE: Vector2 = Vector2(0.15, 0.4)
const BASE_FIRE_FROM_SECONDS: float = 1.2
const BASE_FIRE_SECONDS: float = 15.0
const BASE_FIRE_PUFF_SECONDS: float = 4.5
## Pilar de fogo: raio e altura em raios; acende, segura e apaga.
const PILLAR_WIDTH: float = 0.14
const PILLAR_HEIGHT: float = 5.0
const PILLAR_RISE_SECONDS: float = 0.15
const PILLAR_HOLD_SECONDS: float = 0.9
const PILLAR_FADE_SECONDS: float = 1.2
## Tempos da explosão cheia, em segundos.
const FLASH_SECONDS: float = 0.6
## O clarão da carga cheia acaba junto com o quadro de impacto (ImpactFrame, ~0,36 s), que já faz
## o papel dele: mais longo, lavava a tela e sumia com o jogador por mais 6 quadros.
const STRONG_FLASH_SECONDS: float = 0.42
const FIREBALL_SECONDS: float = 7.0
## Fração da vida da bola de fogo em que ela começa a dar lugar ao corpo do cogumelo (~5,6 s).
const FIREBALL_FADE_FROM: float = 0.62
const CAP_APPEAR_DELAY: float = 0.7
const CAP_APPEAR_SECONDS: float = 2.2
const RISE_SECONDS: float = 16.0
const SHOCK_SECONDS: float = 4.2
const CONDENSATION_SECONDS: float = 3.2
const LINGER_SECONDS: float = 4.0
const DISSOLVE_SECONDS: float = 7.0
const CLOUD_SECONDS: float = RISE_SECONDS + LINGER_SECONDS + DISSOLVE_SECONDS
## Clarão: luz do céu inteiro (sem sombra) e luz da bola de fogo, que fica laranja e apaga.
const FLASH_SKY_ENERGY: float = 3.0
const FLASH_LIGHT_ENERGY: float = 24.0
const FIRE_LIGHT_ENERGY: float = 8.0
## A luz laranja dura mais que a bola de fogo: o chapéu segue em brasa.
const FIRE_LIGHT_SECONDS: float = 16.0
const FIRE_LIGHT_COLOR: Color = Color(1.0, 0.55, 0.2)
const LIGHT_REACH: float = 14.0
## A luz alcança quase o mundo todo e, quando anda, o motor refaz a ligação dela com tudo que está
## no alcance (3 a 6 ms): sobe em degraus desta altura, em raios.
const LIGHT_STEP: float = 0.28
## Quanto o pilar tingido (tint_pillar) tapa o que está atrás.
const PILLAR_COVER: float = 0.9
const PILLAR_SHADER: Shader = preload("res://art/shaders/fire_pillar.gdshader")
const FIREBALL_MATERIAL: Material = preload("res://art/vfx/flipbooks/fireball_material.tres")
const BODY_MATERIAL: Material = preload("res://art/vfx/flipbooks/mushroom_material.tres")
const BASE_FIRE_MATERIAL: Material = preload("res://art/vfx/flipbooks/base_fire_material.tres")
const CAP_PUFF_MATERIAL: Material = preload("res://art/vfx/flipbooks/cap_puff_material.tres")
const SHOCK_MATERIAL: Material = preload("res://art/vfx/flipbooks/shock_ring_material.tres")
const CONDENSATION_MATERIAL: Material = preload(
	"res://art/vfx/flipbooks/condensation_ring_material.tres"
)

## Ruído das línguas do pilar de fogo.
@export var noise_texture: Texture2D

var _fireball: MeshInstance3D
var _body: MeshInstance3D
var _pillar: MeshInstance3D
var _shock: MeshInstance3D
var _condensation: MeshInstance3D
var _look: Node3D = Node3D.new()
var _cap_anchor: Node3D = Node3D.new()
var _cap_puffs: MultiMeshInstance3D = MultiMeshInstance3D.new()
var _smoke_balls: SmokeBalls = SmokeBalls.new()
var _base_fire: GPUParticles3D
var _debris: BlastDebris = BlastDebris.new()
var _fire_light: OmniLight3D = OmniLight3D.new()
## Um processo de cada emissor feito na carga e guardado: o play, ao trocar o processo, soltava o
## último daquele jeito e o shader compilava de novo (~25 ms por emissor, em todo estouro).
var _shader_keepers: Array[ParticleProcessMaterial] = []
var _sky_flash: DirectionalLight3D = DirectionalLight3D.new()
var _radius: float = 1.0
## 0 a 1: quanto do flipbook do corpo já tocou (o chapéu sobe com ele) e quanto o chapéu já abriu.
var _growth: float = 0.0
var _spread: float = 0.0
## Segundos desde o estouro, no tempo da cena.
var _elapsed: float = 0.0


func _ready() -> void:
	var pillar: ShaderMaterial = ShaderMaterial.new()

	pillar.shader = PILLAR_SHADER
	pillar.set_shader_parameter(&"noise_texture", noise_texture)
	add_child(_look)
	_body = _add_billboard(BODY_MATERIAL)
	_fireball = _add_billboard(FIREBALL_MATERIAL)
	_pillar = _add_mesh(_tube(pillar))
	_shock = _add_mesh(_ring(SHOCK_MATERIAL))
	_condensation = _add_mesh(_ring(CONDENSATION_MATERIAL))
	_look.add_child(_cap_anchor)
	_cap_puffs.multimesh = CapPuffLayout.build(CAP_PUFF_MATERIAL)
	_cap_puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cap_puffs.custom_aabb = AABB(Vector3.ONE * -1.5, Vector3.ONE * 3.0)
	_cap_anchor.add_child(_cap_puffs)
	_look.add_child(_smoke_balls)
	_base_fire = FlipbookPuffs.add_emitter(self, BASE_FIRE_MATERIAL, 0.4, BASE_FIRE_PUFFS)
	_base_fire.one_shot = false
	_base_fire.explosiveness = 0.0
	_shader_keepers = [_base_fire_process()]
	_base_fire.process_material = _shader_keepers[0]
	add_child(_debris)
	_add_lights()
	_look.hide()
	set_process(false)


func _process(delta: float) -> void:
	var body_side: float = CAP_TOP / BODY_TOP_SHARE.y * _radius
	var top_share: float = lerpf(BODY_TOP_SHARE.x, BODY_TOP_SHARE.y, _growth)
	var cap_top: float = body_side * top_share
	var cap_width: float = lerpf(CAP_START_WIDTH, CAP_WIDTH, _spread) * _radius
	var stretch: float = lerpf(BODY_STRETCH.x, BODY_STRETCH.y, _spread)

	_elapsed += delta
	_cap_anchor.position.y = cap_top - cap_width * CAP_PUFF_DROP
	_smoke_balls.place_balls(
		_elapsed, _cap_anchor.position.y - cap_width * CapPuffLayout.TUBE_RADIUS
	)
	_cap_anchor.scale = Vector3.ONE * cap_width
	_body.position.y = body_side * 0.5
	_body.scale = Vector3(body_side * stretch, body_side, body_side * stretch)
	_set_part(_growth, _body, &"frame_progress")

	if absf(_cap_anchor.position.y - _fire_light.position.y) >= _radius * LIGHT_STEP:
		_fire_light.position.y = _cap_anchor.position.y


## Raio da bola de fogo dessa força (0 a 1), em metros: a fraca é sete vezes menor.
static func fireball_radius_for(strength: float) -> float:
	var share: float = clampf(strength, 0.0, 1.0)

	return lerpf(WEAK_FIREBALL_RADIUS, STRONG_FIREBALL_RADIUS, share * share)


## Altura do topo do chapéu no fim da subida, em metros.
static func cap_height_for(strength: float) -> float:
	return fireball_radius_for(strength) * CAP_TOP


## Largura do chapéu aberto, em metros.
static func cap_width_for(strength: float) -> float:
	return fireball_radius_for(strength) * CAP_WIDTH


## Até onde a fumaça do pé chega, em metros (bolas inteiras, do eixo até a borda mais longe).
static func smoke_reach_for(strength: float) -> float:
	return fireball_radius_for(strength) * SmokeBalls.MAX_EXTENT


## Quanto da crosta de lava a explosão dessa força ganha (0 a 1): nada na carga fraca.
static func crust_strength_for(strength: float) -> float:
	return smoothstep(CRUST_FROM_STRENGTH, CRUST_FULL_STRENGTH, strength)


static func pace_for(strength: float) -> float:
	return lerpf(WEAK_PACE, STRONG_PACE, clampf(strength, 0.0, 1.0))


## Fração do tamanho cheio da bola de fogo seconds segundos depois do estouro, no ritmo pace.
static func fireball_share_at(seconds: float, pace: float) -> float:
	var progress: float = clampf(seconds / (FIREBALL_GROW_SECONDS * pace), 0.0, 1.0)

	return lerpf(FIREBALL_START_SHARE, FIREBALL_END_SHARE, sqrt(progress))


## Quanto tempo o cogumelo dura, do clarão até sumir.
static func lifetime_for(strength: float) -> float:
	return CLOUD_SECONDS * pace_for(strength)


## O pilar de fogo em color, tapando o céu atrás dele (somado ao azul, o laranja dele fica rosa).
func tint_pillar(color: Color) -> void:
	var pillar: ShaderMaterial = (_pillar.mesh as PrimitiveMesh).material

	pillar.set_shader_parameter(&"edge_color", color)
	pillar.set_shader_parameter(&"cover", PILLAR_COVER)


## Solta o cogumelo de uma explosão de força strength (0 = a mais fraca, 1 = a carga cheia).
func play(strength: float) -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var pace: float = pace_for(strength)
	var crust: float = crust_strength_for(strength)

	_radius = fireball_radius_for(strength)
	_growth = 0.0
	_spread = 0.0
	_elapsed = 0.0
	_set_part(crust, _fireball, &"crust_strength")
	_set_part(crust, _body, &"crust_strength")
	_set_part(crust, _cap_puffs, &"crust_strength")
	show()
	_look.show()
	set_process(true)
	_flash(tween, strength, pace)
	_shoot_pillar(tween, pace)
	_burst_fireball(tween, pace)
	_raise_cloud(tween, pace)
	_open_ring(tween, _shock, 0.0, SHOCK_REACH, SHOCK_SECONDS * pace, 0.0)
	_open_ring(
		tween,
		_condensation,
		CONDENSATION_HEIGHT,
		CONDENSATION_REACH,
		CONDENSATION_SECONDS * pace,
		CAP_APPEAR_DELAY * pace
	)
	_roll_cap(tween, pace)
	_smoke_balls.play(_radius, pace)
	_debris.play(_radius, pace)
	_light_base_fire(tween, pace)
	tween.chain().tween_callback(_finish)


func _finish() -> void:
	hide()
	set_process(false)


## Clarão branco na cena inteira; a luz da bola de fogo fica laranja e apaga com ela.
func _flash(tween: Tween, strength: float, pace: float) -> void:
	var seconds: float = lerpf(FLASH_SECONDS * pace, STRONG_FLASH_SECONDS, strength * strength)
	var fire_fade: float = (FIRE_LIGHT_SECONDS - FLASH_SECONDS) * pace

	_sky_flash.visible = true
	_sky_flash.light_energy = FLASH_SKY_ENERGY * lerpf(0.3, 1.0, strength)
	_fire_light.visible = true
	_fire_light.omni_range = _radius * LIGHT_REACH
	_fire_light.light_color = Color.WHITE
	_fire_light.light_energy = FLASH_LIGHT_ENERGY
	(
		tween
		. tween_property(_sky_flash, "light_energy", 0.0, seconds)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_callback(_sky_flash.hide).set_delay(seconds)
	tween.tween_property(_fire_light, "light_color", FIRE_LIGHT_COLOR, seconds)
	tween.tween_property(_fire_light, "light_energy", FIRE_LIGHT_ENERGY, seconds)
	tween.tween_property(_fire_light, "light_energy", 0.0, fire_fade).set_delay(seconds)
	tween.tween_callback(_fire_light.hide).set_delay(seconds + fire_fade)


func _shoot_pillar(tween: Tween, pace: float) -> void:
	var height: float = _radius * PILLAR_HEIGHT
	var width: float = _radius * PILLAR_WIDTH
	var rise: float = PILLAR_RISE_SECONDS * pace
	var fade: float = PILLAR_FADE_SECONDS * pace
	var lit: float = rise + PILLAR_HOLD_SECONDS * pace

	_pillar.show()
	_pillar.scale = Vector3(width, 0.01, width)
	_pillar.position.y = 0.0
	(
		tween
		. tween_property(_pillar, "scale", Vector3(width, height, width), rise)
		. set_trans(Tween.TRANS_EXPO)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_property(_pillar, "position:y", height * 0.5, rise)
	tween.tween_method(_set_part.bind(_pillar, &"strength"), 1.0, 0.0, fade).set_delay(lit)
	tween.tween_callback(_pillar.hide).set_delay(lit + fade)


## A bola de fogo toca o flipbook uma vez, no lugar: estoura, rola e se desfaz enquanto o corpo
## do cogumelo, ainda em brasa, sai de dentro dela.
func _burst_fireball(tween: Tween, pace: float) -> void:
	var seconds: float = FIREBALL_SECONDS * pace
	var grow_seconds: float = FIREBALL_GROW_SECONDS * pace

	_size_fireball(0.0, pace)
	_fireball.show()
	tween.tween_method(_size_fireball.bind(pace), 0.0, grow_seconds, grow_seconds)
	tween.tween_method(_set_part.bind(_fireball, &"age"), 0.0, 1.0, seconds)
	# O flipbook corre no começo: a bola já nasce grande e cresce devagar depois, como um estouro.
	(
		tween
		. tween_method(_set_part.bind(_fireball, &"frame_progress"), 0.0, 1.0, seconds)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	_set_part(1.0, _fireball, &"opacity")
	(
		tween
		. tween_method(
			_set_part.bind(_fireball, &"opacity"), 1.0, 0.0, seconds * (1.0 - FIREBALL_FADE_FROM)
		)
		. set_delay(seconds * FIREBALL_FADE_FROM)
	)
	tween.tween_callback(_fireball.hide).set_delay(seconds)


## A bola de fogo seconds depois do estouro: cresce em volta do pé, que fica no chão.
func _size_fireball(seconds: float, pace: float) -> void:
	var share: float = fireball_share_at(seconds, pace)

	_fireball.position.y = _radius * CAP_START_TOP * 0.5 * share
	_fireball.scale = Vector3.ONE * _radius * FIREBALL_SIDE * share


## O corpo toca o flipbook uma vez na nuvem inteira, depressa no começo e quase parando no fim:
## o chapéu sobe freando e abre; a brasa esfria e no fim tudo se desfaz.
func _raise_cloud(tween: Tween, pace: float) -> void:
	var total: float = CLOUD_SECONDS * pace

	tween.tween_property(self, "_growth", 1.0, total).set_trans(Tween.TRANS_QUAD).set_ease(
		Tween.EASE_OUT
	)
	(
		tween
		. tween_property(self, "_spread", 1.0, RISE_SECONDS * pace)
		. set_trans(Tween.TRANS_CUBIC)
		. set_ease(Tween.EASE_OUT)
	)

	_reveal_part(tween, _body, CAP_APPEAR_DELAY * pace, CAP_APPEAR_SECONDS * pace)
	tween.tween_method(_set_part.bind(_body, &"age"), 0.0, 1.0, total)


## Anel deitado que abre de dentro da bola de fogo até reach raios, a height raios do chão.
func _open_ring(
	tween: Tween, ring: MeshInstance3D, height: float, reach: float, seconds: float, delay: float
) -> void:
	ring.position.y = maxf(height * _radius, 0.1)
	ring.scale = Vector3.ONE * _radius * 0.6
	_set_part(0.0, ring, &"fade")
	ring.hide()
	tween.tween_callback(ring.show).set_delay(delay)
	(
		tween
		. tween_property(ring, "scale", Vector3.ONE * _radius * reach, seconds)
		. set_delay(delay)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_method(_set_part.bind(ring, &"fade"), 1.0, 0.0, seconds).set_delay(delay)
	tween.tween_callback(ring.hide).set_delay(delay + seconds)


## Novelos do chapéu: saem de dentro da bola de fogo e rolam (depressa no começo, freando) enquanto
## a âncora os sobe e abre; o flipbook ferve, a brasa esfria, e no fim se desfazem com o resto.
func _roll_cap(tween: Tween, pace: float) -> void:
	var total: float = CLOUD_SECONDS * pace

	_reveal_part(tween, _cap_puffs, CAP_APPEAR_DELAY * pace, CAP_APPEAR_SECONDS * pace)
	tween.tween_method(_set_part.bind(_cap_puffs, &"age"), 0.0, 1.0, total)
	tween.tween_method(_set_part.bind(_cap_puffs, &"frame_progress"), 0.0, CAP_PUFF_LOOPS, total)
	(
		tween
		. tween_method(_set_part.bind(_cap_puffs, &"roll"), 0.0, CAP_ROLL_TURNS, total)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)


func _light_base_fire(tween: Tween, pace: float) -> void:
	_base_fire.process_material = _base_fire_process()
	_base_fire.lifetime = BASE_FIRE_PUFF_SECONDS * pace
	_base_fire.visibility_aabb = FlipbookPuffs.reach_box(_radius * 3.0, _radius * 5.0)
	_base_fire.emitting = false
	tween.tween_callback(_base_fire.restart).set_delay(BASE_FIRE_FROM_SECONDS * pace)
	tween.tween_callback(_base_fire.set_emitting.bind(false)).set_delay(
		(BASE_FIRE_FROM_SECONDS + BASE_FIRE_SECONDS) * pace
	)


func _base_fire_process() -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = FlipbookPuffs.grow_process(_radius, BASE_FIRE_SIDE, 12.0)

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = _radius * BASE_FIRE_RING
	process.emission_ring_inner_radius = 0.0
	process.emission_ring_height = 0.0
	process.direction = Vector3.UP
	process.initial_velocity_min = _radius * BASE_FIRE_RISE.x
	process.initial_velocity_max = _radius * BASE_FIRE_RISE.y
	process.anim_speed_min = 0.9
	process.anim_speed_max = 1.0

	return process


func _add_lights() -> void:
	_fire_light.light_energy = 0.0
	_fire_light.shadow_enabled = false
	_fire_light.omni_attenuation = 0.6
	_look.add_child(_fire_light)
	# De cima para baixo, sem sombra: o clarão acende a cena inteira por um instante.
	_sky_flash.rotation.x = -PI / 2.0
	_sky_flash.shadow_enabled = false
	_sky_flash.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_sky_flash.visible = false
	_look.add_child(_sky_flash)


## Quad de lado 1 virado para a câmera pelo shader; a caixa de corte cobre qualquer giro.
func _add_billboard(material: Material) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	var billboard: MeshInstance3D = _add_mesh(quad)

	quad.material = material
	billboard.custom_aabb = AABB(Vector3.ONE * -0.75, Vector3.ONE * 1.5)

	return billboard


func _add_mesh(mesh: Mesh) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()

	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.add_child(part)

	return part


## Disco deitado de raio 1 (a escala do nó dá o alcance).
func _ring(material: Material) -> PlaneMesh:
	var plane: PlaneMesh = PlaneMesh.new()

	plane.size = Vector2(2.0, 2.0)
	plane.material = material

	return plane


## Tubo de altura 1 e raio 1 (a escala do nó dá o tamanho), sem tampas.
func _tube(material: Material) -> CylinderMesh:
	var tube: CylinderMesh = CylinderMesh.new()

	tube.bottom_radius = 1.0
	tube.top_radius = 1.0
	tube.height = 1.0
	tube.radial_segments = 64
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	tube.material = material

	return tube


func _reveal_part(tween: Tween, part: GeometryInstance3D, delay: float, seconds: float) -> void:
	_set_part(0.0, part, &"opacity")
	part.hide()
	tween.tween_callback(part.show).set_delay(delay)
	tween.tween_method(_set_part.bind(part, &"opacity"), 0.0, 1.0, seconds).set_delay(delay)


func _set_part(value: float, part: GeometryInstance3D, parameter: StringName) -> void:
	part.set_instance_shader_parameter(parameter, value)
