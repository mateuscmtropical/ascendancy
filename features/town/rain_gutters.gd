class_name RainGutters
extends Node3D
## As sarjetas da ladeira de Glasshaven: com chuva a água desce dos dois lados da rua, do largo ao
## portão, engrossa enquanto chove e seca devagar depois (docs/review/andar1_completo.md, §9.1). O
## caminho é o da rua (tools_src/haven_plan.py, LINE), do alto para baixo, nos eixos da cidade.
## Tempos e medidas: números do Claude.

const SIDES: Array[Array] = [
	[
		Vector3(0.47, 14.00, -71.62),
		Vector3(1.87, 14.02, -69.85),
		Vector3(3.22, 13.98, -68.38),
		Vector3(4.77, 13.87, -66.87),
		Vector3(6.36, 13.73, -65.44),
		Vector3(7.97, 13.57, -64.12),
		Vector3(9.62, 13.37, -63.00),
		Vector3(11.40, 13.12, -62.01),
		Vector3(13.30, 12.85, -61.14),
		Vector3(15.29, 12.55, -60.34),
		Vector3(17.35, 12.27, -59.58),
		Vector3(19.25, 12.00, -58.99),
		Vector3(21.31, 11.74, -58.55),
		Vector3(23.55, 11.48, -58.13),
		Vector3(25.93, 11.21, -57.57),
		Vector3(28.44, 10.91, -56.65),
		Vector3(30.69, 10.58, -55.33),
		Vector3(32.70, 10.26, -53.86),
		Vector3(34.59, 9.92, -52.14),
		Vector3(36.30, 9.54, -50.03),
		Vector3(37.58, 9.12, -47.29),
		Vector3(37.98, 8.67, -44.43),
		Vector3(37.79, 8.24, -41.75),
		Vector3(37.20, 7.81, -39.20),
		Vector3(36.21, 7.37, -36.72),
		Vector3(34.69, 6.93, -34.39),
		Vector3(32.93, 6.52, -32.50),
		Vector3(31.08, 6.13, -30.89),
		Vector3(29.20, 5.75, -29.45),
		Vector3(27.16, 5.36, -28.05),
		Vector3(24.99, 4.99, -26.88),
		Vector3(22.86, 4.63, -25.89),
		Vector3(20.80, 4.28, -24.99),
		Vector3(18.86, 3.93, -24.08),
		Vector3(16.85, 3.57, -23.06),
		Vector3(14.80, 3.22, -22.08),
		Vector3(12.87, 2.87, -21.12),
		Vector3(11.11, 2.52, -20.11),
		Vector3(9.57, 2.18, -18.99),
		Vector3(8.05, 1.86, -17.60),
		Vector3(6.65, 1.55, -16.11),
		Vector3(5.38, 1.25, -14.52),
		Vector3(4.31, 0.96, -12.88),
		Vector3(3.54, 0.68, -11.25),
		Vector3(3.06, 0.42, -9.46),
		Vector3(2.78, 0.19, -7.46),
		Vector3(2.58, 0.03, -5.26),
		Vector3(2.46, -0.05, -3.19),
		Vector3(2.48, -0.04, -1.06),
		Vector3(2.54, -0.00, 1.21),
		Vector3(2.55, 0.00, 3.50),
		Vector3(2.55, 0.00, 5.75),
	],
	[
		Vector3(-3.47, 14.00, -68.38),
		Vector3(-2.08, 14.02, -66.63),
		Vector3(-0.39, 13.98, -64.78),
		Vector3(1.27, 13.87, -63.16),
		Vector3(3.02, 13.73, -61.57),
		Vector3(4.90, 13.57, -60.06),
		Vector3(6.96, 13.37, -58.64),
		Vector3(9.12, 13.12, -57.45),
		Vector3(11.30, 12.85, -56.45),
		Vector3(13.48, 12.55, -55.57),
		Vector3(15.63, 12.27, -54.78),
		Vector3(18.02, 12.00, -54.04),
		Vector3(20.36, 11.74, -53.54),
		Vector3(22.54, 11.48, -53.13),
		Vector3(24.54, 11.21, -52.66),
		Vector3(26.25, 10.91, -52.04),
		Vector3(27.87, 10.58, -51.08),
		Vector3(29.49, 10.26, -49.90),
		Vector3(30.92, 9.92, -48.60),
		Vector3(32.04, 9.54, -47.22),
		Vector3(32.67, 9.12, -45.91),
		Vector3(32.88, 8.67, -44.33),
		Vector3(32.75, 8.24, -42.53),
		Vector3(32.32, 7.81, -40.71),
		Vector3(31.66, 7.37, -39.01),
		Vector3(30.72, 6.93, -37.59),
		Vector3(29.42, 6.52, -36.19),
		Vector3(27.88, 6.13, -34.86),
		Vector3(26.18, 5.75, -33.56),
		Vector3(24.52, 5.36, -32.42),
		Vector3(22.74, 4.99, -31.45),
		Vector3(20.79, 4.63, -30.55),
		Vector3(18.73, 4.28, -29.65),
		Vector3(16.60, 3.93, -28.66),
		Vector3(14.60, 3.57, -27.64),
		Vector3(12.60, 3.22, -26.68),
		Vector3(10.50, 2.87, -25.64),
		Vector3(8.36, 2.52, -24.41),
		Vector3(6.28, 2.18, -22.88),
		Vector3(4.47, 1.86, -21.23),
		Vector3(2.80, 1.55, -19.46),
		Vector3(1.26, 1.25, -17.53),
		Vector3(-0.12, 0.96, -15.41),
		Vector3(-1.26, 0.68, -12.98),
		Vector3(-1.95, 0.42, -10.43),
		Vector3(-2.29, 0.19, -7.98),
		Vector3(-2.50, 0.03, -5.70),
		Vector3(-2.64, -0.05, -3.29),
		Vector3(-2.62, -0.04, -0.92),
		Vector3(-2.56, -0.00, 1.30),
		Vector3(-2.55, 0.00, 3.50),
		Vector3(-2.55, 0.00, 5.75),
	],
]
const HALF: float = 0.19
const LIFT: float = 0.022
## Segundos de chuva forte até encher, e de céu limpo até secar.
const FILLS: float = 25.0
const DRIES: float = 110.0
const SHOWS: float = 0.03
const SPEED: float = 2.9
const SEEN_TO: float = 130.0
const SOUND: AudioStream = preload("res://art/audio/ambience/stream_loop.wav")
const SOUND_DB: Vector2 = Vector2(-38.0, -13.0)

## Quanto corre agora (0 seca, 1 cheia).
var fullness: float = 0.0
var storm: Storm

var _paint: ShaderMaterial = ArchesWater.new_paint(1.0e6)
var _voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()


func _init() -> void:
	name = "RainGutters"
	visible = false
	_paint.set_shader_parameter(&"calm_speed", SPEED)

	for side in SIDES:
		var ribbon: WaterRibbon = WaterRibbon.new()
		var metres: float = 0.0
		var stream: MeshInstance3D = MeshInstance3D.new()

		ribbon.half = HALF

		for index in side.size():
			var here: Vector3 = side[index]
			var way: Vector3 = side[mini(index + 1, side.size() - 1)] - side[maxi(index - 1, 0)]

			metres += 0.0 if index == 0 else here.distance_to(side[index - 1])
			ribbon.lay(
				here + Vector3.UP * LIFT,
				way.cross(Vector3.UP).normalized(),
				way.normalized(),
				metres
			)

		stream.mesh = ribbon.mesh()
		stream.material_override = _paint
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stream.visibility_range_end = SEEN_TO
		add_child(stream)

	_voice.stream = SOUND
	_voice.unit_size = 9.0
	_voice.max_distance = 60.0
	_voice.position = SIDES[0][SIDES[0].size() >> 1]
	_voice.bus = &"Ambient" if AudioServer.get_bus_index(&"Ambient") >= 0 else &"Master"
	add_child(_voice)


func _process(delta: float) -> void:
	run(0.0 if storm == null else Storm.rain_share(storm.amount), delta)


## rain: quanto chove agora (0 a 1).
func run(rain: float, delta: float) -> void:
	var before: float = fullness

	fullness = move_toward(fullness, rain, delta / (FILLS if rain > fullness else DRIES))

	if fullness == before:
		return

	visible = fullness > SHOWS
	_paint.set_shader_parameter(&"amount", fullness)
	_voice.volume_db = lerpf(SOUND_DB.x, SOUND_DB.y, fullness)

	if is_inside_tree() and _voice.playing != visible:
		_voice.playing = visible
