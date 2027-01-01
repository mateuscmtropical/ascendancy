class_name KnightRage
extends Node3D
## O berserk do Cavaleiro renegado visto de longe: no estouro, uma coluna de fogo da altura de uma
## casa, um anel de fogo que corre pelo chão e o clarão; depois, o poder que sai do corpo inteiro
## como fogo roxo (dono, 23/12) até o fim da luta: línguas presas aos ossos (PowerWisps), que sobem
## e ficam para trás do golpe, e labaredas soltas. Só desenho. Números do Claude, dono não escolheu.

const COLOR: Color = Color(0.5, 0.13, 1.0)
## A labareda do jogo (flame.gdshader) com a cor da fúria.
const FLAME: ShaderMaterial = preload("res://art/vfx/knight_fury_flame.tres")
const FLAMES: int = 90
const PILLAR: int = 150
## O anel soma a cor dele à do clarão no chão: com mais vermelho do que isso ele saía rosa.
const RING_COLOR: Color = Color(0.62, 0.2, 1.3)
const RING_METRES: float = 11.0
const RING_SECONDS: float = 0.55
## Clarão no estouro, luz que fica e quanto demora de um ao outro.
const FLASH: Vector3 = Vector3(12.0, 1.4, 1.4)
const LIGHT_RANGE: float = 13.0
## Osso -> as raízes do fogo em volta dele, na pose de descanso do corpo: quantas, o começo e o fim
## do trecho (m), o raio (m) e o tamanho das línguas. Os do lado direito são o espelho.
const FIRE: Dictionary[String, Array] = {
	"spine_03": [12, Vector3(0.0, 1.27, 0.0), Vector3(0.0, 1.56, -0.02), 0.17, 0.42],
	"spine_01": [9, Vector3(0.0, 1.0, -0.02), Vector3(0.0, 1.22, 0.0), 0.16, 0.34],
	"upperarm_l": [6, Vector3(0.2, 1.54, -0.06), Vector3(0.41, 1.54, -0.07), 0.07, 0.32],
	"lowerarm_l": [6, Vector3(0.43, 1.54, -0.07), Vector3(0.62, 1.54, -0.06), 0.055, 0.27],
	"thigh_l": [6, Vector3(0.085, 0.62, -0.03), Vector3(0.085, 0.98, -0.03), 0.09, 0.3],
	"calf_l": [5, Vector3(0.085, 0.16, -0.07), Vector3(0.085, 0.54, -0.04), 0.07, 0.24],
}
## Quanto cada língua sobe para cada tanto que abre para fora.
const FIRE_LIFT: float = 1.3

static var _fires: Dictionary[String, ArrayMesh] = {}

var _flames: CPUParticles3D
var _pillar: CPUParticles3D
var _ring: MeshInstance3D = MeshInstance3D.new()
var _light: OmniLight3D = OmniLight3D.new()


func _ready() -> void:
	_flames = _emitter(FLAMES, 0.65, 0.42, Vector3(0.24, 0.6, 0.2), Vector2(0.6, 1.7))
	_flames.position.y = 0.95
	_pillar = _emitter(PILLAR, 1.0, 0.7, Vector3(0.6, 0.3, 0.6), Vector2(3.0, 9.0))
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


## O corpo inteiro solta fogo: body é a malha dele, filha do esqueleto. Quem acende é o ignite.
func clothe(body: MeshInstance3D) -> void:
	for named: String in FIRE:
		for bone: String in (
			[named, named.replace("_l", "_r")] if named.ends_with("_l") else [named]
		):
			var fire: PowerWisps = PowerWisps.new()

			if not _fires.has(bone):
				_fires[bone] = _fire_of(named, bone != named)

			fire.name = "Fire_%s" % bone
			fire.bone_name = bone
			fire.mesh = _fires[bone]
			fire.custom_aabb = fire.mesh.get_aabb().grow(PowerWisps.REACH)
			body.add_child(fire)


func is_burning() -> bool:
	return _flames.emitting


static func _fire_of(bone: String, is_mirrored: bool) -> ArrayMesh:
	var generator: RandomNumberGenerator = RandomNumberGenerator.new()
	var info: Array = FIRE[bone]
	var axis: Vector3 = (info[2] - info[1]).normalized()
	var across: Vector3 = axis.cross(Vector3.BACK).normalized()
	var mirror: Vector3 = Vector3(-1.0 if is_mirrored else 1.0, 1.0, 1.0)
	var roots: Array[Array] = []

	generator.seed = hash(bone)

	for index: int in info[0]:
		var share: float = (index + generator.randf()) / info[0]
		var out: Vector3 = across.rotated(axis, TAU * index * 0.382)
		var way: Vector3 = (out + Vector3.UP * FIRE_LIFT).normalized()
		var length: float = info[4] * generator.randf_range(0.7, 1.25)

		roots.append(
			[(info[1].lerp(info[2], share) + out * info[3]) * mirror, way * length * mirror]
		)

	return PowerWisps.build(roots, hash(bone))


func _emitter(
	amount: int, seconds: float, width: float, box: Vector3, speed: Vector2
) -> CPUParticles3D:
	var emitter: CPUParticles3D = CPUParticles3D.new()
	var quad: QuadMesh = QuadMesh.new()
	var fading: Gradient = Gradient.new()
	var dying: Curve = Curve.new()

	# cada labareda acende, sobe, afina e some; a cor e a forma são do shader
	fading.set_color(0, Color.WHITE)
	fading.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	dying.add_point(Vector2(0.0, 0.55))
	dying.add_point(Vector2(0.25, 1.0))
	dying.add_point(Vector2(1.0, 0.3))
	quad.size = Vector2(width, width * 1.7)
	quad.material = FLAME
	emitter.mesh = quad
	emitter.amount = amount
	emitter.lifetime = seconds
	emitter.emitting = false
	emitter.local_coords = false
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emitter.emission_box_extents = box
	emitter.direction = Vector3.UP
	emitter.spread = 9.0
	# o ângulo é a semente da forma no shader
	emitter.angle_max = 360.0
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
	var material: StandardMaterial3D = _look()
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


func _look() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = RING_COLOR

	return material


static func _round(gradient: Gradient) -> GradientTexture2D:
	var picture: GradientTexture2D = GradientTexture2D.new()

	picture.gradient = gradient
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)

	return picture
