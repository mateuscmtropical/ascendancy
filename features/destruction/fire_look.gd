class_name FireLook
extends RefCounted
## Chama, fumaça e fagulha de uma célula de fogo (FireGrid): malhas e materiais de partícula
## feitos uma vez por tamanho de célula e divididos por toda grade de fogo, para abrir um chão
## novo não refazer ruído, rampas e curvas a cada vez.

const FLAME_SHADER: Shader = preload("res://art/shaders/flame.gdshader")
const SMOKE_SHADER: Shader = preload("res://art/shaders/smoke.gdshader")
const SPARK_SHADER: Shader = preload("res://art/shaders/ember_spark.gdshader")
const HEAT_COLORS: PackedColorArray = [
	Color(0.1, 0.004, 0.0),
	Color(0.6, 0.04, 0.004),
	Color(1.0, 0.22, 0.015),
	Color(1.0, 0.5, 0.07),
	Color(1.0, 0.85, 0.42),
]
const HEAT_OFFSETS: PackedFloat32Array = [0.0, 0.22, 0.55, 0.85, 1.0]
const FLAME_FADE: PackedColorArray = [
	Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.85), Color(1, 1, 1, 0)
]
const SMOKE_FADE: PackedColorArray = [
	Color(1, 1, 1, 0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)
]
const FADE_OFFSETS: PackedFloat32Array = [0.0, 0.15, 0.65, 1.0]
## Cada chama sorteia um tom entre estes: labaredas vermelhas, laranja e amarelas lado a lado.
const FLAME_TINTS: PackedColorArray = [
	Color(1.0, 0.55, 0.4), Color(1.0, 1.0, 1.0), Color(1.25, 1.1, 0.8)
]
const TINT_OFFSETS: PackedFloat32Array = [0.0, 0.5, 1.0]
const SPARK_SIZE: float = 0.05
## A labareda some perto da câmera, de invisível a inteira entre estes metros dela (os mesmos do
## capim em chamas, grass_flame.gdshader): o fogo em volta de quem lançou a bola de fogo não tapa
## mais o boneco nem o alvo (relatório de 2026-12-09, A24).
const NEAR_FADE: Vector2 = Vector2(1.5, 6.0)

static var _look_by_cell_size: Dictionary[float, FireLook] = {}

var flame_mesh: QuadMesh
var smoke_mesh: QuadMesh
var spark_mesh: QuadMesh
var flame_process: ParticleProcessMaterial
var smoke_process: ParticleProcessMaterial
var spark_process: ParticleProcessMaterial


static func for_cell_size(cell_size: float) -> FireLook:
	var look: FireLook = _look_by_cell_size.get(cell_size)

	if look == null:
		look = FireLook.new()
		look._build(cell_size)
		_look_by_cell_size[cell_size] = look

	return look


func _build(cell_size: float) -> void:
	var noise: FastNoiseLite = FastNoiseLite.new()
	var noise_texture: NoiseTexture2D = NoiseTexture2D.new()
	var heat_ramp: GradientTexture1D = _gradient_texture(HEAT_OFFSETS, HEAT_COLORS)
	var flame_material: ShaderMaterial = ShaderMaterial.new()
	var smoke_material: ShaderMaterial = ShaderMaterial.new()
	var spark_material: ShaderMaterial = ShaderMaterial.new()

	noise.frequency = 0.012
	noise.fractal_octaves = 4
	noise_texture.width = 256
	noise_texture.height = 256
	noise_texture.seamless = true
	noise_texture.noise = noise
	flame_material.shader = FLAME_SHADER
	flame_material.set_shader_parameter(&"noise_texture", noise_texture)
	flame_material.set_shader_parameter(&"heat_ramp", heat_ramp)
	flame_material.set_shader_parameter(&"energy", 0.8)
	flame_material.set_shader_parameter(&"variety", 1.0)
	flame_material.set_shader_parameter(&"near_fade_from", NEAR_FADE.x)
	flame_material.set_shader_parameter(&"near_fade_to", NEAR_FADE.y)
	smoke_material.shader = SMOKE_SHADER
	smoke_material.set_shader_parameter(&"noise_texture", noise_texture)
	smoke_material.set_shader_parameter(&"smoke_color", Color(0.09, 0.085, 0.09))
	smoke_material.set_shader_parameter(&"density", 0.6)
	smoke_material.set_shader_parameter(&"top_light", 0.5)
	spark_material.shader = SPARK_SHADER

	flame_mesh = QuadMesh.new()
	flame_mesh.size = Vector2(1.0, 1.5)
	flame_mesh.center_offset = Vector3(0, 0.6, 0)
	flame_mesh.material = flame_material
	smoke_mesh = QuadMesh.new()
	smoke_mesh.material = smoke_material
	spark_mesh = QuadMesh.new()
	spark_mesh.size = Vector2(SPARK_SIZE, SPARK_SIZE)
	spark_mesh.material = spark_material
	flame_process = _rising_process(Vector2(0.7, 2.5), Vector2(0.3, 1.4), 2.4, cell_size)
	flame_process.color_initial_ramp = _gradient_texture(TINT_OFFSETS, FLAME_TINTS)
	flame_process.scale_curve = _curve_texture([Vector2(0, 0.4), Vector2(0.3, 1), Vector2(1, 0.25)])
	flame_process.color_ramp = _gradient_texture(FADE_OFFSETS, FLAME_FADE)
	smoke_process = _rising_process(Vector2(1.8, 3.2), Vector2(0.8, 1.6), 0.9, cell_size)
	smoke_process.scale_curve = _curve_texture([Vector2(0, 0.35), Vector2(1, 1)])
	smoke_process.color_ramp = _gradient_texture(FADE_OFFSETS, SMOKE_FADE)
	spark_process = _rising_process(Vector2(0.6, 1.6), Vector2(1.0, 2.6), 1.2, cell_size)
	spark_process.color = FireGrid.LIGHT_COLOR
	spark_process.spread = 40.0
	spark_process.turbulence_enabled = true
	spark_process.turbulence_noise_strength = 0.8
	spark_process.color_ramp = _gradient_texture(FADE_OFFSETS, FLAME_FADE)


## Partícula que nasce espalhada pela célula e sobe; scale e speed são (mínimo, máximo).
func _rising_process(
	scale: Vector2, speed: Vector2, lift: float, cell_size: float
) -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(cell_size * 0.6, 0.05, cell_size * 0.6)
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.direction = Vector3.UP
	process.spread = 25.0
	process.initial_velocity_min = speed.x
	process.initial_velocity_max = speed.y
	process.gravity = Vector3(0, lift, 0)
	process.scale_min = scale.x
	process.scale_max = scale.y

	return process


func _gradient_texture(offsets: PackedFloat32Array, colors: PackedColorArray) -> GradientTexture1D:
	var gradient: Gradient = Gradient.new()
	var texture: GradientTexture1D = GradientTexture1D.new()

	gradient.offsets = offsets
	gradient.colors = colors
	texture.gradient = gradient

	return texture


func _curve_texture(points: Array[Vector2]) -> CurveTexture:
	var curve: Curve = Curve.new()
	var texture: CurveTexture = CurveTexture.new()

	for point in points:
		curve.add_point(point)

	texture.curve = curve

	return texture
