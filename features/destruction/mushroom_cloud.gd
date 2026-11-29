class_name MushroomCloud
extends Node3D
## Cogumelo da explosão lendária, do tamanho de uma detonação de verdade. Fogo e fumaça são
## flipbooks simulados (tools_src/bake_explosion_flipbooks.py, shader
## art/shaders/flipbook_smoke.gdshader) em poucos quads enormes, não novelos pequenos: a bola de
## fogo estoura e esfria em fumaça, o chapéu (miolo simulado vestido de novelos grandes que
## fervem em brasa e esfriam) sobe com a coluna atrás, a poeira corre rente
## ao chão para longe, a onda de choque e o anel de condensação abrem, e um clarão branco acende a
## cena inteira. O pilar de fogo (art/shaders/fire_pillar.gdshader) rasga o céu no disparo.
## play(força) mede tudo pela força da magia (0 a 1): a fraca é uma fração da cheia. Só visual.
## Depois de lifetime_for(força) segundos o nó se esconde (quem o contém o apaga).

## Raio da bola de fogo, em metros; todo o resto é medido em raios dela.
const WEAK_FIREBALL_RADIUS: float = 6.0
const STRONG_FIREBALL_RADIUS: float = 60.0
## A explosão fraca passa depressa; a cheia dura CLOUD_SECONDS.
const WEAK_PACE: float = 0.45
const STRONG_PACE: float = 1.0
## Topo e largura do chapéu no fim da subida, e de onde ele parte dentro da bola de fogo.
const CAP_TOP: float = 5.4
const CAP_WIDTH: float = 3.2
const CAP_START_TOP: float = 1.5
const CAP_START_WIDTH: float = 1.5
## Largura da coluna, alcance da poeira rente ao chão e da onda de choque.
const STEM_WIDTH: float = 0.95
const DUST_REACH: float = 5.0
const SHOCK_REACH: float = 7.5
const CONDENSATION_HEIGHT: float = 2.4
const CONDENSATION_REACH: float = 3.6
## Quanto do quad cada flipbook ocupa: o chapéu enche CAP_FILL da largura e fica
## CAP_TOP_MARGIN abaixo da borda de cima; a coluna enche STEM_FILL; o lado do quad da bola de
## fogo e do novelo de poeira em raios.
const CAP_FILL: float = 0.51
const CAP_TOP_MARGIN: float = 0.26
const STEM_FILL: float = 0.34
const FIREBALL_SIDE: float = 3.4
const DUST_PUFF_SIDE: Vector2 = Vector2(1.5, 2.3)
## Novelos que vestem o chapéu: lado e nuvem onde nascem (raio e achatamento), em larguras do
## chapéu; o centro da nuvem fica CAP_PUFF_DROP larguras abaixo do topo.
const CAP_PUFF_SIDE: Vector2 = Vector2(0.55, 0.85)
const CAP_PUFF_SPREAD: float = 0.4
const CAP_PUFF_FLATNESS: float = 0.55
const CAP_PUFF_DROP: float = 0.24
const CAP_PUFFS: int = 34
const CAP_PUFF_LOOPS: Vector2 = Vector2(2.5, 4.0)
const DUST_PUFFS: int = 56
## Pilar de fogo: raio e altura em raios; acende, segura e apaga.
const PILLAR_WIDTH: float = 0.14
const PILLAR_HEIGHT: float = 5.0
const PILLAR_RISE_SECONDS: float = 0.15
const PILLAR_HOLD_SECONDS: float = 0.9
const PILLAR_FADE_SECONDS: float = 1.2
## Tempos da explosão cheia, em segundos.
const FLASH_SECONDS: float = 0.6
const FIREBALL_SECONDS: float = 9.0
const CAP_APPEAR_DELAY: float = 0.7
const CAP_APPEAR_SECONDS: float = 2.2
const RISE_SECONDS: float = 16.0
const COOL_SECONDS: float = 11.0
const SHOCK_SECONDS: float = 2.4
const CONDENSATION_SECONDS: float = 3.2
const LINGER_SECONDS: float = 4.0
const DISSOLVE_SECONDS: float = 7.0
const CLOUD_SECONDS: float = RISE_SECONDS + LINGER_SECONDS + DISSOLVE_SECONDS
## Quantas vezes os flipbooks em loop dão a volta enquanto a nuvem dura.
const CAP_LOOPS: float = 3.0
const STEM_LOOPS: float = 5.0
## Clarão: luz do céu inteiro (sem sombra) e luz da bola de fogo, que fica laranja e apaga.
const FLASH_SKY_ENERGY: float = 3.0
const FLASH_LIGHT_ENERGY: float = 24.0
const FIRE_LIGHT_ENERGY: float = 8.0
const FIRE_LIGHT_COLOR: Color = Color(1.0, 0.55, 0.2)
const LIGHT_REACH: float = 14.0
const PILLAR_SHADER: Shader = preload("res://art/shaders/fire_pillar.gdshader")
const FIREBALL_MATERIAL: Material = preload("res://art/vfx/flipbooks/fireball_material.tres")
const CAP_MATERIAL: Material = preload("res://art/vfx/flipbooks/cap_material.tres")
const STEM_MATERIAL: Material = preload("res://art/vfx/flipbooks/stem_material.tres")
const DUST_MATERIAL: Material = preload("res://art/vfx/flipbooks/dust_material.tres")
const CAP_PUFF_MATERIAL: Material = preload("res://art/vfx/flipbooks/cap_puff_material.tres")
const SHOCK_MATERIAL: Material = preload("res://art/vfx/flipbooks/shock_ring_material.tres")
const CONDENSATION_MATERIAL: Material = preload(
	"res://art/vfx/flipbooks/condensation_ring_material.tres"
)

## Ruído das línguas do pilar de fogo.
@export var noise_texture: Texture2D

var _fireball: MeshInstance3D
var _cap: MeshInstance3D
var _stem: MeshInstance3D
var _pillar: MeshInstance3D
var _shock: MeshInstance3D
var _condensation: MeshInstance3D
var _cap_anchor: Node3D = Node3D.new()
var _cap_puffs: GPUParticles3D
var _dust: GPUParticles3D
var _fire_light: OmniLight3D = OmniLight3D.new()
var _sky_flash: DirectionalLight3D = DirectionalLight3D.new()
var _radius: float = 1.0
## 0 a 1: quanto o chapéu já subiu e quanto já abriu.
var _rise: float = 0.0
var _spread: float = 0.0


func _ready() -> void:
	var pillar: ShaderMaterial = ShaderMaterial.new()

	pillar.shader = PILLAR_SHADER
	pillar.set_shader_parameter(&"noise_texture", noise_texture)
	_stem = _add_billboard(STEM_MATERIAL)
	_cap = _add_billboard(CAP_MATERIAL)
	_fireball = _add_billboard(FIREBALL_MATERIAL)
	_pillar = _add_mesh(_tube(pillar))
	_shock = _add_mesh(_ring(SHOCK_MATERIAL))
	_condensation = _add_mesh(_ring(CONDENSATION_MATERIAL))
	add_child(_cap_anchor)
	_cap_puffs = FlipbookPuffs.add_emitter(_cap_anchor, CAP_PUFF_MATERIAL, 0.0, CAP_PUFFS)
	_cap_puffs.local_coords = true
	_dust = FlipbookPuffs.add_emitter(self, DUST_MATERIAL, 0.3, DUST_PUFFS)
	_add_lights()
	hide()
	set_process(false)


func _process(_delta: float) -> void:
	var cap_top: float = lerpf(CAP_START_TOP, CAP_TOP, _rise) * _radius
	var cap_width: float = lerpf(CAP_START_WIDTH, CAP_WIDTH, _spread) * _radius
	var cap_side: float = cap_width / CAP_FILL
	var cap_center: float = cap_top - cap_side * (0.5 - CAP_TOP_MARGIN)
	var stem_side: float = lerpf(CAP_START_WIDTH, STEM_WIDTH, _spread) * _radius / STEM_FILL

	_cap.position.y = cap_center
	_cap.scale = Vector3.ONE * cap_side
	_cap_anchor.position.y = cap_top - cap_width * CAP_PUFF_DROP
	_cap_anchor.scale = Vector3.ONE * cap_width
	_fireball.position.y = _cap_anchor.position.y
	_fire_light.position.y = cap_center
	_stem.position.y = cap_center * 0.5
	_stem.scale = Vector3(stem_side, cap_center, stem_side)


## Raio da bola de fogo dessa força (0 a 1), em metros: a fraca é dez vezes menor.
static func fireball_radius_for(strength: float) -> float:
	var share: float = clampf(strength, 0.0, 1.0)

	return lerpf(WEAK_FIREBALL_RADIUS, STRONG_FIREBALL_RADIUS, share * share)


## Altura do topo do chapéu no fim da subida, em metros.
static func cap_height_for(strength: float) -> float:
	return fireball_radius_for(strength) * CAP_TOP


## Largura do chapéu aberto, em metros.
static func cap_width_for(strength: float) -> float:
	return fireball_radius_for(strength) * CAP_WIDTH


## Até onde a poeira corre rente ao chão, em metros.
static func dust_reach_for(strength: float) -> float:
	return fireball_radius_for(strength) * DUST_REACH


static func pace_for(strength: float) -> float:
	return lerpf(WEAK_PACE, STRONG_PACE, clampf(strength, 0.0, 1.0))


## Quanto tempo o cogumelo dura, do clarão até sumir.
static func lifetime_for(strength: float) -> float:
	return CLOUD_SECONDS * pace_for(strength)


## Solta o cogumelo de uma explosão de força strength (0 = a mais fraca, 1 = a carga cheia).
func play(strength: float) -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var pace: float = pace_for(strength)

	_radius = fireball_radius_for(strength)
	_rise = 0.0
	_spread = 0.0
	show()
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
	_release_cap_puffs(pace)
	_release_dust(pace)
	tween.chain().tween_callback(_finish)


func _finish() -> void:
	hide()
	set_process(false)


## Clarão branco na cena inteira; a luz da bola de fogo fica laranja e apaga com ela.
func _flash(tween: Tween, strength: float, pace: float) -> void:
	var seconds: float = FLASH_SECONDS * pace

	_sky_flash.visible = true
	_sky_flash.light_energy = FLASH_SKY_ENERGY * lerpf(0.3, 1.0, strength)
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
	(
		tween
		. tween_property(
			_fire_light, "light_energy", 0.0, (FIREBALL_SECONDS - FLASH_SECONDS) * pace
		)
		. set_delay(seconds)
	)


func _shoot_pillar(tween: Tween, pace: float) -> void:
	var height: float = _radius * PILLAR_HEIGHT
	var width: float = _radius * PILLAR_WIDTH
	var rise: float = PILLAR_RISE_SECONDS * pace

	_pillar.scale = Vector3(width, 0.01, width)
	_pillar.position.y = 0.0
	(
		tween
		. tween_property(_pillar, "scale", Vector3(width, height, width), rise)
		. set_trans(Tween.TRANS_EXPO)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_property(_pillar, "position:y", height * 0.5, rise)
	(
		tween
		. tween_method(_set_part.bind(_pillar, &"strength"), 1.0, 0.0, PILLAR_FADE_SECONDS * pace)
		. set_delay(rise + PILLAR_HOLD_SECONDS * pace)
	)


## A bola de fogo toca o flipbook uma vez: estoura, rola, esfria e se desfaz dentro do chapéu.
func _burst_fireball(tween: Tween, pace: float) -> void:
	var seconds: float = FIREBALL_SECONDS * pace

	_fireball.scale = Vector3.ONE * _radius * FIREBALL_SIDE
	_fireball.show()
	tween.tween_method(_set_part.bind(_fireball, &"age"), 0.0, 1.0, seconds)
	tween.tween_method(_set_part.bind(_fireball, &"frame_progress"), 0.0, 1.0, seconds)
	tween.tween_callback(_fireball.hide).set_delay(seconds)


## Chapéu e coluna aparecem de dentro da bola de fogo, sobem freando, esfriam e se desfazem.
func _raise_cloud(tween: Tween, pace: float) -> void:
	var rise: float = RISE_SECONDS * pace
	var total: float = CLOUD_SECONDS * pace
	var appear: float = CAP_APPEAR_SECONDS * pace
	var delay: float = CAP_APPEAR_DELAY * pace
	var dissolve: float = DISSOLVE_SECONDS * pace

	tween.tween_property(self, "_rise", 1.0, rise).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_IN_OUT
	)
	tween.tween_property(self, "_spread", 1.0, rise).set_trans(Tween.TRANS_CUBIC).set_ease(
		Tween.EASE_OUT
	)
	tween.tween_method(_set_part.bind(_cap, &"frame_progress"), 0.0, CAP_LOOPS, total)
	tween.tween_method(_set_part.bind(_stem, &"frame_progress"), 0.0, STEM_LOOPS, total)

	for part: MeshInstance3D in [_cap, _stem]:
		_set_part(0.0, part, &"opacity")
		_set_part(0.0, part, &"age")
		tween.tween_method(_set_part.bind(part, &"opacity"), 0.0, 1.0, appear).set_delay(delay)
		tween.tween_method(_set_part.bind(part, &"heat"), 1.0, 0.0, COOL_SECONDS * pace)
		tween.tween_method(_set_part.bind(part, &"age"), 0.0, 1.0, dissolve).set_delay(
			total - dissolve
		)


## Anel deitado que abre de dentro da bola de fogo até reach raios, a height raios do chão.
func _open_ring(
	tween: Tween, ring: MeshInstance3D, height: float, reach: float, seconds: float, delay: float
) -> void:
	ring.position.y = maxf(height * _radius, 0.1)
	ring.scale = Vector3.ONE * _radius * 0.6
	_set_part(0.0, ring, &"fade")
	(
		tween
		. tween_property(ring, "scale", Vector3.ONE * _radius * reach, seconds)
		. set_delay(delay)
		. set_trans(Tween.TRANS_QUAD)
		. set_ease(Tween.EASE_OUT)
	)
	tween.tween_method(_set_part.bind(ring, &"fade"), 1.0, 0.0, seconds).set_delay(delay)


## Novelos do chapéu: nascem numa nuvem achatada medida em larguras do chapéu e sobem e
## crescem com ele (a âncora leva posição e escala); o flipbook ferve, a brasa esfria.
func _release_cap_puffs(pace: float) -> void:
	var process: ParticleProcessMaterial = FlipbookPuffs.grow_process(1.0, CAP_PUFF_SIDE, 180.0)

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = CAP_PUFF_SPREAD
	process.emission_shape_scale = Vector3(1.0, CAP_PUFF_FLATNESS, 1.0)
	process.scale_curve = FlipbookPuffs.ramp(0.8, 1.0)
	process.anim_offset_max = 1.0
	process.anim_speed_min = CAP_PUFF_LOOPS.x
	process.anim_speed_max = CAP_PUFF_LOOPS.y
	_cap_puffs.process_material = process
	_cap_puffs.lifetime = CLOUD_SECONDS * pace
	_cap_puffs.visibility_aabb = AABB(Vector3.ONE * -1.5, Vector3.ONE * 3.0)
	_cap_puffs.restart()


## Muro de poeira que corre rente ao chão para fora, freando até parar em DUST_REACH raios.
func _release_dust(pace: float) -> void:
	var process: ParticleProcessMaterial = FlipbookPuffs.grow_process(_radius, DUST_PUFF_SIDE, 6.0)
	var lifetime: float = RISE_SECONDS * pace
	var reach: float = _radius * DUST_REACH

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = _radius * 0.9
	process.emission_ring_inner_radius = _radius * 0.4
	process.emission_ring_height = 0.0
	# A velocidade para fora cai em linha reta até zero: anda metade do que andaria sem frear.
	process.radial_velocity_min = reach * 2.0 / lifetime * 0.7
	process.radial_velocity_max = reach * 2.0 / lifetime
	process.radial_velocity_curve = FlipbookPuffs.ramp(1.0, 0.0)
	process.anim_speed_min = 0.9
	process.anim_speed_max = 1.0
	_dust.process_material = process
	_dust.lifetime = lifetime
	_dust.visibility_aabb = FlipbookPuffs.reach_box(reach + _radius * 2.0, _radius * 3.0)
	_dust.restart()


func _add_lights() -> void:
	_fire_light.light_energy = 0.0
	_fire_light.shadow_enabled = false
	_fire_light.omni_attenuation = 0.6
	add_child(_fire_light)
	# De cima para baixo, sem sombra: o clarão acende a cena inteira por um instante.
	_sky_flash.rotation.x = -PI / 2.0
	_sky_flash.shadow_enabled = false
	_sky_flash.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_sky_flash.visible = false
	add_child(_sky_flash)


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
	add_child(part)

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


func _set_part(value: float, part: MeshInstance3D, parameter: StringName) -> void:
	part.set_instance_shader_parameter(parameter, value)
