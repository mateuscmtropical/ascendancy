class_name AtmosphereGrade
extends RefCounted
## Cor do ar pela hora do dia, que o DayNightCycle aplica (guarda o ar de céu limpo da cena, lido
## na criação, e as contas são puras): cor do sol pela altura,
## bruma mais grossa e virada para o sol na hora dourada, e a cor que a noite perde. Não acrescenta
## passe nem luz: são os mesmos campos do Environment e da luz direcional, com outros valores.
##
## Referências: o entardecer de Zelda BotW/TotK e de Genshin Impact (sol âmbar, bruma quente do
## lado sem sol e clarão quente em volta do sol, vales em camadas) e a noite de Elden Ring (menos
## cor, o mesmo claro). Todos os números daqui: número do Claude, dono não escolheu.

## Seno da altura do sol em cada nó da tabela, do horizonte para cima, e a cor do sol em cada um
## (tabela medida da skill lighting-atmosphere puxada para a paleta: âmbar, nunca vermelho puro).
## Do último nó para cima vale a cor do meio-dia, igual à de antes.
const SUN_HEIGHTS: PackedFloat32Array = [0.02, 0.105, 0.26, 0.4]
const SUN_COLORS: PackedColorArray = [
	Color(1.0, 0.46, 0.2),
	Color(1.0, 0.58, 0.3),
	Color(1.0, 0.79, 0.56),
	Color(1.0, 0.902, 0.769),
]
## Bruma do nascer e do pôr do sol: pêssego quente, só puxada (a rosa-malva de 0,7 cobria a cena de
## lilás e tirava o verde da grama no print do PC, 16/12).
const TWILIGHT_FOG: Color = Color(1.0, 0.72, 0.5)
const TWILIGHT_FOG_SHARE: float = 0.55
## Na hora dourada a bruma engrossa um pouco (os morros ao longe se separam em camadas) e espalha
## mais a luz do sol (clarão quente em volta dele); 1,6 e 0,5 velavam a vila vista de fora.
const TWILIGHT_HAZE_DENSITY: float = 1.25
const TWILIGHT_SUN_SCATTER: float = 0.35
## De noite o olho perde cor: fração da saturação do dia que sobra na noite fechada.
const NIGHT_SATURATION_SHARE: float = 0.8

var _clear_fog_density: float
var _clear_sun_scatter: float
var _day_saturation: float


func _init(clear_air: Environment) -> void:
	_clear_fog_density = clear_air.fog_density
	_clear_sun_scatter = clear_air.fog_sun_scatter
	_day_saturation = clear_air.adjustment_saturation


## Densidade e espalhamento da bruma agora; weather_density é quantas vezes o tempo a engrossa.
func thicken_haze(environment: Environment, twilight_amount: float, weather_density: float) -> void:
	environment.fog_density = (
		_clear_fog_density * haze_density_scale_for(twilight_amount) * weather_density
	)
	environment.fog_sun_scatter = sun_scatter_for(_clear_sun_scatter, twilight_amount)


func drain_night_color(environment: Environment, day_amount: float) -> void:
	environment.adjustment_saturation = saturation_for(_day_saturation, day_amount)


static func sun_color_for(sun_height: float) -> Color:
	var last: int = SUN_HEIGHTS.size() - 1
	var upper: int = 1
	var share: float

	if sun_height <= SUN_HEIGHTS[0]:
		return SUN_COLORS[0]

	if sun_height >= SUN_HEIGHTS[last]:
		return SUN_COLORS[last]

	while SUN_HEIGHTS[upper] < sun_height:
		upper += 1

	share = inverse_lerp(SUN_HEIGHTS[upper - 1], SUN_HEIGHTS[upper], sun_height)

	return SUN_COLORS[upper - 1].lerp(SUN_COLORS[upper], share)


static func fog_color_for(clear_fog: Color, twilight_amount: float) -> Color:
	return clear_fog.lerp(TWILIGHT_FOG, twilight_amount * TWILIGHT_FOG_SHARE)


static func haze_density_scale_for(twilight_amount: float) -> float:
	return lerpf(1.0, TWILIGHT_HAZE_DENSITY, twilight_amount)


static func sun_scatter_for(clear_scatter: float, twilight_amount: float) -> float:
	return lerpf(clear_scatter, maxf(clear_scatter, TWILIGHT_SUN_SCATTER), twilight_amount)


static func saturation_for(day_saturation: float, day_amount: float) -> float:
	return day_saturation * lerpf(NIGHT_SATURATION_SHARE, 1.0, day_amount)
