class_name WaterMist
extends GPUParticles3D
## A bruma no pé de uma queda d'água: gotas que saltam e uma névoa baixa que se desfaz. Quanto mais
## alta a queda, mais larga. Só visual; quem a põe a esconde de longe (ArchesWater). Números do
## Claude.

const SEEN_TO: float = 230.0
const PUFFS: int = 26
const PUFF_SECONDS: float = 2.6
const COLOR: Color = Color(0.86, 0.92, 0.95, 0.34)
## Raio da nuvem com a queda mais baixa e com a de 25 m, e o tamanho de cada novelo.
const WIDTH: Vector2 = Vector2(0.8, 1.9)
const TALLEST: float = 25.0
const PUFF: Vector2 = Vector2(0.9, 2.1)

## Uma malha só para todas.
static var _quad: QuadMesh


func _init(drop: float) -> void:
	var share: float = clampf(drop / TALLEST, 0.0, 1.0)
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var wide: float = lerpf(WIDTH.x, WIDTH.y, share)

	amount = PUFFS
	lifetime = PUFF_SECONDS
	preprocess = PUFF_SECONDS
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = wide * 0.6
	process.direction = Vector3.UP
	process.spread = 70.0
	process.initial_velocity_min = 0.5
	process.initial_velocity_max = 1.0 + share * 1.4
	process.gravity = Vector3(0.12, -0.25, 0.06)
	process.damping_min = 0.3
	process.damping_max = 0.7
	process.angle_max = 360.0
	process.scale_min = PUFF.x
	process.scale_max = lerpf(PUFF.x * 1.2, PUFF.y, share)
	process.color = COLOR
	process.color_ramp = _fade()
	process_material = process
	draw_pass_1 = _puff()
	visibility_aabb = AABB(Vector3(-5.0, -2.0, -5.0), Vector3(10.0, 8.0, 10.0))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _fade() -> GradientTexture1D:
	var ramp: GradientTexture1D = GradientTexture1D.new()
	var shades: Gradient = Gradient.new()

	shades.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	shades.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	ramp.gradient = shades

	return ramp


static func _puff() -> QuadMesh:
	if _quad != null:
		return _quad

	var paint: StandardMaterial3D = StandardMaterial3D.new()
	var dot: GradientTexture2D = GradientTexture2D.new()
	var shades: Gradient = Gradient.new()

	shades.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	shades.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	dot.gradient = shades
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	paint.albedo_texture = dot
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 1.0
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = 0.8
	_quad = QuadMesh.new()
	_quad.material = paint

	return _quad
