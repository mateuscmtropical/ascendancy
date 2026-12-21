class_name KnightRage
extends Node3D
## O berserk do Cavaleiro renegado visto de longe: no estouro, uma coluna de brasa da altura de uma
## casa, um anel de fogo que corre pelo chão e o clarão; depois, as chamas que ficam subindo do
## corpo dele até o fim da luta. Só desenho. Números do Claude, dono não escolheu.

const COLOR: Color = Color(1.0, 0.3, 0.06)
const FLAMES: int = 90
const PILLAR: int = 260
const RING_METRES: float = 11.0
const RING_SECONDS: float = 0.55
## Clarão no estouro, luz que fica e quanto demora de um ao outro.
const FLASH: Vector3 = Vector3(12.0, 2.0, 1.4)
const LIGHT_RANGE: float = 13.0

static var _spot: GradientTexture2D

var _flames: CPUParticles3D
var _pillar: CPUParticles3D
var _ring: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()


func _ready() -> void:
	_flames = _emitter(FLAMES, 0.7, 0.11, Vector3(0.34, 0.65, 0.26), Vector2(1.0, 2.4))
	_flames.position.y = 0.95
	_pillar = _emitter(PILLAR, 1.1, 0.17, Vector3(0.75, 0.3, 0.75), Vector2(3.0, 9.0))
	_pillar.one_shot = true
	_pillar.explosiveness = 0.75
	_ring.mesh = _ring_mesh()
	_ring.position.y = 0.06
	_ring.visible = false
	add_child(_ring)
	_light.position.y = 1.3
	_light.light_color = COLOR
	_light.light_energy = 0.0
	_light.omni_range = LIGHT_RANGE
	_light.shadow_enabled = false
	add_child(_light)


## O berserk começou.
func flare() -> void:
	var tween: Tween = create_tween().set_parallel()

	_flames.emitting = true
	_pillar.restart()
	_ring.visible = true
	_ring.scale = Vector3.ONE * 0.05
	_light.light_energy = FLASH.x
	tween.tween_property(_light, "light_energy", FLASH.y, FLASH.z)
	tween.tween_property(_ring, "scale", Vector3.ONE, RING_SECONDS).set_ease(Tween.EASE_OUT)
	tween.tween_property(_ring, "transparency", 1.0, RING_SECONDS)
	tween.chain().tween_callback(_ring.hide)


func is_burning() -> bool:
	return _flames.emitting


func _emitter(
	amount: int, seconds: float, width: float, box: Vector3, speed: Vector2
) -> CPUParticles3D:
	var emitter: CPUParticles3D = CPUParticles3D.new()
	var quad: QuadMesh = QuadMesh.new()
	var fading: Gradient = Gradient.new()
	var dying: Curve = Curve.new()

	# amarela embaixo, vermelha em cima, e cada labareda afina até sumir
	fading.set_color(0, Color(1.0, 2.2, 2.5))
	fading.set_color(1, Color(0.7, 0.25, 0.3, 0.0))
	dying.add_point(Vector2(0.0, 1.0))
	dying.add_point(Vector2(1.0, 0.15))
	quad.size = Vector2(width, width * 3.2)
	quad.material = _look(BaseMaterial3D.BILLBOARD_PARTICLES)
	# somado ao céu claro o fogo ficava rosa
	(quad.material as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	emitter.mesh = quad
	emitter.amount = amount
	emitter.lifetime = seconds
	emitter.emitting = false
	emitter.local_coords = false
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emitter.emission_box_extents = box
	emitter.direction = Vector3.UP
	emitter.spread = 9.0
	emitter.gravity = Vector3.UP * 0.8
	emitter.initial_velocity_min = speed.x
	emitter.initial_velocity_max = speed.y
	emitter.scale_amount_min = 0.45
	emitter.scale_amount_curve = dying
	emitter.color_ramp = fading
	add_child(emitter)

	return emitter


func _ring_mesh() -> PlaneMesh:
	var plane: PlaneMesh = PlaneMesh.new()
	var material: StandardMaterial3D = _look(BaseMaterial3D.BILLBOARD_DISABLED)
	var band: Gradient = Gradient.new()
	var picture: GradientTexture2D = _round(band)

	band.offsets = PackedFloat32Array([0.0, 0.7, 0.88, 1.0])
	band.colors = PackedColorArray(
		[Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.12), Color.WHITE, Color(1, 1, 1, 0.0)]
	)
	material.albedo_texture = picture
	plane.size = Vector2.ONE * RING_METRES
	plane.material = material

	return plane


func _look(billboard: BaseMaterial3D.BillboardMode) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = billboard
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_color = COLOR * 2.2
	material.albedo_texture = _soft_spot()

	return material


static func _soft_spot() -> GradientTexture2D:
	if _spot == null:
		var gradient: Gradient = Gradient.new()

		gradient.set_color(0, Color.WHITE)
		gradient.set_color(1, Color(1, 1, 1, 0.0))
		_spot = _round(gradient)

	return _spot


static func _round(gradient: Gradient) -> GradientTexture2D:
	var picture: GradientTexture2D = GradientTexture2D.new()

	picture.gradient = gradient
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)

	return picture
