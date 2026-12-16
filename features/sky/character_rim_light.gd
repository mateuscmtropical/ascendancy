class_name CharacterRimLight
extends DirectionalLight3D
## Luz de recorte dos personagens: uma luz direcional fria, sem sombra, vinda do lado oposto ao
## sol (ou à lua) e só nas malhas da camada do corpo (CharacterModel.BODY_LAYER). O lado sem sol
## do herói e dos moradores ganha um azul-claro em vez de sombra chapada e a silhueta se solta do
## fundo; o cenário não muda (a máscara da luz o deixa de fora).
##
## Referências: a luz de borda dos personagens de Genshin Impact e de Hi-Fi Rush e a silhueta
## legível à noite de Elden Ring; a cor é a da style-bible (#BFE6FF, oposta ao sol).
## Custo: uma luz direcional sem sombra a mais, que fora dos personagens é só um teste de máscara
## por pixel. Falta medir no PC do dono.

const RIM_COLOR: Color = Color(0.749, 0.902, 1.0)
## Fração da força do sol (ou da lua) agora. Número do Claude, dono não escolheu.
const ENERGY_SHARE: float = 0.35
## Altura de onde ela vem, acima do horizonte. Número do Claude, dono não escolheu.
const ELEVATION_DEGREES: float = 25.0

## A luz do sol e da lua da cena (a mesma, girada pelo DayNightCycle).
var sun: DirectionalLight3D


func _ready() -> void:
	light_color = RIM_COLOR
	light_specular = 0.0
	light_cull_mask = CharacterModel.BODY_LAYER
	shadow_enabled = false
	sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_follow_sun()


func _process(_delta: float) -> void:
	_follow_sun()


## Direção que aponta para a luz de recorte, dada a que aponta para o sol: do outro lado dele no
## horizonte, sempre à mesma altura (sol a pino: vem do norte, para não ficar sem lado).
static func direction_opposite(to_sun: Vector3) -> Vector3:
	var flat: Vector3 = Vector3(-to_sun.x, 0.0, -to_sun.z)
	var elevation: float = deg_to_rad(ELEVATION_DEGREES)
	var away: Vector3 = Vector3.FORWARD if flat.length() < 0.001 else flat.normalized()

	return away * cos(elevation) + Vector3.UP * sin(elevation)


static func energy_for(sun_energy: float) -> float:
	return sun_energy * ENERGY_SHARE


func _follow_sun() -> void:
	var is_lit: bool = sun != null and sun.visible
	var to_light: Vector3

	visible = is_lit

	if not is_lit:
		return

	to_light = direction_opposite(sun.global_basis.z)
	light_energy = energy_for(sun.light_energy)
	global_basis = Basis.looking_at(-to_light, Vector3.UP)
