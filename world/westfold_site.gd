class_name WestfoldSite
extends RefCounted
## O trigo de Westfold (andar 1): a encosta que desce do elo partido da Corrente, no alto, até o
## lago, dos dois lados da Barrow Road, do portão leste da vila à mata. Só o traçado, função pura de
## (x, z): os talhões (maduro, pálido, cevada verde e restolho já ceifado), as passagens entre
## eles, a terra batida do terreiro e da subida do moinho. A relva (WildsGrass), o chão
## (WildsChunkBuilder), a flora e o moinho (Westfold) leem daqui; pode ser chamado de qualquer
## thread. O desenho é do Claude (docs/review/andar1_completo.md, §6.2), o dono não escolheu.

enum Crop { WHEAT, PALE, BARLEY, STUBBLE }

## O pé do elo com o moinho dentro (x, z), e a altura em que o terreiro foi feito.
const MILL: Vector2 = Vector2(-2060.0, 1452.0)
## O pé do elo e o terreiro calçado, onde a cratera não abre.
const FOOT: Rect2 = Rect2(-2084.0, 1428.0, 48.0, 48.0)
## O pedaço que falta no elo, caído no trigo atrás dele: a toca dos Linkmites.
const SHARD: Vector2 = Vector2(-2016.0, 1414.0)
const SHARD_ROOM: float = 13.0
## Para onde olham as pás: a parada e a vila, lá embaixo.
const MILL_FACING: Vector2 = Vector2(-0.76, 0.65)
## Do meio do elo até onde o terreiro é chão limpo.
const YARD: float = 33.0
const YARD_FADE: float = 5.0
## A subida da estrada ao terreiro.
const LANE: Array[Vector2] = [
	Vector2(-2186.0, 1481.0),
	Vector2(-2150.0, 1487.0),
	Vector2(-2112.0, 1474.0),
	Vector2(-2084.0, 1462.0)
]
const LANE_HALF: float = 2.3
const BOUNDS: Rect2 = Rect2(-2436.0, 1380.0, 480.0, 376.0)
## A beira do trigo.
const OUTLINE: Array[Vector2] = [
	Vector2(-2432.0, 1500.0),
	Vector2(-2360.0, 1452.0),
	Vector2(-2262.0, 1438.0),
	Vector2(-2205.0, 1452.0),
	Vector2(-2150.0, 1428.0),
	Vector2(-2112.0, 1392.0),
	Vector2(-2060.0, 1384.0),
	Vector2(-1998.0, 1392.0),
	Vector2(-1968.0, 1440.0),
	Vector2(-1962.0, 1520.0),
	Vector2(-1975.0, 1610.0),
	Vector2(-1992.0, 1690.0),
	Vector2(-2012.0, 1742.0),
	Vector2(-2090.0, 1752.0),
	Vector2(-2160.0, 1742.0),
	Vector2(-2215.0, 1752.0),
	Vector2(-2262.0, 1738.0),
	Vector2(-2330.0, 1722.0),
	Vector2(-2432.0, 1712.0),
]
## A parada da Old Barrow: gente espera ali, sem trigo.
const HALT: Vector2 = Vector2(-2285.0, 1647.0)
const HALT_ROOM: float = 27.0
## Os talhões: giro da grade, tamanho de um e meia largura da passagem entre eles.
## A clareira do espantalho a mais (StrayScarecrow), pisada no meio do trigo: meio e raio.
const STRAY: Vector2 = Vector2(-2368.4, 1640.4)
const STRAY_ROOM: float = 5.6
const PLOT_TURN: float = -0.33
const PLOT: Vector2 = Vector2(78.0, 54.0)
const PATH_HALF: float = 1.5
const PATH_WARP: Vector2 = Vector2(7.0, 5.0)
## Parte dos talhões até cada cultura, na ordem de Crop.
const CROP_SHARES: Array[float] = [0.6, 0.78, 0.91, 1.0]
const CROP_COLORS: Dictionary[Crop, Color] = {
	Crop.WHEAT: Color(0.86, 0.66, 0.24),
	Crop.PALE: Color(0.93, 0.78, 0.42),
	Crop.BARLEY: Color(0.68, 0.7, 0.27),
	Crop.STUBBLE: Color(0.8, 0.66, 0.38),
}
## Quanto cada cultura já amadureceu (a cor da espiga no shader): 0 verde, 1 pálida.
const RIPENESS: Dictionary[Crop, float] = {Crop.WHEAT: 0.6, Crop.PALE: 1.0, Crop.BARLEY: 0.1}
const EARTH: Color = Color(0.66, 0.53, 0.35)


## O campo existe só no primeiro andar com as estradas do plano (a semente delas).
static func is_on(floor_index: int, clearing: WildsClearing) -> bool:
	return floor_index == 0 and clearing != null and clearing.trails != null


static func is_near(x: float, z: float) -> bool:
	return BOUNDS.has_point(Vector2(x, z))


## Metros para dentro do talhão em que o ponto está (negativo: passagem ou fora do campo) e que
## cultura ele tem (Crop).
static func plot_at(x: float, z: float) -> Vector2:
	var plot: Vector2 = _sown_at(x, z)

	return Vector2(minf(plot.x, Vector2(x, z).distance_to(STRAY) - STRAY_ROOM), plot.y)


## O talhão como foi semeado, antes de alguém pisar a clareira.
static func _sown_at(x: float, z: float) -> Vector2:
	var spot: Vector2 = Vector2(x, z)
	var inside: float
	var grid: Vector2
	var cell: Vector2
	var within: Vector2

	if not BOUNDS.has_point(spot):
		return Vector2(-1.0, Crop.WHEAT)

	inside = minf(_inside_outline(spot), _room_around(spot))
	grid = _to_grid(spot)
	cell = (grid / PLOT).floor()
	within = grid - cell * PLOT
	inside = minf(inside, minf(within.x, PLOT.x - within.x) - PATH_HALF)
	inside = minf(inside, minf(within.y, PLOT.y - within.y) - PATH_HALF)

	return Vector2(inside, _crop_of(cell))


## Que altura o trigo tem no ponto (0 não nasce, 1 inteiro): o restolho e as passagens não têm.
static func wheat_share(x: float, z: float) -> float:
	var plot: Vector2 = plot_at(x, z)

	if int(plot.y) == Crop.STUBBLE:
		return 0.0

	return smoothstep(0.0, 0.8, plot.x)


## O chão pisado do terreiro e da subida.
static func earth_share(x: float, z: float) -> float:
	var spot: Vector2 = Vector2(x, z)
	var from_mill: float
	var worn: float

	if not BOUNDS.has_point(spot):
		return 0.0

	from_mill = spot.distance_to(MILL) + 3.0 * sin(spot.angle_to_point(MILL) * 5.0)

	worn = 1.0 - smoothstep(STRAY_ROOM - 2.6, STRAY_ROOM - 0.4, spot.distance_to(STRAY))

	return maxf(
		maxf(
			1.0 - smoothstep(YARD - 9.0, YARD - 9.0 + YARD_FADE, from_mill),
			1.0 - smoothstep(SHARD_ROOM - 5.0, SHARD_ROOM, spot.distance_to(SHARD))
		),
		maxf(worn, 1.0 - smoothstep(LANE_HALF - 0.6, LANE_HALF + 0.8, _from_lane(spot)))
	)


## Aqui não nasce árvore, moita nem pedra: o campo, o terreiro e uma folga em volta do elo.
static func is_kept(x: float, z: float, margin: float) -> bool:
	var spot: Vector2 = Vector2(x, z)

	if not BOUNDS.grow(margin).has_point(spot):
		return false

	return spot.distance_to(MILL) < YARD + 8.0 + margin or _inside_outline(spot) > -margin


## A cor do chão com o trigo por cima da do bioma; o alfa é o da terra batida (0 na lavoura).
static func painted(x: float, z: float, natural: Color) -> Color:
	var plot: Vector2 = plot_at(x, z)
	var color: Color = natural.lerp(CROP_COLORS[int(plot.y)], smoothstep(-0.6, 1.2, plot.x))
	var earth: float = earth_share(x, z)

	color = color.lerp(EARTH, earth)
	color.a = maxf(natural.a, earth * WildsChunkBuilder.PACKED_EARTH_ALPHA)

	return color


## O meio de cada talhão inteiro da cultura (os espantalhos ficam neles), do mais perto do moinho
## ao mais longe.
static func plot_centers(crop: Crop, room: float) -> Array[Vector2]:
	var found: Array[Vector2] = []

	for index in 13 * 13:
		@warning_ignore("integer_division")
		var cell: Vector2 = Vector2(index % 13 - 6, index / 13 - 6)
		var spot: Vector2 = _from_grid((cell + Vector2(0.5, 0.5)) * PLOT)
		var plot: Vector2 = _sown_at(spot.x, spot.y)

		if int(plot.y) == crop and plot.x >= room:
			found.append(spot)

	found.sort_custom(
		func(one: Vector2, other: Vector2) -> bool:
			return one.distance_squared_to(MILL) < other.distance_squared_to(MILL)
	)

	return found


static func _to_grid(spot: Vector2) -> Vector2:
	var turned: Vector2 = (spot - MILL).rotated(-PLOT_TURN)

	return turned + Vector2(sin(turned.y * 0.031), sin(turned.x * 0.027)) * PATH_WARP


## O inverso de _to_grid, em duas voltas (o entortado é pequeno).
static func _from_grid(grid: Vector2) -> Vector2:
	var turned: Vector2 = grid

	for _step in 4:
		turned = grid - Vector2(sin(turned.y * 0.031), sin(turned.x * 0.027)) * PATH_WARP

	return turned.rotated(PLOT_TURN) + MILL


static func _crop_of(cell: Vector2) -> Crop:
	var draw: float = sin(cell.dot(Vector2(12.9898, 78.233))) * 43758.5453

	draw -= floorf(draw)

	return CROP_SHARES.find_custom(func(share: float) -> bool: return draw <= share) as Crop


static func _inside_outline(spot: Vector2) -> float:
	var nearest: float = INF
	var is_inside: bool = Geometry2D.is_point_in_polygon(spot, PackedVector2Array(OUTLINE))

	for index in OUTLINE.size():
		var end: Vector2 = OUTLINE[(index + 1) % OUTLINE.size()]

		nearest = minf(
			nearest,
			spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, OUTLINE[index], end))
		)

	return nearest if is_inside else -nearest


static func _room_around(spot: Vector2) -> float:
	return minf(
		minf(spot.distance_to(MILL) - YARD, spot.distance_to(HALT) - HALT_ROOM),
		minf(_from_lane(spot) - LANE_HALF - 0.5, spot.distance_to(SHARD) - SHARD_ROOM)
	)


static func _from_lane(spot: Vector2) -> float:
	var nearest: float = INF

	for index in LANE.size() - 1:
		nearest = minf(
			nearest,
			spot.distance_to(
				Geometry2D.get_closest_point_to_segment(spot, LANE[index], LANE[index + 1])
			)
		)

	return nearest
