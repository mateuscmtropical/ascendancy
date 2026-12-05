class_name WaterSplashes
extends Node3D
## Respingo, coluna d'água e vapor das batidas (cosmético, só no cliente). Um número FIXO de
## emissores de uma rajada só, reaproveitados em fila (o mais velho é refeito): quantas batidas
## houver, o custo tem teto. O som sai pelo mesmo caminho dos outros golpes (Destruction).

## Do tamanho da batida: gotas soltas, respingo, mergulho e coluna d'água.
enum Size { DROPLETS, SPLASH, PLUNGE, COLUMN }

const DROP_POOL_SIZE: int = 8
const MIST_POOL_SIZE: int = 2
const DROP_AMOUNT: int = 220
## Força mínima de cada tamanho (de WaterHits).
const MIN_STRENGTH_BY_SIZE: Dictionary[Size, float] = {
	Size.DROPLETS: 0.0,
	Size.SPLASH: 0.9,
	Size.PLUNGE: 2.0,
	Size.COLUMN: 3.4,
}
## Como cada tamanho joga as gotas: velocidade de saída (min, max), abertura (graus), raio de
## cada gota (m), fração das gotas usada e vida (s).
const LOOK_BY_SIZE: Dictionary[Size, Dictionary] = {
	Size.DROPLETS:
	{"speed": Vector2(1.2, 2.6), "spread": 55.0, "radius": 0.025, "share": 0.12, "life": 0.7},
	Size.SPLASH:
	{"speed": Vector2(2.4, 4.8), "spread": 40.0, "radius": 0.04, "share": 0.38, "life": 1.0},
	Size.PLUNGE:
	{"speed": Vector2(4.0, 8.5), "spread": 28.0, "radius": 0.06, "share": 0.75, "life": 1.5},
	Size.COLUMN:
	{"speed": Vector2(10.0, 24.0), "spread": 12.0, "radius": 0.16, "share": 1.0, "life": 2.6},
}
## Som de cada tamanho (os menores não fazem barulho: passo no raso).
const SPLASH_SOUND: AudioStream = preload("res://art/audio/water/water_splash.tres")
const PLUNGE_SOUND: AudioStream = preload("res://art/audio/water/water_plunge.tres")
const SOUND_BY_SIZE: Dictionary[Size, AudioStream] = {
	Size.SPLASH: SPLASH_SOUND,
	Size.PLUNGE: PLUNGE_SOUND,
	Size.COLUMN: PLUNGE_SOUND,
}
## Energia de som (Destruction.play_sound_at) de cada tamanho.
const SOUND_ENERGY_BY_SIZE: Dictionary[Size, float] = {
	Size.SPLASH: 40.0,
	Size.PLUNGE: 220.0,
	Size.COLUMN: 1500.0,
}
const BOOM_SOUND: AudioStream = preload("res://art/audio/water/muffled_boom.wav")
const SIZZLE_SOUND: AudioStream = preload("res://art/audio/water/sizzle.wav")
const DROP_MESH_RADIUS: float = 1.0
const MIST_LIFE: float = 4.5
const MIST_SIZE: float = 9.0
const COLUMN_EXTENT: Vector3 = Vector3(40.0, 60.0, 40.0)

var _drop_emitters: Array[GPUParticles3D] = []
var _mist_emitters: Array[GPUParticles3D] = []
var _processes: Dictionary[Size, ParticleProcessMaterial] = {}
var _next_drop: int = 0
var _next_mist: int = 0
var _mist_process: ParticleProcessMaterial


func _ready() -> void:
	var drop_mesh: SphereMesh = _drop_mesh()
	var mist_mesh: QuadMesh = _mist_mesh()

	for size in LOOK_BY_SIZE:
		_processes[size] = _drop_process(LOOK_BY_SIZE[size])

	_mist_process = _build_mist_process()

	for index in DROP_POOL_SIZE:
		_drop_emitters.append(_emitter(drop_mesh, DROP_AMOUNT, "Drops%d" % index))

	for index in MIST_POOL_SIZE:
		_mist_emitters.append(_emitter(mist_mesh, 24, "Mist%d" % index))


## Qual tamanho de respingo tem uma batida de força strength.
static func size_of(strength: float) -> Size:
	var found: Size = Size.DROPLETS

	for size in MIN_STRENGTH_BY_SIZE:
		if strength >= MIN_STRENGTH_BY_SIZE[size]:
			found = size

	return found


## Gotas e som de uma batida em spot (a superfície da água).
func splash(spot: Vector3, strength: float) -> void:
	var size: Size = size_of(strength)
	var look: Dictionary = LOOK_BY_SIZE[size]
	var emitter: GPUParticles3D = _drop_emitters[_next_drop]

	_next_drop = (_next_drop + 1) % DROP_POOL_SIZE
	emitter.process_material = _processes[size]
	emitter.lifetime = look["life"]
	emitter.amount_ratio = look["share"]
	emitter.global_position = spot
	emitter.restart()

	if SOUND_BY_SIZE.has(size):
		Destruction.play_sound_at(SOUND_BY_SIZE[size], spot, SOUND_ENERGY_BY_SIZE[size], self)


## O que a explosão faz além do anel: vapor, o estrondo abafado e, na coluna, o chiado do fogo
## apagando.
func blast_effects(spot: Vector3, with_column: bool, energy: float) -> void:
	var mist: GPUParticles3D = _mist_emitters[_next_mist]

	_next_mist = (_next_mist + 1) % MIST_POOL_SIZE
	mist.global_position = spot
	mist.restart()
	Destruction.play_sound_at(BOOM_SOUND, spot, energy, self)

	if with_column:
		Destruction.play_sound_at(SIZZLE_SOUND, spot, energy * 0.5, self)


func _emitter(mesh: Mesh, amount: int, emitter_name: String) -> GPUParticles3D:
	var emitter: GPUParticles3D = GPUParticles3D.new()

	emitter.name = emitter_name
	emitter.amount = amount
	emitter.one_shot = true
	emitter.lifetime = MIST_LIFE
	emitter.emitting = false
	emitter.explosiveness = 0.95
	emitter.local_coords = false
	emitter.draw_pass_1 = mesh
	emitter.visibility_aabb = AABB(-COLUMN_EXTENT / 2.0, COLUMN_EXTENT)
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emitter)

	return emitter


func _drop_process(look: Dictionary) -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var shrink: Curve = Curve.new()
	var shrink_texture: CurveTexture = CurveTexture.new()
	var speed: Vector2 = look["speed"]

	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	shrink_texture.curve = shrink
	process.direction = Vector3.UP
	process.spread = look["spread"]
	process.initial_velocity_min = speed.x
	process.initial_velocity_max = speed.y
	process.gravity = Vector3(0.0, -9.8, 0.0)
	process.scale_min = look["radius"] * 0.6
	process.scale_max = look["radius"] * 1.4
	process.scale_curve = shrink_texture
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.25 + look["radius"] * 6.0

	return process


func _build_mist_process() -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	var fade: Gradient = Gradient.new()
	var fade_texture: GradientTexture1D = GradientTexture1D.new()

	fade.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	fade.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fade.add_point(0.2, Color(1.0, 1.0, 1.0, 0.5))
	fade_texture.gradient = fade
	process.direction = Vector3.UP
	process.spread = 70.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 2.6
	process.gravity = Vector3(0.0, 0.6, 0.0)
	process.scale_min = 0.7
	process.scale_max = 1.5
	process.color_ramp = fade_texture
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 4.0

	return process


func _drop_mesh() -> SphereMesh:
	var mesh: SphereMesh = SphereMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()

	mesh.radius = DROP_MESH_RADIUS
	mesh.height = DROP_MESH_RADIUS * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.92, 0.98, 1.0)
	mesh.material = material

	return mesh


func _mist_mesh() -> QuadMesh:
	var mesh: QuadMesh = QuadMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	var puff: GradientTexture2D = GradientTexture2D.new()
	var falloff: Gradient = Gradient.new()

	falloff.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	falloff.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	puff.gradient = falloff
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(1.0, 0.5)
	mesh.size = Vector2.ONE * MIST_SIZE
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = puff
	material.albedo_color = Color(0.95, 0.98, 1.0)
	mesh.material = material

	return mesh
