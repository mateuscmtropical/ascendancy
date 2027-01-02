class_name AirMotes
extends Node3D
## O ar em volta da câmera: de dia, pólen e sementes de dente-de-leão boiando devagar com o
## vento; de noite, vaga-lumes piscando rente ao chão. Uma caixa de partículas segue a câmera
## ativa e as partículas ficam no mundo (passam por ela, não andam junto). A luz do dia
## (DayNightCycle) decide quanto de cada um aparece; no temporal a chuva leva os dois. Debaixo de
## teto não há nenhum (Shelter). Dono (02/01), na fortaleza: "por que tem vagalumes na dungeon?"

## Caixa em volta da câmera onde nascem, em metros (meia largura, meia altura, meia largura).
const POLLEN_BOX: Vector3 = Vector3(22.0, 6.0, 22.0)
const FIREFLY_BOX: Vector3 = Vector3(18.0, 1.4, 18.0)
const POLLEN_COUNT: int = 200
const FIREFLY_COUNT: int = 160
const POLLEN_SECONDS: float = 12.0
const FIREFLY_SECONDS: float = 7.0
const POLLEN_SIDE: Vector2 = Vector2(0.025, 0.055)
const FIREFLY_SIDE: Vector2 = Vector2(0.12, 0.2)
## Ponto que passa rente à lente some antes de virar um borrão (metros da câmera).
const NEAR_FADE: Vector2 = Vector2(2.5, 7.0)
## Vento que leva o pólen (metros por segundo), na direção do vento do capim.
const WIND: Vector3 = Vector3(0.5, 0.06, 0.25)
const POLLEN_COLOR: Color = Color(1.0, 0.96, 0.82, 0.85)
const FIREFLY_COLOR: Color = Color(0.85, 1.0, 0.35)
const FIREFLY_GLOW: float = 8.0
## Vaga-lume voa um pouco acima do chão, não no meio dele.
const FIREFLY_LIFT: float = 1.2
## Tempo fechado a partir do qual nada boia no ar.
const STORM_LIMIT: float = 0.3
## Menos que isto é nenhum: o emissor some, com o que ainda estava no ar.
const NONE: float = 0.01
## De quanto em quanto tempo procura um teto, e em quanto tempo eles se apagam debaixo dele.
const ROOF_CHECK_SECONDS: float = 0.2
const ROOF_FADE_SECONDS: float = 0.6

@export var day_night: DayNightCycle

var _pollen: GPUParticles3D = GPUParticles3D.new()
var _fireflies: GPUParticles3D = GPUParticles3D.new()
var _roof_wait: float = 0.0
var _is_under_roof: bool = false
## 1 a céu aberto, 0 dentro de casa.
var _openness: float = 1.0


func _ready() -> void:
	_setup(_pollen, _pollen_process(), _mote_mesh(POLLEN_COLOR, 0.0), POLLEN_COUNT, POLLEN_SECONDS)
	_setup(
		_fireflies,
		_firefly_process(),
		_mote_mesh(FIREFLY_COLOR, FIREFLY_GLOW),
		FIREFLY_COUNT,
		FIREFLY_SECONDS
	)
	_fireflies.position.y = FIREFLY_LIFT
	# Já com a hora certa: os vaga-lumes nasciam todos no começo e, de dia, ficavam 7 s como clarões
	# brancos no ar.
	_process(0.0)


func _process(delta: float) -> void:
	var day_amount: float = 1.0
	var was_indoors: bool = _openness <= 0.0
	var camera: Camera3D = get_viewport().get_camera_3d()

	if camera != null:
		global_position = camera.global_position
		_shelter(camera, delta)

	if day_night != null:
		day_amount = DayNightCycle.day_amount_for(SkyClock.sun_direction(day_night.time_of_day()).y)
		visible = day_night.storm_amount < STORM_LIMIT

	_pollen.amount_ratio = day_amount
	_fireflies.amount_ratio = 1.0 - day_amount
	_pollen.visible = day_amount > NONE and _openness > 0.0
	_fireflies.visible = 1.0 - day_amount > NONE and _openness > 0.0

	for emitter: GPUParticles3D in [_pollen, _fireflies]:
		emitter.transparency = 1.0 - _openness

		# Os de antes ficaram onde ele entrou; lá fora o ar já tem os seus.
		if was_indoors and emitter.visible:
			emitter.restart()


## Quem atravessa para um lugar fechado (fortaleza, cripta) já não vê nenhum; sob um teto comum,
## onde a porta ainda mostra o lado de fora, eles se apagam aos poucos.
func _shelter(camera: Camera3D, delta: float) -> void:
	_roof_wait -= delta

	if Shelter.is_enclosed(camera):
		_openness = 0.0
		_roof_wait = 0.0

		return

	if _roof_wait <= 0.0:
		_roof_wait = ROOF_CHECK_SECONDS
		_is_under_roof = Shelter.has_roof_over(camera)

	_openness = move_toward(_openness, float(not _is_under_roof), delta / ROOF_FADE_SECONDS)


func _setup(
	emitter: GPUParticles3D,
	process: ParticleProcessMaterial,
	mesh: QuadMesh,
	count: int,
	seconds: float
) -> void:
	emitter.amount = count
	emitter.lifetime = seconds
	emitter.preprocess = seconds
	emitter.process_material = process
	emitter.draw_pass_1 = mesh
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.visibility_aabb = AABB(-POLLEN_BOX * 1.5, POLLEN_BOX * 3.0)
	add_child(emitter)


func _pollen_process() -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = _box_process(POLLEN_BOX, POLLEN_SIDE)

	process.gravity = WIND
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 0.6
	process.turbulence_noise_scale = 4.0
	process.turbulence_influence_min = 0.05
	process.turbulence_influence_max = 0.15

	return process


func _firefly_process() -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = _box_process(FIREFLY_BOX, FIREFLY_SIDE)
	var blink: Gradient = Gradient.new()
	var blink_texture: GradientTexture1D = GradientTexture1D.new()

	# Acende, apaga e acende de novo na vida dele, cada um no seu tempo.
	blink.offsets = PackedFloat32Array([0.0, 0.2, 0.35, 0.55, 0.7, 1.0])
	blink.colors = PackedColorArray(
		[
			Color(1, 1, 1, 0),
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 0.1),
			Color(1, 1, 1, 0),
			Color(1, 1, 1, 1),
			Color(1, 1, 1, 0),
		]
	)
	blink_texture.gradient = blink
	process.color_ramp = blink_texture
	process.gravity = Vector3.ZERO
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 1.2
	process.turbulence_noise_scale = 2.0
	process.turbulence_influence_min = 0.1
	process.turbulence_influence_max = 0.3

	return process


func _box_process(box: Vector3, side: Vector2) -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = box
	process.direction = Vector3.UP
	process.spread = 180.0
	process.initial_velocity_min = 0.05
	process.initial_velocity_max = 0.25
	process.scale_min = side.x
	process.scale_max = side.y

	return process


## Quad de lado 1 virado para a câmera, redondo e macio (o ponto some na borda).
func _mote_mesh(color: Color, glow: float) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	var dot: GradientTexture2D = GradientTexture2D.new()
	var falloff: Gradient = Gradient.new()

	# Miolo cheio e borda curta: um ponto nítido, não um borrão.
	falloff.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	falloff.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	dot.gradient = falloff
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	material.albedo_texture = dot
	material.albedo_color = color
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	material.distance_fade_min_distance = NEAR_FADE.x
	material.distance_fade_max_distance = NEAR_FADE.y
	material.emission_enabled = glow > 0.0
	material.emission = color
	material.emission_energy_multiplier = glow
	quad.material = material

	return quad
