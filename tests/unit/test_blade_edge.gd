extends GutTest
## O fio da arma vai na frente do corte, como na mão de uma pessoa (pedido do dono em 2026-12-10:
## "o fio da espada tem que acompanhar o corte"). Medido antes: a mão só apontava a lâmina e
## deixava o giro em volta dela solto, e o corte horizontal de duas mãos batia de chapa (99 graus
## entre o fio e o caminho da lâmina), os de cima a 43-64 e só os diagonais perto de 25.
## O gerador (tools_src/sword_rig.py, edge_rolls) gira a mão em volta do cabo no trecho rápido.

const CUT_CLIPS: Array[StringName] = [
	&"melee/Slash_Diagonal",
	&"melee/Slash_Horizontal",
	&"melee/Chop",
	&"melee/Smash",
	&"melee/Jump_Chop",
	&"melee/Slash_Windup",
	&"melee/Heavy_Slash",
	&"melee/Run_Slash",
	&"melee/Great_Diagonal",
	&"melee/Great_Horizontal",
	&"melee/Great_Chop",
	&"melee/Great_Smash",
	&"melee/Great_Heavy",
	&"melee/Great_Run_Slash",
	&"melee/Jump_Chop_2H",
]
## Onde o caminho da lâmina é lido, em metros a partir da pegada (o meio de uma espada).
const BLADE_MIDDLE: float = 0.45
## O corte é o trecho em volta do instante mais rápido em que a lâmina vai a pelo menos esta
## parte da velocidade máxima.
const FAST_SHARE: float = 0.5
## Graus entre o fio e o caminho da lâmina: 0 é o fio na frente, 90 a chapa, 180 as costas.
const MAX_MEAN_DEGREES: float = 15.0
const MAX_WORST_DEGREES: float = 35.0

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_the_edge_leads_the_cut(clip: StringName = use_parameters(CUT_CLIPS)) -> void:
	var off: Array[float] = _edge_off_the_cut(clip)
	var total: float = off.reduce(func(sum: float, angle: float) -> float: return sum + angle, 0.0)

	assert_lt(total / off.size(), MAX_MEAN_DEGREES, "%s: o fio não vai na frente do corte" % clip)
	assert_lt(off.max(), MAX_WORST_DEGREES, "%s: a lâmina vira de chapa no meio do corte" % clip)


## Em cada amostra do trecho rápido do clipe, os graus entre o fio e o caminho da lâmina.
func _edge_off_the_cut(clip: StringName) -> Array[float]:
	var points: Array[Vector3] = []
	var blades: Array[Vector3] = []
	var edges: Array[Vector3] = []
	var ways: Array[Vector3] = []
	var off: Array[float] = []
	var stretch: Vector2i

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		points.append(_poser.blade_point(BLADE_MIDDLE))
		blades.append(_poser.blade_direction())
		edges.append(_poser.edge_direction())

	for index in points.size():
		var travel: Vector3 = (
			points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]
		)

		ways.append(travel - blades[index] * travel.dot(blades[index]))

	stretch = _fast_stretch(ways)

	for index in range(stretch.x, stretch.y + 1):
		off.append(rad_to_deg(edges[index].angle_to(ways[index])))

	return off


## Primeira e última amostra do trecho rápido em volta da mais rápida.
func _fast_stretch(ways: Array[Vector3]) -> Vector2i:
	var speeds: Array = ways.map(func(way: Vector3) -> float: return way.length())
	var fastest: float = speeds.max()
	var stretch: Vector2i = Vector2i.ONE * speeds.find(fastest)

	while stretch.x > 0 and speeds[stretch.x - 1] >= fastest * FAST_SHARE:
		stretch.x -= 1

	while stretch.y < speeds.size() - 1 and speeds[stretch.y + 1] >= fastest * FAST_SHARE:
		stretch.y += 1

	return stretch
