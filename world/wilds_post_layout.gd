class_name WildsPostLayout
extends WildsPlaceLayout
## A planta de um posto de vigia: a rua calçada do portão à torre do farol, a trilha que a ronda
## abriu por dentro do muro e as que vão de porta em porta, o pátio de treino pisado e grama no
## resto. As construções são nós (WatchPost, tools_src/build_posts.py); aqui fica o terreno que cada
## uma toma e o que se larga em volta. Eixos do posto: z para o portão, x à direita de quem entra de
## costas (gate.orthogonal()), os mesmos de PostGarrison. Lugares: números do Claude.

## Do meio do posto ao meio do muro.
const WALL: float = 57.0
const KEEP: Vector2 = Vector2(0.0, -14.0)
## A torre com a escada em volta: meia largura, meia fundura e a frente dela.
const KEEP_HALF: Vector2 = Vector2(6.9, 6.1)
const KEEP_FRONT: float = 5.2
const ROAD_HALF: float = 2.5
const ROAD_END: float = 74.0
const APRON_RADIUS: float = 10.5
const BEAT_HALF: float = 46.8
const PATH_HALF: float = 0.85
## Peça, x e z da porta, giro (graus: 0 olha para o portão, 90 para +x), meia largura e fundura.
const BUILDINGS: Array[Array] = [
	["barracks", -17.0, -37.5, 0.0, 7.6, 6.9],
	["barracks", 17.0, -37.5, 0.0, 7.6, 6.9],
	["stable", 38.0, -8.0, -90.0, 6.6, 5.6],
	["forge", 36.0, 20.0, -90.0, 5.4, 7.2],
	["mess", -29.0, -18.0, 0.0, 0.0, 0.0],
	["butts", -36.0, 4.0, 90.0, 0.0, 0.0],
]
## As trilhas de porta em porta.
const PATHS: Array[Array] = [
	[Vector2(-7.0, -20.0), Vector2(-17.0, -34.0)],
	[Vector2(7.0, -20.0), Vector2(17.0, -34.0)],
	[Vector2(9.0, -13.0), Vector2(37.0, -8.0)],
	[Vector2(2.0, 14.0), Vector2(35.0, 20.0)],
	[Vector2(-9.0, -15.0), Vector2(-26.0, -16.0)],
	[Vector2(-2.0, 16.0), Vector2(-22.0, 22.0)],
	[Vector2(-17.0, -34.0), Vector2(-26.0, -18.0)],
	[Vector2(37.0, -8.0), Vector2(35.0, 20.0)],
]
## Chão pisado até a terra: x, z, raio.
const WORN: Array[Vector3] = [
	Vector3(-26.0, 25.0, 6.5),
	Vector3(-30.0, 4.0, 5.0),
	Vector3(-26.5, -18.0, 5.0),
	Vector3(35.0, -8.0, 4.5),
	Vector3(34.0, 20.0, 4.5),
	Vector3(0.0, 55.0, 5.0),
]
const WORN_EDGE: float = 2.6
## O pátio é terra de tanta bota: quanta no meio, quanto cai até o muro, quanto a mancha varia e o
## tamanho dela. No posto tomado o mato já voltou.
const YARD: Vector3 = Vector3(0.6, 0.72, 0.42)
const YARD_PATCH: float = 1.0 / 21.0
const YARD_EDGE: float = 0.3
const OVERGROWN: float = 0.34
## O que se larga em volta: peça, x, z, giro.
const PROPS: Array[Array] = [
	[WildsAlleyParts.Part.WALL_LOGS, -12.6, -44.7, 180.0],
	[WildsAlleyParts.Part.WALL_TOOLS, 29.4, 15.2, -90.0],
	[WildsAlleyParts.Part.WALL_RAIN, 25.2, -40.0, 90.0],
	[WildsAlleyParts.Part.WALL_CASKS, -25.2, -41.0, -90.0],
	[WildsAlleyParts.Part.WALL_BENCH, -3.4, -8.5, 0.0],
	[WildsAlleyParts.Part.WALL_SACKS, 3.7, -8.5, 0.0],
	[WildsAlleyParts.Part.YARD_LINES, 31.0, -36.0, 90.0],
	[WildsAlleyParts.Part.YARD_BEDS, -36.0, -34.0, 0.0],
	[WildsAlleyParts.Part.YARD_BEDS, -36.0, -38.0, 0.0],
	[WildsAlleyParts.Part.YARD_WELL, 14.0, 6.0, 0.0],
	[WildsAlleyParts.Part.YARD_HANDCART, 9.5, 34.0, 25.0],
	[WildsAlleyParts.Part.YARD_CART, 33.0, 3.5, -70.0],
	[WildsAlleyParts.Part.YARD_WHEELS, 32.0, 31.0, -90.0],
	[WildsAlleyParts.Part.YARD_FENCE, -20.2, 30.6, 0.0],
	[WildsAlleyParts.Part.YARD_FENCE, -23.4, 30.6, 0.0],
	[WildsAlleyParts.Part.YARD_FENCE, -26.6, 30.6, 0.0],
	[WildsAlleyParts.Part.YARD_FENCE, -29.8, 30.6, 0.0],
	[WildsAlleyParts.Part.YARD_FENCE, -33.0, 30.6, 0.0],
	[WildsAlleyParts.Part.YARD_FENCE, -34.6, 29.0, 90.0],
	[WildsAlleyParts.Part.YARD_FENCE, -34.6, 25.8, 90.0],
	[WildsAlleyParts.Part.YARD_FENCE, -34.6, 22.6, 90.0],
	[WildsPlaceParts.Part.BARREL, 5.6, 51.0, 10.0],
	[WildsPlaceParts.Part.BARREL, 6.4, 51.7, 70.0],
	[WildsPlaceParts.Part.CRATE, 6.3, 50.2, 15.0],
	[WildsPlaceParts.Part.CRATE, -6.2, 51.2, 40.0],
	[WildsPlaceParts.Part.CRATE, 11.0, 36.6, 5.0],
	[WildsPlaceParts.Part.BARREL, 41.0, 12.6, 0.0],
	[WildsPlaceParts.Part.BARREL, -21.6, -20.6, 0.0],
	[WildsPlaceParts.Part.NOTICE_BOARD, -5.4, 38.0, 90.0],
]
## Uma árvore de sombra para a sesta e as macieiras de quem ficou anos ali.
const TREES: Array[Array] = [
	[WildsAlleyParts.Part.YARD_TREE, 21.0, -14.0],
	[WildsAlleyParts.Part.YARD_APPLE, -39.0, -26.0],
	[WildsAlleyParts.Part.YARD_APPLE, 24.0, 36.0],
	[WildsAlleyParts.Part.YARD_APPLE, -12.0, 38.0],
]

var _patches: FastNoiseLite = FastNoiseLite.new()


static func of(place: WildsPlace) -> WildsPostLayout:
	var layout: WildsPostLayout = WildsPostLayout.new(
		place, WildsPlacePlan.side_toward(place, Vector2.ZERO)
	)

	layout._draw()

	return layout


## Do ponto (x, z) nos eixos do posto para o (x, z) do mundo.
func spot(x: float, z: float) -> Vector2:
	return place.center + _gate.orthogonal() * x + _gate * z


## O giro no mundo do que está girado `degrees` nos eixos do posto.
func turned(degrees: float) -> float:
	return WildsPlaceSink.yaw_toward(_gate) + deg_to_rad(degrees)


func is_taken() -> bool:
	return place.kind == WildsPlace.Kind.POST_TAKEN


## Ninguém apara a grama do posto que os bandidos tomaram.
func lawn() -> Rect2:
	return Rect2() if is_taken() else super()


func earth_share(point: Vector2) -> float:
	var trodden: float = (
		YARD.x
		- YARD.y * _from_middle(point) / WALL
		+ YARD.z * _patches.get_noise_2d(point.x, point.y)
		- (OVERGROWN if is_taken() else 0.0)
	)
	var share: float = maxf(super(point), smoothstep(0.0, YARD_EDGE, trodden))

	for patch in WORN:
		var away: float = point.distance_to(spot(patch.x, patch.y)) - patch.z

		share = maxf(share, 1.0 - smoothstep(-WORN_EDGE, WORN_EDGE, away))

	return share


## Muro também: no pé dele a relva atravessava a pedra.
func is_house_ground(point: Vector2) -> bool:
	return super(point) or absf(_from_middle(point) - WALL) < 0.9


func house_distance(point: Vector2) -> float:
	var nearest: float = INF

	for lot in houses:
		nearest = minf(nearest, lot.distance_to(point))

	return nearest


func fill(sink: WildsPlaceSink) -> void:
	sink.chunk.street_map = street_map
	pieces.map(sink.put_planned)


## Metros do meio, na conta do quadrado: a beira do posto inteira está à mesma distância.
func _from_middle(point: Vector2) -> float:
	var away: Vector2 = (point - place.center).abs()

	return maxf(away.x, away.y)


func _draw() -> void:
	_patches.frequency = YARD_PATCH
	_patches.seed = place.id
	streets.add_street(
		PackedVector2Array([spot(0.0, ROAD_END), spot(0.0, KEEP.y)]), ROAD_HALF, true
	)
	streets.add_square(spot(KEEP.x, KEEP.y), APRON_RADIUS)

	for path in PATHS:
		streets.add_path(spot(path[0].x, path[0].y), spot(path[1].x, path[1].y), PATH_HALF)

	for side in 4:
		var from: Vector2 = Vector2.ONE.rotated(PI * 0.5 * side) * BEAT_HALF
		var to: Vector2 = Vector2.ONE.rotated(PI * 0.5 * (side + 1)) * BEAT_HALF

		streets.add_path(spot(from.x, from.y), spot(to.x, to.y), PATH_HALF)

	settle_streets()
	_claim(Vector2(KEEP.x, KEEP.y + KEEP_FRONT), 0.0, KEEP_HALF)

	for entry in BUILDINGS:
		if entry[4] > 0.0:
			_claim(Vector2(entry[1], entry[2]), entry[3], Vector2(entry[4], entry[5] * 0.5))

	for prop in PROPS:
		put(prop[0], spot(prop[1], prop[2]), turned(prop[3]))

	for tree in TREES:
		put(tree[0], spot(tree[1], tree[2]), turned(tree[1] * 7.0))
		put(WildsAlleyParts.FAR_TREES[tree[0]], spot(tree[1], tree[2]), turned(tree[1] * 7.0))


## O terreno de uma construção: a frente em (x, z), virada para `degrees`.
func _claim(front: Vector2, degrees: float, half: Vector2) -> void:
	var facing: Vector2 = WildsPlaceSink.facing(turned(degrees))
	var door: Vector2 = spot(front.x, front.y)

	houses.append(WildsPlaceLot.new(door - facing * half.y, facing, half))
