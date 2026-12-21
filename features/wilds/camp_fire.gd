class_name WildsCampFire
extends Node3D
## A fogueira de cozinhar do acampamento (modelo fire_pit): labareda, fumaça e faísca do FireLook
## e a luz quente que treme. Some de longe junto com o modelo dela.

## Lado da "célula" do FireLook: o tamanho da brasa.
const LOOK_CELL: float = 0.6
const FLAME_AMOUNT: int = 14
const SMOKE_AMOUNT: int = 8
const SPARK_AMOUNT: int = 10
## Altura da brasa, e quanto a labareda do FireLook (feita para o incêndio) encolhe aqui.
const EMBER_HEIGHT: float = 0.3
const FIRE_SCALE: float = 0.62
const VISIBLE_RANGE: float = 160.0
const LIGHT_HEIGHT: float = 1.4
const LIGHT_ENERGY: float = 2.2
const LIGHT_RANGE: float = 11.0
## Quanto a luz treme (fração) e as duas velocidades (rad/s) que se somam no tremor.
const FLICKER: float = 0.16
const FLICKER_SPEEDS: Vector2 = Vector2(7.3, 12.9)

var _light: OmniLight3D = OmniLight3D.new()
var _seconds: float = 0.0


func _ready() -> void:
	var look: FireLook = FireLook.for_cell_size(LOOK_CELL)
	var fire: Node3D = Node3D.new()

	fire.position.y = EMBER_HEIGHT
	fire.scale = Vector3.ONE * FIRE_SCALE
	add_child(fire)
	fire.add_child(_particles(look.flame_process, look.flame_mesh, FLAME_AMOUNT, 0.9))
	fire.add_child(_particles(look.smoke_process, look.smoke_mesh, SMOKE_AMOUNT, 3.2))
	fire.add_child(_particles(look.spark_process, look.spark_mesh, SPARK_AMOUNT, 1.8))
	_light.light_color = FireGrid.LIGHT_COLOR
	_light.light_energy = LIGHT_ENERGY
	_light.omni_range = LIGHT_RANGE
	_light.position.y = LIGHT_HEIGHT
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_RANGE * 5.0
	_light.distance_fade_length = LIGHT_RANGE
	add_child(_light)


func _process(delta: float) -> void:
	var wave: float

	_seconds += delta
	wave = sin(_seconds * FLICKER_SPEEDS.x) + sin(_seconds * FLICKER_SPEEDS.y)
	_light.light_energy = LIGHT_ENERGY * (1.0 + FLICKER * 0.5 * wave)


static func _particles(
	process: ParticleProcessMaterial, mesh: QuadMesh, amount: int, lifetime: float
) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()

	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.amount = amount
	particles.lifetime = lifetime
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_range_end = VISIBLE_RANGE

	return particles
