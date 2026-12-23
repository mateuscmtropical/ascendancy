class_name AnchorGround
extends RefCounted
## O chão da Âncora, na ravina da Key Road: o pé da muralha, os ombros de rocha que a prendem à
## serra, a praça e os quatro patamares de Anchorfoot, com a estrada subindo entre eles. Nos eixos
## do lugar a muralha fica em z = 0, o povoado em z > 0 e a direita de quem a olha é x > 0. Conta
## pura de (x, z), pronta quando a classe carrega: as threads do mundo só leem. Números do Claude,
## o dono não escolheu nenhum.

## O meio do portão no mundo, a altura do chão dele e para onde a estrada sobe.
const GATE: Vector2 = Vector2(3947.0, 4235.0)
const LEVEL: float = 95.0
const UPHILL: Vector2 = Vector2(0.88165, 0.47190)
## Até onde (em volta do portão) o chão muda.
const REACH: float = 330.0

## A estrada: z, desvio para a direita, altura.
const ROAD: Array[Vector3] = [
	Vector3(-62.0, 11.0, 83.0),
	Vector3(-49.0, 7.0, 85.0),
	Vector3(-37.0, 4.0, 88.0),
	Vector3(-22.0, 1.0, 94.0),
	Vector3(-14.0, 0.0, 95.0),
	Vector3(8.0, 0.0, 95.0),
	Vector3(25.0, 2.0, 95.0),
	Vector3(43.0, 2.0, 93.5),
	Vector3(62.0, 2.0, 90.0),
	Vector3(82.0, 2.0, 86.0),
	Vector3(102.0, 0.0, 83.0),
	Vector3(122.0, -2.0, 80.5),
	Vector3(140.0, -5.0, 79.5),
	Vector3(158.0, -10.0, 81.0),
	Vector3(175.0, -15.0, 84.0),
]
const ROAD_HALF: float = 5.6
const ROAD_EDGE: float = 2.0
## Nas pontas a estrada volta ao nível natural nestes metros.
const ROAD_FADE: float = 14.0

## Os patamares e a praça: retângulo (x, z), altura e a largura da encosta em volta.
const LOW_LEFT: Rect2 = Rect2(-46.0, 90.0, 37.0, 48.0)
const LOW_RIGHT: Rect2 = Rect2(9.0, 94.0, 26.0, 46.0)
const HIGH_LEFT: Rect2 = Rect2(-42.0, 32.0, 33.0, 48.0)
const HIGH_RIGHT: Rect2 = Rect2(9.0, 34.0, 32.0, 50.0)
const SQUARE: Rect2 = Rect2(-46.0, -20.0, 92.0, 48.0)
const FOOT: Rect2 = Rect2(-62.0, -19.0, 124.0, 21.0)
const PADS: Array[Array] = [
	[LOW_LEFT, 79.0, 7.0],
	[LOW_RIGHT, 86.0, 7.0],
	[HIGH_LEFT, 91.0, 5.0],
	[HIGH_RIGHT, 97.0, 5.0],
	[SQUARE, LEVEL, 5.0],
	[FOOT, LEVEL, 2.0],
]
## Os ombros: a rocha sobe até aqui nas pontas da muralha e cai depressa para dentro da ravina.
const SHOULDER: float = 176.0
const SHOULDER_FROM: float = 66.0
const SHOULDER_TO: float = 104.0
const SHOULDER_DEEP: float = 13.0
const INWARD: float = 4.6
const ALONG: float = 1.35
const OUTWARD: float = 0.95
const RUGGED: float = 11.0
const RUGGED_FREQUENCY: float = 1.0 / 34.0
## Folga em volta do povoado em que não nasce árvore, e a de bicho.
const TREES: float = 5.0

static var _rugged: FastNoiseLite = _make_rugged()


## O ponto do mundo nos eixos do lugar.
static func to_local(x: float, z: float) -> Vector2:
	var away: Vector2 = Vector2(x, z) - GATE

	return Vector2(away.dot(Vector2(-UPHILL.y, UPHILL.x)), -away.dot(UPHILL))


static func to_world(local: Vector2) -> Vector2:
	return GATE + Vector2(-UPHILL.y, UPHILL.x) * local.x - UPHILL * local.y


## Os eixos do lugar no mundo, com a origem no chão do portão.
static func frame() -> Transform3D:
	var front: Vector3 = Vector3(-UPHILL.x, 0.0, -UPHILL.y)

	return Transform3D(
		Basis(Vector3.UP.cross(front), Vector3.UP, front), Vector3(GATE.x, LEVEL, GATE.y)
	)


static func is_near(x: float, z: float) -> bool:
	return absf(x - GATE.x) < REACH and absf(z - GATE.y) < REACH


## O chão natural (já com estrada) mudado pelo lugar.
static func shaped(x: float, z: float, ground: float) -> float:
	if not is_near(x, z):
		return ground

	var spot: Vector2 = to_local(x, z)
	var height: float = maxf(ground, _shoulder(spot, _rugged.get_noise_2d(x, z)))

	for pad in PADS:
		var away: float = WildsPlace.distance_to_rect(pad[0], spot.x, spot.y)

		if away < pad[2]:
			height = lerpf(pad[1], height, smoothstep(0.0, pad[2], away))

	return _road_over(spot, height)


## A estrada naquele z: x = desvio para a direita, y = altura.
static func road_at(z: float) -> Vector2:
	for index in ROAD.size() - 1:
		var from: Vector3 = ROAD[index]
		var to: Vector3 = ROAD[index + 1]

		if z <= to.x or index == ROAD.size() - 2:
			var share: float = clampf((z - from.x) / (to.x - from.x), 0.0, 1.0)

			return Vector2(lerpf(from.y, to.y, share), lerpf(from.z, to.z, share))

	return Vector2.ZERO


## Terra batida fora das estradas: o fundo do corte dos Arcos Longos e as ruas daqui.
static func trodden_share(x: float, z: float) -> float:
	return maxf(ArchesGround.path_share(x, z), path_share(x, z))


## Parte de terra batida: a praça, a beira da estrada e o que sobe para os patamares.
static func path_share(x: float, z: float) -> float:
	if not is_near(x, z):
		return 0.0

	var spot: Vector2 = to_local(x, z)
	var square: float = WildsPlace.distance_to_rect(Rect2(-40.0, -20.0, 80.0, 46.0), spot.x, spot.y)
	var share: float = 1.0 - smoothstep(0.0, 4.0, square)

	if spot.y > 20.0 and spot.y < 142.0:
		var beside: float = absf(spot.x - road_at(spot.y).x)

		share = maxf(share, 1.0 - smoothstep(9.2, 11.5, beside))

	return share


## Dentro do povoado ou da muralha (+ folga): ali não nasce árvore nem bando.
static func is_kept(x: float, z: float, margin: float) -> bool:
	if not is_near(x, z):
		return false

	var spot: Vector2 = to_local(x, z)

	for pad in PADS:
		if WildsPlace.distance_to_rect(pad[0], spot.x, spot.y) < margin + TREES:
			return true

	return absf(spot.x) < 74.0 + margin and absf(spot.y + 9.0) < 14.0 + margin


static func _shoulder(spot: Vector2, noise: float) -> float:
	var side: float = absf(spot.x)
	var drop: float = (
		maxf(SHOULDER_FROM - side, 0.0) * INWARD
		+ maxf(absf(spot.y + 9.0) - SHOULDER_DEEP, 0.0) * ALONG
		+ maxf(side - SHOULDER_TO, 0.0) * OUTWARD
	)

	return SHOULDER - drop + noise * RUGGED


static func _road_over(spot: Vector2, ground: float) -> float:
	var first: float = ROAD[0].x
	var last: float = ROAD[-1].x

	if spot.y < first or spot.y > last:
		return ground

	var road: Vector2 = road_at(spot.y)
	var away: float = absf(spot.x - road.x) - ROAD_HALF
	var share: float = (
		(1.0 - smoothstep(0.0, ROAD_EDGE, away))
		* smoothstep(0.0, ROAD_FADE, minf(spot.y - first, last - spot.y))
	)

	return lerpf(ground, road.y, share)


static func _make_rugged() -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()

	noise.seed = 6077
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = RUGGED_FREQUENCY
	noise.fractal_octaves = 3

	return noise
