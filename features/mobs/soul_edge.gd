class_name SoulEdge
extends BladeTrail
## O risco da arma da armadura viva: grava o caminho da lâmina como o BladeTrail e o desenha como
## uma lua de fogo frio (soul_edge.gdshader), que passa da ponta, afina na cauda e se desfaz em
## fiapos. A fita comum, larga e lisa, parecia uma placa branca numa adaga.
## Números do Claude, dono não escolheu.

const SHADER: Shader = preload("res://art/shaders/soul_edge.gdshader")
const NOISE: Texture2D = preload("res://art/vfx/knight_power_noise.tres")
const SECONDS: float = 0.3
## A lua corre por fora da ponta: tantas larguras dela a mais.
const PAST_TIP: float = 0.35
## Pedaços entre um quadro e outro: com menos, o arco saía quebrado em tábuas.
const PIECES: int = 10
## Quanto do fogo fundo do risco é a cor da classe escurecida.
const DEEP_SHARE: float = 0.35

static var _looks: Dictionary[Color, ShaderMaterial] = {}

var _look: ShaderMaterial
var _shares: PackedFloat32Array = []


static func of_color(tint: Color, past_tip: float = PAST_TIP) -> SoulEdge:
	var edge: SoulEdge = SoulEdge.new()

	edge.color = tint
	edge.life_seconds = SECONDS
	edge.inner_share = 0.0
	edge.overreach = past_tip
	edge._look = look_of(tint)

	return edge


## Um pedaço dele, para desenhar antes da hora (KeepRehearsal).
static func sliver() -> MeshInstance3D:
	var bit: MeshInstance3D = MeshInstance3D.new()
	var edge: SoulEdge = SoulEdge.of_color(Color.WHITE)

	edge._strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, edge._look)

	for corner: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE]:
		edge._strip.surface_set_color(Color.WHITE)
		edge._strip.surface_set_uv(corner)
		edge._strip.surface_add_vertex(Vector3(corner.x, corner.y, 0.0))

	edge._strip.surface_end()
	bit.mesh = edge._strip
	edge.free()

	return bit


static func look_of(tint: Color) -> ShaderMaterial:
	if not _looks.has(tint):
		var look: ShaderMaterial = ShaderMaterial.new()

		look.shader = SHADER
		look.set_shader_parameter(&"noise_texture", NOISE)
		look.set_shader_parameter(&"tint", tint)
		look.set_shader_parameter(
			&"deep", Color(tint.r * tint.r, tint.g * tint.g, tint.b) * DEEP_SHARE * 2.0
		)
		_looks[tint] = look

	return _looks[tint]


func _lay_places() -> void:
	var last: int = _ages.size() - 1

	_place_bases.clear()
	_place_tips.clear()
	_place_freshness.clear()

	for index in last:
		for piece in PIECES:
			_lay_place(index, float(piece) / PIECES)

	_lay_place(last, 0.0)


func _draw_strip() -> void:
	_strip.clear_surfaces()

	if _ages.size() < 2:
		return

	_lay_places()
	_measure()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _look)

	for place in _place_tips.size():
		_add_moon_edge(place, _shares[place])

	_strip.surface_end()


## A parte do caminho da ponta em cada lugar da fita. Contada por quadro, a parada do golpe juntava
## metade da fita no mesmo ponto e a lua terminava num corte reto.
func _measure() -> void:
	var way: float = 0.0

	_shares.resize(_place_tips.size())
	_shares[0] = 0.0

	for place in range(1, _place_tips.size()):
		way += _place_tips[place].distance_to(_place_tips[place - 1])
		_shares[place] = way

	for place in _shares.size():
		_shares[place] /= maxf(way, 0.001)


## Um corte da lua: cheia perto da lâmina, fina na cauda.
func _add_moon_edge(place: int, share: float) -> void:
	var freshness: float = clampf(_place_freshness[place], 0.0, 1.0)
	var base: Vector3 = _place_bases[place]
	var tip: Vector3 = _place_tips[place] + (_place_tips[place] - base) * overreach
	var width: float = sqrt(freshness) * smoothstep(0.0, 0.6, share)

	_strip.surface_set_color(Color(1.0, 1.0, 1.0, freshness))
	_strip.surface_set_uv(Vector2(share, 0.0))
	_strip.surface_add_vertex(tip.lerp(base, width))
	_strip.surface_set_color(Color(1.0, 1.0, 1.0, freshness))
	_strip.surface_set_uv(Vector2(share, 1.0))
	_strip.surface_add_vertex(tip)
