class_name HallFlames
extends DungeonFlames
## O fogo dos salões da masmorra fechada e do portão dela (tools_src/build_dungeon_kit_hearth.py):
## línguas presas à boca da bacia e um cartão de fagulhas por fogo, tudo num desenho só
## (hall_flame.gdshader), e a luz, que treme. A labareda das outras masmorras flutuava acima da
## brasa e ficava rosa sobre a parede azulada. Formas e números são do Claude.

const KIT: String = "res://art/dungeons/hearth_kit.glb"
const SHADER: Shader = preload("res://art/shaders/hall_flame.gdshader")
## Peça -> [onde nasce a chama nela, altura da labareda, alcance da luz, largura da boca], em m. A
## vela e o lustre já trazem a chama na peça (altura 0): só emprestam a luz.
const FIRES: Dictionary[String, Array] = {
	"hall_brazier": [Vector3(0.0, 1.1, 0.0), 1.3, 18.0, 0.84],
	"hall_torch": [Vector3(0.0, 0.42, 0.36), 0.58, 11.0, 0.26],
	"hall_fire": [Vector3(0.0, 1.72, 0.0), 1.6, 19.0, 1.1],
	"hall_candles": [Vector3(0.0, 0.35, 0.0), 0.0, 6.5, 0.0],
	"halls_corona": [Vector3(0.0, -4.6, 0.0), 0.0, 12.5, 0.0],
}
## As línguas de um fogo: [onde nasce na boca (em larguras dela), altura, largura], em partes das da
## labareda. Três em volta, a do meio mais alta e uma baixa na frente dela.
const TONGUES: Array[Array] = [
	[Vector2(-0.28, 0.16), 0.74, 0.6],
	[Vector2(0.28, 0.17), 0.66, 0.58],
	[Vector2(0.02, -0.33), 0.58, 0.6],
	[Vector2(0.0, 0.0), 1.0, 0.86],
	[Vector2(-0.08, 0.14), 0.45, 0.62],
]
const CARDS: int = 6
## Largura e altura do cartão de uma língua de tamanho 1: sobra dos lados para ela balançar.
const CARD: Vector2 = Vector2(1.8, 1.1)
## Até onde vão as fagulhas: [largura, altura], em alturas da labareda.
const SPARKS: Vector2 = Vector2(1.15, 1.9)
## Da língua fria (borda) à quente (pé).
const HEAT: PackedColorArray = [
	Color(0.42, 0.02, 0.0),
	Color(0.9, 0.12, 0.005),
	Color(1.0, 0.33, 0.015),
	Color(1.0, 0.62, 0.09),
	Color(1.0, 0.86, 0.4),
]
const HEAT_AT: PackedFloat32Array = [0.0, 0.2, 0.48, 0.78, 1.0]
## Quanto a luz vai e vem, para mais e para menos.
const TREMOR: float = 0.11

static var _card: QuadMesh

## O estalo deles.
var voices: FireVoices

var _lights: Array[OmniLight3D] = []
var _forces: Array[float] = []
var _seconds: float = 0.0


## pieces: [peça, lugar dela (Transform3D, com o tamanho)]; as que não queimam ficam de fora.
static func kindle(pieces: Array, light_gap: float = 0.0, force: float = 1.0) -> HallFlames:
	var flames: HallFlames = HallFlames.new()
	var alight: Array = pieces.filter(func(piece: Array) -> bool: return FIRES.has(piece[0]))
	var burning: Array = alight.filter(func(piece: Array) -> bool: return FIRES[piece[0]][1] > 0.0)

	flames._draw_with(_card_mesh(), burning.size() * CARDS)

	for index in burning.size() * CARDS:
		@warning_ignore("integer_division")
		var piece: Array = burning[index / CARDS]

		flames.multimesh.set_instance_transform(index, card_of(piece, index % CARDS))
		flames.multimesh.set_instance_custom_data(index, _nature_of(index))

	for light: Array in apart(alight.map(_light_of), light_gap):
		flames._lights.append(flames._add_light(light[0], light[1], force))
		flames._forces.append(flames._lights[-1].light_energy)

	flames.voices = FireVoices.new(burning.map(_hearth_of))
	flames.add_child(flames.voices)

	return flames


## Onde fica o pé de um cartão deste fogo, e o tamanho dele: cresce com a peça.
static func card_of(piece: Array, card: int) -> Transform3D:
	var fire: Array = FIRES[piece[0]]
	var where: Transform3D = piece[1]
	var size: float = where.basis.get_scale().y
	var foot: Vector3 = where * (fire[0] as Vector3)
	var flare: Vector3 = Vector3(fire[3], fire[1], 1.0) * size

	if card == TONGUES.size():
		flare = Vector3(SPARKS.x / CARD.x, SPARKS.y / CARD.y, 1.0) * fire[1] * size
	else:
		var tongue: Array = TONGUES[card]

		foot += Vector3(tongue[0].x, 0.0, tongue[0].y) * flare.x
		flare = Vector3(flare.x * tongue[2], flare.y * tongue[1], 1.0)

	return Transform3D(Basis.from_scale(flare), foot)


## O quanto a luz de um fogo vale neste instante: duas ondas que não se repetem juntas.
static func tremor(seconds: float) -> float:
	var slow: float = sin(seconds * 7.1) * sin(seconds * 2.9)

	return 1.0 + TREMOR * (0.65 * slow + 0.35 * sin(seconds * 15.7))


func _process(delta: float) -> void:
	_seconds += delta

	for index in _lights.size():
		_lights[index].light_energy = _forces[index] * tremor(_seconds + index * 7.3)


static func _light_of(piece: Array) -> Array:
	return [(piece[1] as Transform3D) * (FIRES[piece[0]][0] as Vector3), FIRES[piece[0]][2]]


## Onde a chama deste fogo nasce e a altura dela, para a voz dele.
static func _hearth_of(piece: Array) -> Array:
	var where: Transform3D = piece[1]

	return [_light_of(piece)[0], FIRES[piece[0]][1] * where.basis.get_scale().y]


## O que o sombreador precisa saber do cartão: semente, lado do fogo em que nasce, e se é fagulha.
static func _nature_of(index: int) -> Color:
	var card: int = index % CARDS
	var draw: float = fposmod(index * 0.618, 1.0)

	if card == TONGUES.size():
		return Color(draw, 0.0, 0.0, 1.0)

	return Color(draw, TONGUES[card][0].x, TONGUES[card][0].y, 0.0)


static func _card_mesh() -> QuadMesh:
	if _card == null:
		var material: ShaderMaterial = ShaderMaterial.new()
		var ramp: GradientTexture1D = GradientTexture1D.new()

		ramp.gradient = Gradient.new()
		ramp.gradient.interpolation_color_space = Gradient.GRADIENT_COLOR_SPACE_LINEAR_SRGB
		ramp.gradient.offsets = HEAT_AT
		ramp.gradient.colors = HEAT
		material.shader = SHADER
		material.set_shader_parameter(&"noise_texture", DungeonSurfaces.FIRE_NOISE)
		material.set_shader_parameter(&"heat_ramp", ramp)
		material.set_shader_parameter(&"near_fade", NEAR_FADE)
		material.set_shader_parameter(&"card", CARD)
		_card = QuadMesh.new()
		_card.size = CARD
		_card.center_offset = Vector3.UP * CARD.y * 0.5
		_card.material = material

	return _card
