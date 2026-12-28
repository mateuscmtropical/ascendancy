class_name ArmorSoul
extends Node3D
## O que mora dentro da armadura viva (LivingArmorModel): apagada enquanto é estátua. Ao acordar, um
## clarão frio sai pelas frestas, um anel de fagulhas corre em volta do corpo e a névoa azul passa a
## subir do elmo e do peito, ficando para trás de quem se mexe; no golpe, a luz e os olhos sobem
## junto. Voltando ao posto, a névoa morre e a luz apaga; na morte, ela escapa de uma vez para cima.
## Só desenho, sem sombra e sem custo dormindo: os nós nascem no primeiro despertar.
## Números do Claude, dono não escolheu.

const COLOR: Color = Color(0.45, 0.68, 1.0)
## A luz que cai no chão e no corpo, mais funda que a das fagulhas.
const LIGHT_COLOR: Color = Color(0.32, 0.6, 1.0)
const FLAME: ShaderMaterial = preload("res://art/vfx/armor_soul_flame.tres")
const HEAD_BONE: String = "Head"
const CHEST_BONE: String = "spine_03"
## Clarão ao acordar, a luz que fica e a do golpe. A que fica é baixa: a 1,5 tingia a armadura e o
## chão inteiros de azul e apagava o desenho dela.
const LIGHT: Vector3 = Vector3(5.0, 0.42, 1.4)
const LIGHT_RANGE: float = 3.0
const FLASH_SECONDS: float = 0.9
## Quanto a luz fica à frente do rosto (m): dentro do elmo ela não acenderia o peito nem o chão.
const LIGHT_AHEAD: float = 0.45
## De longe a luz some antes da armadura: são dezenas na masmorra.
const LIGHT_FADE: Vector2 = Vector2(22.0, 6.0)
const HALO_SIZE: Vector2 = Vector2(0.22, 0.1)
const HALO_ENERGY: float = 0.6
## Quantos por segundo a luz persegue o alvo dela.
const EASE: float = 9.0
## A névoa é fina e larga: mais forte e estreita, parecia uma vela acesa na cabeça. Nasce no meio
## do corpo, que a esconde: só aparece em volta dele, sem tapar o rosto nem o emblema das costas.
const MIST_ALPHA: float = 0.42
const HEAD_MIST: int = 12
const BODY_MIST: int = 16
const SPARKS: int = 12
## Correndo, a névoa queima mais depressa (por m/s): lenta, ficava um borrão solto onde ela saiu.
const RUSH: float = 0.7
const MOST_RUSH: float = 4.0
const BURST: int = 44

static var _halo_mesh: QuadMesh
static var _spark_mesh: QuadMesh

var is_lit: bool = false
## Diz se quem veste a armadura está no meio de um golpe; vazio, nunca.
var is_striking: Callable

var _light: OmniLight3D = OmniLight3D.new()
var _halo: MeshInstance3D = MeshInstance3D.new()
var _breath: Array[CPUParticles3D] = []
var _burst: CPUParticles3D
## Emissor -> [osso, lugar nele]: seguem o osso mas não giram com ele, para a névoa subir sempre.
var _rides: Dictionary[CPUParticles3D, Array] = {}
var _flash: float = 0.0
var _was_at: Vector3 = Vector3.INF


## body: o corpo com o esqueleto; eyes: o meio dos olhos na pose de descanso do esqueleto.
static func inside(body: Node3D, eyes: Vector3) -> ArmorSoul:
	var soul: ArmorSoul = ArmorSoul.new()
	var skeleton: Skeleton3D = body.get_node(CharacterModel.SKELETON_PATH)
	var head: BoneAttachment3D = soul._hang(skeleton, HEAD_BONE)
	var chest: BoneAttachment3D = soul._hang(skeleton, CHEST_BONE)
	var in_head: Transform3D = (
		skeleton.get_bone_global_rest(skeleton.find_bone(HEAD_BONE)).affine_inverse()
	)
	var in_chest: Transform3D = (
		skeleton.get_bone_global_rest(skeleton.find_bone(CHEST_BONE)).affine_inverse()
	)

	soul.name = "Soul"
	body.add_child(soul)
	soul._light_face(head, in_head, eyes)
	soul._breath = [
		soul._mist(head, in_head * (eyes + Vector3(0.0, 0.0, -0.1)), HEAD_MIST, 0.3, 0.05),
		soul._mist(chest, in_chest * (eyes + Vector3(0.0, -0.4, -0.12)), BODY_MIST, 0.42, 0.13),
		soul._sparks(chest, in_chest * (eyes + Vector3(0.0, -0.5, 0.0)), SPARKS, 1.3, false),
	]
	soul._burst = soul._sparks(chest, in_chest * (eyes + Vector3(0.0, -0.5, 0.0)), BURST, 0.8, true)
	soul._show_light(0.0)

	return soul


## Compila os materiais na carga da fase: sem isto o primeiro despertar engasgava.
static func warm(host: Node3D) -> void:
	var sample: ArmorSoul = ArmorSoul.new()

	sample._breath = [
		sample._mist(sample, Vector3.ZERO, 4, 0.3, 0.1),
		sample._sparks(sample, Vector3.ZERO, 4, 1.0, false),
	]
	sample._halo.mesh = _halo_look()
	sample.add_child(sample._halo)
	sample.add_child(sample._light)
	EffectPrewarm.keep(sample, host)
	# Só na árvore: aceso fora dela, o emissor reclama que não tem lugar no mundo.
	sample._breathe(true)


func wake() -> void:
	is_lit = true
	_flash = 1.0
	_follow_bones()
	_burst.restart()
	_breathe(true)
	set_process(true)


func sleep() -> void:
	is_lit = false
	_breathe(false)


## O corpo caiu: o que havia dentro sai de uma vez.
func leave() -> void:
	if is_lit:
		_flash = 0.7
		_burst.direction = Vector3.UP
		_burst.spread = 28.0
		_burst.restart()

	sleep()


## Quanto da luz do golpe este instante pede: 0 fora dele, 1 com a arma passando.
func fervor() -> float:
	return 1.0 if is_lit and is_striking.is_valid() and is_striking.call() else 0.0


func _ready() -> void:
	set_process(is_lit)


func _process(delta: float) -> void:
	var wanted: float = 0.0

	_follow_bones()
	_rush(delta)
	_flash = maxf(_flash - delta / FLASH_SECONDS, 0.0)

	if is_lit:
		wanted = lerpf(LIGHT.y, LIGHT.z, fervor())

	wanted = maxf(wanted, LIGHT.x * _flash * _flash)
	_show_light(lerpf(_light.light_energy, wanted, 1.0 - exp(-EASE * delta)))

	if not is_lit and _light.light_energy < 0.01:
		_show_light(0.0)
		set_process(false)


func _follow_bones() -> void:
	for emitter in _rides:
		emitter.global_position = (_rides[emitter][0] as Node3D).to_global(_rides[emitter][1])


func _rush(delta: float) -> void:
	var here: Vector3 = global_position
	var speed: float = here.distance_to(_was_at) / delta if _was_at.is_finite() else 0.0

	_was_at = here

	for mist in _breath:
		mist.speed_scale = lerpf(
			mist.speed_scale, clampf(1.0 + speed * RUSH, 1.0, MOST_RUSH), 1.0 - exp(-EASE * delta)
		)


func _show_light(energy: float) -> void:
	_light.light_energy = energy
	_light.visible = energy > 0.0
	_halo.visible = energy > 0.0
	_halo.scale = Vector3.ONE * clampf(energy / LIGHT.y, 0.0, 1.7)


func _breathe(is_on: bool) -> void:
	for mist in _breath:
		mist.emitting = is_on


func _hang(skeleton: Skeleton3D, bone: String) -> BoneAttachment3D:
	var held: BoneAttachment3D = BoneAttachment3D.new()

	held.name = "Soul_" + bone
	held.bone_name = bone
	skeleton.add_child(held)

	return held


func _light_face(head: BoneAttachment3D, in_head: Transform3D, eyes: Vector3) -> void:
	_light.light_color = LIGHT_COLOR
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_FADE.x
	_light.distance_fade_length = LIGHT_FADE.y
	_light.position = in_head * (eyes + Vector3(0.0, -0.06, LIGHT_AHEAD))
	head.add_child(_light)
	_halo.mesh = _halo_look()
	_halo.position = in_head * (eyes + Vector3(0.0, 0.0, 0.05))
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(_halo)


## Línguas de névoa acesa (o shader das chamas, frio) que sobem e ficam no mundo.
func _mist(
	holder: Node3D, spot: Vector3, amount: int, width: float, reach: float
) -> CPUParticles3D:
	var mist: CPUParticles3D = _emitter(holder, spot, amount, 1.6, MIST_ALPHA)
	var quad: QuadMesh = QuadMesh.new()
	var grown: Curve = Curve.new()

	quad.size = Vector2(width, width * 1.7)
	quad.material = FLAME
	grown.add_point(Vector2(0.0, 0.35))
	grown.add_point(Vector2(0.35, 1.0))
	grown.add_point(Vector2(1.0, 0.55))
	mist.mesh = quad
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	mist.emission_sphere_radius = reach
	mist.direction = Vector3.UP
	mist.spread = 38.0
	mist.angle_max = 360.0
	mist.gravity = Vector3.UP * 0.18
	mist.initial_velocity_min = 0.08
	mist.initial_velocity_max = 0.3
	mist.scale_amount_min = 0.6
	mist.scale_amount_curve = grown

	return mist


func _sparks(
	holder: Node3D, spot: Vector3, amount: int, seconds: float, is_burst: bool
) -> CPUParticles3D:
	var sparks: CPUParticles3D = _emitter(holder, spot, amount, seconds)
	var dying: Curve = Curve.new()

	dying.add_point(Vector2(0.0, 1.0))
	dying.add_point(Vector2(1.0, 0.0))
	sparks.mesh = _spark_look()
	sparks.scale_amount_min = 0.4
	sparks.scale_amount_curve = dying
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.34

	if is_burst:
		sparks.one_shot = true
		sparks.explosiveness = 0.92
		sparks.direction = Vector3(0.0, 0.5, 0.0)
		sparks.spread = 180.0
		sparks.flatness = 0.55
		sparks.gravity = Vector3.UP * 0.9
		sparks.damping_min = 2.5
		sparks.damping_max = 4.0
		sparks.initial_velocity_min = 1.4
		sparks.initial_velocity_max = 3.6
	else:
		sparks.direction = Vector3.UP
		sparks.spread = 24.0
		sparks.gravity = Vector3.UP * 0.25
		sparks.initial_velocity_min = 0.2
		sparks.initial_velocity_max = 0.7

	return sparks


func _emitter(
	holder: Node3D, spot: Vector3, amount: int, seconds: float, alpha: float = 1.0
) -> CPUParticles3D:
	var emitter: CPUParticles3D = CPUParticles3D.new()
	var fading: Gradient = Gradient.new()

	fading.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fading.colors = PackedColorArray(
		[Color(1, 1, 1, 0.0), Color(1, 1, 1, alpha), Color(1, 1, 1, 0.0)]
	)
	emitter.amount = amount
	emitter.lifetime = seconds
	emitter.lifetime_randomness = 0.35
	emitter.emitting = false
	emitter.local_coords = false
	emitter.color_ramp = fading
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rides[emitter] = [holder, spot]
	add_child(emitter)

	return emitter


static func _halo_look() -> QuadMesh:
	if _halo_mesh == null:
		_halo_mesh = QuadMesh.new()
		_halo_mesh.size = HALO_SIZE
		_halo_mesh.material = _soft_look(HALO_ENERGY, BaseMaterial3D.BILLBOARD_ENABLED)

	return _halo_mesh


static func _spark_look() -> QuadMesh:
	if _spark_mesh == null:
		_spark_mesh = QuadMesh.new()
		_spark_mesh.size = Vector2.ONE * 0.045
		_spark_mesh.material = _soft_look(4.0, BaseMaterial3D.BILLBOARD_PARTICLES)

	return _spark_mesh


## Uma mancha redonda e macia que só soma luz.
static func _soft_look(energy: float, facing: BaseMaterial3D.BillboardMode) -> StandardMaterial3D:
	var look: StandardMaterial3D = StandardMaterial3D.new()
	var round_spot: GradientTexture2D = GradientTexture2D.new()
	var falling: Gradient = Gradient.new()

	falling.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
	falling.colors = PackedColorArray(
		[Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.0)]
	)
	round_spot.width = 64
	round_spot.height = 64
	round_spot.gradient = falling
	round_spot.fill = GradientTexture2D.FILL_RADIAL
	round_spot.fill_from = Vector2(0.5, 0.5)
	round_spot.fill_to = Vector2(1.0, 0.5)
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.billboard_mode = facing
	look.billboard_keep_scale = true
	look.vertex_color_use_as_albedo = facing == BaseMaterial3D.BILLBOARD_PARTICLES
	look.albedo_texture = round_spot
	look.albedo_color = Color(COLOR.r * energy, COLOR.g * energy, COLOR.b * energy)
	look.disable_receive_shadows = true

	return look
