class_name BlastDebris
extends Node3D
## Pedras que a explosão arremessa: lascas pequenas em brasa (não pedregulhos tapando a bola de
## fogo), com a textura do pedregulho e a brasa mais viva onde ela é clara, voam em arco para
## fora da bola de fogo girando e somem ao cair, cada uma puxando um rastro de fumaça escura
## (sub-emissor das partículas, sem script por pedra). Só visual, medido pelo raio da bola de fogo
## (MushroomCloud): quem chama dá o raio e o ritmo.

const CHUNKS: int = 90
## Lado dos pedaços e velocidade de saída, em raios da bola de fogo (por segundo).
const CHUNK_SIDE: Vector2 = Vector2(0.015, 0.045)
const LAUNCH_SPEED: Vector2 = Vector2(0.5, 0.9)
## A gravidade também vem em raios: o arco tem a mesma forma em qualquer tamanho.
const GRAVITY_SHARE: float = 1.0
## Raio da esfera de onde os pedaços saem, em raios da bola de fogo.
const LAUNCH_SHARE: float = 0.4
const SPREAD_DEGREES: float = 60.0
const FLIGHT_SECONDS: float = 4.5
## Giro dos pedaços, em graus por segundo.
const SPIN: float = 360.0
const ROCK: Mesh = preload("res://art/vfx/debris/rock_chunk.tres")
const STONE: Texture2D = preload("res://art/wilds/T_Boulder.png")
const ROCK_COLOR: Color = Color(0.42, 0.24, 0.17)
const EMBER_COLOR: Color = Color(1.0, 0.36, 0.07)
## Multiplicada pela textura: acima disto a brasa estoura num amarelo liso e a pedra some.
const EMBER_ENERGY: float = 0.7
## Pedaço que passa perto da câmera some antes de tapar a tela (metros).
const NEAR_FADE: Vector2 = Vector2(6.0, 18.0)
## Rastro: novelos por segundo por pedra, quanto cada um vive, o lado dele em raios da bola de fogo
## (nasce e cresce até o dobro) e o teto de novelos vivos (CHUNKS * RATE * SECONDS cabe nele).
const TRAIL_RATE: float = 3.0
const TRAIL_SECONDS: float = 1.4
const TRAIL_SIDE: Vector2 = Vector2(0.025, 0.05)
const TRAIL_BUDGET: int = 400
const TRAIL_RISE_SHARE: float = 0.05
const TRAIL_COLOR: Color = Color(0.2, 0.15, 0.16, 0.55)

var _rocks: GPUParticles3D = GPUParticles3D.new()
var _trail: GPUParticles3D = GPUParticles3D.new()
var _trail_process: ParticleProcessMaterial = ParticleProcessMaterial.new()
## Processo guardado da carga: mantém vivo o shader da partícula, que o play recompilava ao trocar
## o processo e soltar o último material daquele jeito (MushroomCloud._shader_keepers).
var _shader_keeper: ParticleProcessMaterial


func _ready() -> void:
	var stone: StandardMaterial3D = StandardMaterial3D.new()

	stone.albedo_color = ROCK_COLOR
	stone.albedo_texture = STONE
	stone.emission_enabled = true
	stone.emission = EMBER_COLOR
	stone.emission_texture = STONE
	stone.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	stone.emission_energy_multiplier = EMBER_ENERGY
	stone.roughness = 1.0
	stone.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	stone.distance_fade_min_distance = NEAR_FADE.x
	stone.distance_fade_max_distance = NEAR_FADE.y
	_rocks.amount = CHUNKS
	_rocks.one_shot = true
	_rocks.explosiveness = 0.95
	_rocks.emitting = false
	_rocks.draw_pass_1 = ROCK
	_rocks.material_override = stone
	_rocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shader_keeper = _process_for(1.0, 1.0)
	_rocks.process_material = _shader_keeper
	add_child(_rocks)
	_build_trail()


## O mais longe do centro que um pedaço cai (arco de 45 graus, o mais longo), em metros.
static func farthest_landing(radius: float) -> float:
	return radius * (LAUNCH_SPEED.y * LAUNCH_SPEED.y / GRAVITY_SHARE + LAUNCH_SHARE)


## Arremessa os pedaços de uma bola de fogo de radius metros; pace estica o tempo todo.
func play(radius: float, pace: float) -> void:
	var reach: float = farthest_landing(radius)

	_configure_process(_shader_keeper, radius, pace)
	_rocks.process_material = _shader_keeper
	_rocks.lifetime = FLIGHT_SECONDS * pace
	_rocks.visibility_aabb = FlipbookPuffs.reach_box(reach, reach)
	_trail.visibility_aabb = _rocks.visibility_aabb
	_trail.lifetime = TRAIL_SECONDS * pace
	_trail_process.scale_min = radius * TRAIL_SIDE.x
	_trail_process.scale_max = radius * TRAIL_SIDE.y
	_trail_process.gravity = Vector3.UP * radius * TRAIL_RISE_SHARE / (pace * pace)
	_trail.restart()
	_rocks.restart()


func _process_for(radius: float, pace: float) -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.direction = Vector3.UP
	process.spread = SPREAD_DEGREES
	# Cheio a vida toda, encolhe só no fim: o pedaço some ao cair, sem atravessar o chão à vista.
	process.scale_curve = FlipbookPuffs.ramp(1.0, 1.0)
	process.scale_curve.curve.add_point(Vector2(0.85, 1.0))
	process.scale_curve.curve.set_point_value(2, 0.0)
	process.angular_velocity_min = -SPIN
	process.angular_velocity_max = SPIN
	process.particle_flag_rotate_y = true
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_CONSTANT
	_configure_process(process, radius, pace)

	return process


func _configure_process(process: ParticleProcessMaterial, radius: float, pace: float) -> void:
	process.emission_sphere_radius = radius * LAUNCH_SHARE
	process.initial_velocity_min = radius * LAUNCH_SPEED.x / pace
	process.initial_velocity_max = radius * LAUNCH_SPEED.y / pace
	process.gravity = Vector3.DOWN * radius * GRAVITY_SHARE / (pace * pace)
	process.scale_min = radius * CHUNK_SIDE.x
	process.scale_max = radius * CHUNK_SIDE.y
	process.sub_emitter_frequency = TRAIL_RATE / pace


## Quantos novelos de rastro ficam vivos ao mesmo tempo no pior caso.
static func trail_puffs_alive() -> int:
	return ceili(CHUNKS * TRAIL_RATE * TRAIL_SECONDS)


func _build_trail() -> void:
	var puff: QuadMesh = QuadMesh.new()
	var smoke: StandardMaterial3D = StandardMaterial3D.new()
	var soft_dot: GradientTexture2D = GradientTexture2D.new()

	soft_dot.gradient = Gradient.new()
	soft_dot.gradient.set_color(0, Color.WHITE)
	soft_dot.gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	soft_dot.fill = GradientTexture2D.FILL_RADIAL
	soft_dot.fill_from = Vector2(0.5, 0.5)
	soft_dot.fill_to = Vector2(0.5, 0.0)
	smoke.albedo_texture = soft_dot
	smoke.albedo_color = TRAIL_COLOR
	smoke.vertex_color_use_as_albedo = true
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smoke.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	smoke.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smoke.billboard_keep_scale = true
	smoke.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	smoke.distance_fade_min_distance = NEAR_FADE.x * 0.5
	smoke.distance_fade_max_distance = NEAR_FADE.x
	puff.material = smoke
	_trail_process.scale_curve = FlipbookPuffs.ramp(0.5, 1.0)
	_trail_process.color_ramp = _trail_fade()
	_trail_process.angle_min = -180.0
	_trail_process.angle_max = 180.0
	_trail_process.damping_min = 0.5
	_trail_process.damping_max = 1.0
	_trail.amount = TRAIL_BUDGET
	_trail.process_material = _trail_process
	_trail.draw_pass_1 = puff
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.local_coords = false
	# Parado até o play (restart): o cogumelo fica visível desde a carga e não o desenha à toa.
	_trail.emitting = false
	add_child(_trail)
	_rocks.sub_emitter = _rocks.get_path_to(_trail)


## Nasce rala, engrossa logo e se desfaz no fim.
func _trail_fade() -> GradientTexture1D:
	var ramp: GradientTexture1D = GradientTexture1D.new()

	ramp.gradient = Gradient.new()
	ramp.gradient.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	ramp.gradient.colors = PackedColorArray(
		[Color(1.0, 0.7, 0.5, 0.0), Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)]
	)

	return ramp
