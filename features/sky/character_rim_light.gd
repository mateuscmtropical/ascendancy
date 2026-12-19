class_name CharacterRimLight
extends OmniLight3D
## Luz de recorte dos personagens: uma luz fria, sem sombra, vinda de longe do lado oposto ao
## sol (ou à lua) e só nas malhas da camada do corpo (CharacterModel.BODY_LAYER). O lado sem sol
## do herói e dos moradores ganha um azul-claro em vez de sombra chapada e a silhueta se solta do
## fundo; o cenário não muda (a máscara da luz o deixa de fora).
##
## É uma luz de ponto a DISTANCE da câmera, sem queda, e não uma direcional: a neblina soma o
## clarão de toda direcional sem olhar a máscara (fog_sun_scatter), e o horizonte acendia do lado
## oposto ao sol e piscava ao passar debaixo de um teto.
##
## Referências: a luz de borda dos personagens de Genshin Impact e de Hi-Fi Rush e a silhueta
## legível à noite de Elden Ring; a cor é a da style-bible (#BFE6FF, oposta ao sol).
## Custo: uma luz sem sombra a mais, que fora dos personagens é só um teste de máscara por pixel.
## Sem sombra ela atravessaria o telhado: com a câmera debaixo de teto (o mesmo raio da chuva,
## Storm.has_roof_over) ela apaga devagar, e volta ao sair.

const RIM_COLOR: Color = Color(0.749, 0.902, 1.0)
## Fração da força do sol (ou da lua) agora. Número do Claude, dono não escolheu.
const ENERGY_SHARE: float = 0.35
## Altura de onde ela vem, acima do horizonte. Número do Claude, dono não escolheu.
const ELEVATION_DEGREES: float = 25.0
## Longe o bastante para os raios chegarem quase paralelos a quem está perto da câmera, com alcance
## que passa de todo personagem à vista. Números do Claude, dono não escolheu.
const DISTANCE: float = 300.0
const REACH: float = 3000.0
## Ela só muda de lugar quando o lugar certo está a isto dela (~2° visto da câmera): mexer uma luz
## de ponto faz o motor refazer a lista de tudo o que ela alcança. Número do Claude, dono não
## escolheu.
const MOVE_STEP: float = 10.0
## Os mesmos tempos da chuva debaixo de teto (Storm).
const ROOF_CHECK_SECONDS: float = Storm.ROOF_CHECK_SECONDS
const ROOF_FADE_PER_SECOND: float = Storm.ROOF_FADE_PER_SECOND

## A luz do sol e da lua da cena (a mesma, girada pelo DayNightCycle).
var sun: DirectionalLight3D

## 1 = céu aberto por cima da câmera, 0 = debaixo de teto.
var _openness: float = 1.0
var _roof_wait: float = 0.0
var _is_under_roof: bool = false


func _ready() -> void:
	light_color = RIM_COLOR
	light_specular = 0.0
	light_volumetric_fog_energy = 0.0
	light_cull_mask = CharacterModel.BODY_LAYER
	shadow_enabled = false
	omni_range = REACH
	omni_attenuation = 0.0
	_follow_sun()


func _process(delta: float) -> void:
	_check_roof(delta)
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
	var is_lit: bool = sun != null and sun.visible and _openness > 0.0
	var camera: Camera3D = get_viewport().get_camera_3d()
	var spot: Vector3 = camera.global_position if camera != null else Vector3.ZERO

	visible = is_lit

	if not is_lit:
		return

	light_energy = energy_for(sun.light_energy) * _openness
	spot += direction_opposite(sun.global_basis.z) * DISTANCE

	if global_position.distance_to(spot) > MOVE_STEP:
		global_position = spot


func _check_roof(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()

	_roof_wait -= delta

	if _roof_wait <= 0.0:
		_roof_wait = ROOF_CHECK_SECONDS
		_is_under_roof = (
			camera != null and Storm.has_roof_over(get_world_3d(), camera.global_position)
		)

	_openness = move_toward(_openness, float(not _is_under_roof), delta * ROOF_FADE_PER_SECOND)
