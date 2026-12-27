class_name SkyPalette
extends RefCounted
## As cores da luz por hora do dia: sol, luz ambiente e névoa. Branco quente ao meio-dia, mel com
## sombra azul-violeta e névoa lilás na hora dourada, laranja no horizonte, azul fundo à noite.
## As cores do céu e das nuvens (art/shaders/sky.gdshader) usam a mesma conta da hora dourada.

const NOON_SUN_COLOR: Color = Color(1.0, 0.902, 0.769)
const LOW_SUN_COLOR: Color = Color(1.0, 0.6, 0.36)
const GOLDEN_SUN_COLOR: Color = Color(1.0, 0.84, 0.58)
## Na hora dourada o sol bate mais forte e a sombra fecha: é o que separa o chão de perto em claro e
## escuro. Quantas vezes a luz do sol (x) e a ambiente (y).
const GOLDEN_CONTRAST: Vector2 = Vector2(1.38, 0.76)
## Altura do sol (seno) em que a hora dourada começa e em que é inteira.
const GOLDEN_SUN_HEIGHT: Vector2 = Vector2(0.44, 0.16)
const GOLDEN_AMBIENT: Color = Color(0.51, 0.59, 0.9)
## A radiância do céu é quente junto ao sol, mas a sombra deve continuar fria. Limite a sua
## contribuição na hora dourada; o restante é GOLDEN_AMBIENT, que também dá luz às dobras.
const GOLDEN_SKY_CONTRIBUTION: float = 0.44
const GOLDEN_FOG: Color = Color(0.64, 0.57, 0.78)
## A bruma engrossa no fundo do vale, sem tirar contraste da cidade e do terreno de perto.
const GOLDEN_AIR: float = 0.56
## De dia também um pouco: o vale lê inteiro e só a serra do fundo azula.
const DAY_AIR: float = 0.78
const DAY_AMBIENT: Color = Color(0.6, 0.76, 0.98)
const TWILIGHT_AMBIENT: Color = Color(0.85, 0.62, 0.55)
const NIGHT_AMBIENT: Color = Color(0.22, 0.28, 0.46)
const DAY_FOG: Color = Color(0.46, 0.74, 0.95)
const TWILIGHT_FOG: Color = Color(0.93, 0.68, 0.52)
const NIGHT_FOG: Color = Color(0.05, 0.07, 0.12)
## Contraste e cor da imagem: de dia, cheios; de noite o olho vê pouca cor, e o preto não esmaga.
const DAY_GRADE: Vector2 = Vector2(1.12, 1.15)
const NIGHT_GRADE: Vector2 = Vector2(1.03, 0.84)


## 1 com o sol baixo e inteiro no céu; 0 com ele alto ou já posto.
static func golden_amount_for(sun_height: float) -> float:
	return (
		smoothstep(GOLDEN_SUN_HEIGHT.x, GOLDEN_SUN_HEIGHT.y, sun_height)
		* smoothstep(-0.14, 0.02, sun_height)
	)


static func sun_tint(sun_height: float) -> Color:
	var warm: Color = NOON_SUN_COLOR.lerp(GOLDEN_SUN_COLOR, golden_amount_for(sun_height))

	return LOW_SUN_COLOR.lerp(warm, smoothstep(0.0, 0.14, sun_height))


static func ambient_tint(sun_height: float, day_amount: float, twilight_amount: float) -> Color:
	var ambient: Color = NIGHT_AMBIENT.lerp(DAY_AMBIENT, day_amount)

	return ambient.lerp(GOLDEN_AMBIENT, golden_amount_for(sun_height)).lerp(
		TWILIGHT_AMBIENT, _low_sun(sun_height, twilight_amount) * 0.45
	)


## Quantas vezes a luz do sol (x) e a ambiente (y) com o sol a esta altura.
static func contrast(sun_height: float) -> Vector2:
	return Vector2.ONE.lerp(GOLDEN_CONTRAST, golden_amount_for(sun_height))


static func sky_share(sun_height: float, usual: float) -> float:
	return lerpf(usual, GOLDEN_SKY_CONTRIBUTION, golden_amount_for(sun_height))


static func air_share(sun_height: float, day_amount: float) -> float:
	return lerpf(lerpf(1.0, DAY_AIR, day_amount), GOLDEN_AIR, golden_amount_for(sun_height))


static func fog_tint(sun_height: float, day_amount: float, twilight_amount: float) -> Color:
	var fog: Color = NIGHT_FOG.lerp(DAY_FOG, day_amount)

	return fog.lerp(GOLDEN_FOG, golden_amount_for(sun_height)).lerp(
		TWILIGHT_FOG, _low_sun(sun_height, twilight_amount) * 0.6
	)


static func grade(environment: Environment, day_amount: float) -> void:
	var share: Vector2 = NIGHT_GRADE.lerp(DAY_GRADE, day_amount)

	environment.adjustment_contrast = share.x
	environment.adjustment_saturation = share.y


## Quanto do vermelho do nascer e do pôr do sol entra: só com o sol rente ao horizonte.
static func _low_sun(sun_height: float, twilight_amount: float) -> float:
	return twilight_amount * smoothstep(0.14, 0.0, sun_height)
