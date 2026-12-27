class_name WorldLook
extends Resource
## A cara da imagem do mundo aberto, num lugar só: força do sol e da sombra de dia, névoa que separa
## os planos, contraste, cor e brilho. O DayNightCycle a põe no Environment da cena em que estiver
## (praça e mundo gerado), então as duas ficam iguais. Tudo aqui é número de passes que já rodam:
## mudar não custa quadro.

@export_group("Luz de dia")
@export_range(0.0, 4.0) var sun_energy: float = 1.55
## Luz do céu na sombra: maior, a sombra fica clara e colorida em vez de cinza.
@export_range(0.0, 3.0) var day_ambient_energy: float = 1.3
## Quanto dela vem do céu; o resto é SkyPalette.DAY_AMBIENT, o lavanda que tinge a sombra: a cor do
## céu sozinha, ciano, deixava verde a sombra da pedra creme.
@export_range(0.0, 1.0) var day_sky_contribution: float = 0.3
@export_range(0.2, 2.0) var day_exposure: float = 0.95

@export_group("Ar")
## Quantas vezes a névoa da cena, de dia e na hora dourada.
@export_range(0.0, 6.0) var day_air: float = 1.0
@export_range(0.0, 6.0) var golden_air: float = 0.6
@export_range(0.0, 1.0) var fog_aerial_perspective: float = 0.3
## Quanto a névoa cobre o céu: alta, ela lava o azul do alto.
@export_range(0.0, 1.0) var fog_sky_affect: float = 0.05
@export_range(0.0, 1.0) var fog_sun_scatter: float = 0.22

@export_group("Imagem")
## Contraste (x) e saturação (y).
@export var day_grade: Vector2 = Vector2(1.12, 1.16)
## Na hora dourada o sol já pinta tudo: com a cor do dia, as nuvens saíam amarelo-limão.
@export var golden_grade: Vector2 = Vector2(1.08, 0.98)
@export var night_grade: Vector2 = Vector2(1.03, 0.84)
## Curva de cor por canal: escuro puxado ao azul-violeta, claro ao creme.
@export var color_curve: Texture2D

@export_group("Brilho")
@export_range(0.0, 2.0) var glow_intensity: float = 0.42
@export_range(0.0, 1.0) var glow_bloom: float = 0.05


## O que não muda com a hora; uma vez, quando a cena abre.
func dress(environment: Environment) -> void:
	environment.fog_aerial_perspective = fog_aerial_perspective
	environment.fog_sky_affect = fog_sky_affect
	environment.fog_sun_scatter = fog_sun_scatter
	environment.glow_intensity = glow_intensity
	environment.glow_bloom = glow_bloom
	environment.adjustment_enabled = true
	environment.adjustment_color_correction = color_curve


func grade(environment: Environment, sun_height: float, day_amount: float) -> void:
	var golden: float = SkyPalette.golden_amount_for(sun_height)
	var share: Vector2 = night_grade.lerp(day_grade.lerp(golden_grade, golden), day_amount)

	environment.adjustment_contrast = share.x
	environment.adjustment_saturation = share.y


## Quantas vezes a névoa da cena com o sol a esta altura (de noite, uma).
func air_share(sun_height: float, day_amount: float) -> float:
	var day: float = lerpf(1.0, day_air, day_amount)

	return lerpf(day, golden_air, SkyPalette.golden_amount_for(sun_height))
