class_name ChimneySmoke
extends Node3D
## Fumaça das chaminés da vila: de cada boca (Marker3D no grupo "chimney", posto por
## build_hub_scene.py a partir dos marcadores das casas) sobe um fio de fumaça que engrossa, deita
## com o vento e some. De dia é cinza claro; de noite escurece com o céu (o shader é sem luz, então
## a cor acompanha a luz do dia). Some de longe.

const CHIMNEY_GROUP: StringName = &"chimney"
const SMOKE_SHADER: Shader = preload("res://art/shaders/smoke.gdshader")
const PUFFS: int = 20
const PUFF_SECONDS: float = 8.0
## Velocidade de saída da boca (metros por segundo, mínimo e máximo).
const RISE: Vector2 = Vector2(0.6, 1.0)
## Vento que deita o fio e o calor que o empurra para cima (aceleração), na direção do vento do
## capim e do pólen. Sem turbulência: ela freia a subida a cada quadro e o fio não sai da boca.
const WIND: Vector3 = Vector3(0.22, 0.12, 0.11)
## Lado do novelo ao sair (metros) e quanto ele cresce até sumir.
const PUFF_SIDE: Vector2 = Vector2(0.7, 1.1)
const GROWTH: float = 5.0
const DAY_COLOR: Color = Color(0.62, 0.62, 0.64)
const NIGHT_COLOR: Color = Color(0.1, 0.11, 0.14)
const VISIBLE_METERS: float = 180.0
## Mudança mínima de claridade para reescrever a cor da fumaça no shader.
const COLOR_REFRESH_STEP: float = 0.002

@export var day_night: DayNightCycle

var _material: ShaderMaterial = ShaderMaterial.new()
var _last_day_amount: float = -1.0


func _ready() -> void:
	var mesh: QuadMesh = _puff_mesh()
	var process: ParticleProcessMaterial = _puff_process()

	for chimney: Node in get_tree().get_nodes_in_group(CHIMNEY_GROUP):
		_add_plume(chimney as Node3D, mesh, process)


func _process(_delta: float) -> void:
	var day_amount: float = _day_amount()
	var color: Color

	if _last_day_amount >= 0.0 and absf(day_amount - _last_day_amount) < COLOR_REFRESH_STEP:
		return

	_last_day_amount = day_amount
	color = smoke_color_for(day_amount)
	_material.set_shader_parameter(&"smoke_color", color)
	_material.set_shader_parameter(&"ember_color", color)


## Cor da fumaça pela luz do dia (0 noite, 1 dia).
static func smoke_color_for(day_amount: float) -> Color:
	return NIGHT_COLOR.lerp(DAY_COLOR, clampf(day_amount, 0.0, 1.0))


func _day_amount() -> float:
	if day_night == null:
		return 1.0

	return DayNightCycle.day_amount_for(SkyClock.sun_direction(day_night.time_of_day()).y)


func _add_plume(chimney: Node3D, mesh: QuadMesh, process: ParticleProcessMaterial) -> void:
	var plume: GPUParticles3D = GPUParticles3D.new()

	plume.name = "Smoke"
	plume.amount = PUFFS
	plume.lifetime = PUFF_SECONDS
	plume.preprocess = PUFF_SECONDS
	plume.randomness = 0.3
	plume.process_material = process
	plume.draw_pass_1 = mesh
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.visibility_aabb = AABB(Vector3(-6.0, -1.0, -6.0), Vector3(12.0, 12.0, 12.0))
	plume.visibility_range_end = VISIBLE_METERS
	plume.visibility_range_end_margin = 20.0
	plume.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	chimney.add_child(plume)


func _puff_process() -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var growth: Curve = Curve.new()
	var growth_texture: CurveTexture = CurveTexture.new()
	var fade: Gradient = Gradient.new()
	var fade_texture: GradientTexture1D = GradientTexture1D.new()

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.08
	process.direction = Vector3.UP
	process.spread = 8.0
	process.initial_velocity_min = RISE.x
	process.initial_velocity_max = RISE.y
	process.damping_min = 0.04
	process.damping_max = 0.08
	process.gravity = WIND
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.scale_min = PUFF_SIDE.x
	process.scale_max = PUFF_SIDE.y
	growth.max_value = GROWTH
	growth.add_point(Vector2(0.0, 1.0))
	growth.add_point(Vector2(1.0, GROWTH))
	growth_texture.curve = growth
	process.scale_curve = growth_texture
	# Nasce rápido, fica e some devagar no alto.
	fade.offsets = PackedFloat32Array([0.0, 0.08, 0.5, 1.0])
	fade.colors = PackedColorArray(
		[Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0)]
	)
	fade_texture.gradient = fade
	process.color_ramp = fade_texture

	return process


func _puff_mesh() -> QuadMesh:
	var mesh: QuadMesh = QuadMesh.new()
	var noise: FastNoiseLite = FastNoiseLite.new()
	var noise_texture: NoiseTexture2D = NoiseTexture2D.new()

	noise.frequency = 0.012
	noise.fractal_octaves = 4
	noise_texture.width = 256
	noise_texture.height = 256
	noise_texture.seamless = true
	noise_texture.noise = noise
	_material.shader = SMOKE_SHADER
	_material.set_shader_parameter(&"noise_texture", noise_texture)
	_material.set_shader_parameter(&"density", 0.9)
	_material.set_shader_parameter(&"top_light", 0.35)
	mesh.material = _material

	return mesh
