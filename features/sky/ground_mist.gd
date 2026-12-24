class_name GroundMist
extends MultiMeshInstance3D
## Névoa rente ao chão de um lugar: novelos largos e baixos que andam devagar com o vento. Nasce
## antes do sol e some quando ele passa por cima do lugar. Só existe (e só pesa) perto da hora dela.

const SHADER: Shader = preload("res://art/shaders/ground_mist.gdshader")
const NOISE_SIZE: int = 128
const NOISE_FREQUENCY: float = 0.02
const SEEN: float = 620.0
const SEEN_FADE: float = 120.0
## Cor da névoa na noite fechada e na manhã.
const NIGHT_COLOR: Color = Color(0.05, 0.065, 0.1)
const DAWN_COLOR: Color = Color(0.93, 0.8, 0.7)
const DAY_COLOR: Color = Color(0.86, 0.9, 0.94)
const SEED: int = 4117
## Quanto um novelo varia de tamanho.
const SIZES: Vector2 = Vector2(0.75, 1.35)

## Hora do dia em que a névoa começa, fica cheia, começa a sumir e acaba (0 = nascer do sol). O
## começo é negativo: ela vem da madrugada.
var hours: Vector4 = Vector4(-0.1, -0.03, 0.06, 0.12)

var _day_night: DayNightCycle
var _look: ShaderMaterial = ShaderMaterial.new()


## spots: o pé de cada novelo, no espaço do dono. size: largura e altura de um novelo.
func _init(
	spots: PackedVector3Array, size: Vector2, density: float, day_night: DayNightCycle
) -> void:
	var quad: QuadMesh = QuadMesh.new()
	var noise: NoiseTexture2D = NoiseTexture2D.new()
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()

	name = "GroundMist"
	_day_night = day_night
	dice.seed = SEED
	noise.width = NOISE_SIZE
	noise.height = NOISE_SIZE
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	(noise.noise as FastNoiseLite).frequency = NOISE_FREQUENCY
	_look.shader = SHADER
	_look.set_shader_parameter(&"noise_texture", noise)
	_look.set_shader_parameter(&"density", density)
	quad.size = size
	quad.material = _look
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = spots.size()

	for index in spots.size():
		var grown: float = dice.randf_range(SIZES.x, SIZES.y)

		multimesh.set_instance_transform(
			index,
			Transform3D(
				Basis.from_scale(Vector3.ONE * grown),
				spots[index] + Vector3.UP * size.y * grown * 0.36
			)
		)
		multimesh.set_instance_custom_data(index, Color(dice.randf(), dice.randf(), 0.0))

	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = size.x
	visibility_range_end = SEEN
	visibility_range_end_margin = SEEN_FADE
	visible = false


func _process(_delta: float) -> void:
	refresh()


## Acerta a névoa com a hora de agora.
func refresh() -> void:
	var day_time: float = _day_night.time_of_day()
	var amount: float = amount_at(day_time)

	visible = amount > 0.01

	if visible:
		var sun: float = SkyClock.sun_direction(day_time).y
		var color: Color = NIGHT_COLOR.lerp(DAY_COLOR, DayNightCycle.day_amount_for(sun))

		color = color.lerp(
			DAWN_COLOR, 0.7 * DayNightCycle.twilight_amount_for(sun) * float(sun > 0.0)
		)
		_look.set_shader_parameter(&"mist_color", color)
		_look.set_shader_parameter(&"amount", amount)


## Quanto de névoa há a uma hora do dia, de 0 a 1.
func amount_at(day_time: float) -> float:
	var hour: float = day_time - 1.0 if day_time > 0.5 else day_time

	return smoothstep(hours.x, hours.y, hour) * (1.0 - smoothstep(hours.z, hours.w, hour))
