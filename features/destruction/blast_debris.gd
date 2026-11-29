class_name BlastDebris
extends Node3D
## Pedras que a explosão arremessa: pedaços escuros, ainda em brasa por dentro, voam em arco para
## fora da bola de fogo girando e somem ao cair. Só visual, medido pelo raio da bola de fogo
## (MushroomCloud): quem chama dá o raio e o ritmo.

const CHUNKS: int = 90
## Lado dos pedaços e velocidade de saída, em raios da bola de fogo (por segundo).
const CHUNK_SIDE: Vector2 = Vector2(0.04, 0.11)
const LAUNCH_SPEED: Vector2 = Vector2(0.5, 0.9)
## A gravidade também vem em raios: o arco tem a mesma forma em qualquer tamanho.
const GRAVITY_SHARE: float = 1.0
## Raio da esfera de onde os pedaços saem, em raios da bola de fogo.
const LAUNCH_SHARE: float = 0.4
const SPREAD_DEGREES: float = 60.0
const FLIGHT_SECONDS: float = 4.5
## Giro dos pedaços, em graus por segundo.
const SPIN: float = 360.0
const ROCK_COLOR: Color = Color(0.11, 0.08, 0.07)
const EMBER_COLOR: Color = Color(0.9, 0.28, 0.06)
const EMBER_ENERGY: float = 0.12
## Pedaço que passa perto da câmera some antes de tapar a tela (metros).
const NEAR_FADE: Vector2 = Vector2(6.0, 18.0)

var _rocks: GPUParticles3D = GPUParticles3D.new()
## Processo guardado da carga: mantém vivo o shader da partícula, que o play recompilava ao trocar
## o processo e soltar o último material daquele jeito (MushroomCloud._shader_keepers).
var _shader_keeper: ParticleProcessMaterial


func _ready() -> void:
	var rock: SphereMesh = SphereMesh.new()
	var stone: StandardMaterial3D = StandardMaterial3D.new()

	# Poucas faces: o pedaço sai facetado, como pedra quebrada.
	rock.radial_segments = 6
	rock.rings = 3
	stone.albedo_color = ROCK_COLOR
	stone.emission_enabled = true
	stone.emission = EMBER_COLOR
	stone.emission_energy_multiplier = EMBER_ENERGY
	stone.roughness = 1.0
	stone.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	stone.distance_fade_min_distance = NEAR_FADE.x
	stone.distance_fade_max_distance = NEAR_FADE.y
	rock.material = stone
	_rocks.amount = CHUNKS
	_rocks.one_shot = true
	_rocks.explosiveness = 0.95
	_rocks.emitting = false
	_rocks.draw_pass_1 = rock
	_rocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shader_keeper = _process_for(1.0, 1.0)
	_rocks.process_material = _shader_keeper
	add_child(_rocks)


## O mais longe do centro que um pedaço cai (arco de 45 graus, o mais longo), em metros.
static func farthest_landing(radius: float) -> float:
	return radius * (LAUNCH_SPEED.y * LAUNCH_SPEED.y / GRAVITY_SHARE + LAUNCH_SHARE)


## Arremessa os pedaços de uma bola de fogo de radius metros; pace estica o tempo todo.
func play(radius: float, pace: float) -> void:
	var reach: float = farthest_landing(radius)

	_rocks.process_material = _process_for(radius, pace)
	_rocks.lifetime = FLIGHT_SECONDS * pace
	_rocks.visibility_aabb = FlipbookPuffs.reach_box(reach, reach)
	_rocks.restart()


func _process_for(radius: float, pace: float) -> ParticleProcessMaterial:
	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()

	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = radius * LAUNCH_SHARE
	process.direction = Vector3.UP
	process.spread = SPREAD_DEGREES
	process.initial_velocity_min = radius * LAUNCH_SPEED.x / pace
	process.initial_velocity_max = radius * LAUNCH_SPEED.y / pace
	process.gravity = Vector3.DOWN * radius * GRAVITY_SHARE / (pace * pace)
	process.scale_min = radius * CHUNK_SIDE.x
	process.scale_max = radius * CHUNK_SIDE.y
	# Cheio a vida toda, encolhe só no fim: o pedaço some ao cair, sem atravessar o chão à vista.
	process.scale_curve = FlipbookPuffs.ramp(1.0, 1.0)
	process.scale_curve.curve.add_point(Vector2(0.85, 1.0))
	process.scale_curve.curve.set_point_value(2, 0.0)
	process.angular_velocity_min = -SPIN
	process.angular_velocity_max = SPIN
	process.particle_flag_rotate_y = true
	process.angle_min = -180.0
	process.angle_max = 180.0

	return process
