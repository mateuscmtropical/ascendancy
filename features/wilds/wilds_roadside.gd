class_name WildsRoadside
extends RefCounted
## A relva na beira da estrada: rasteira onde se pisa, com a borda desfiada, e subindo até a altura
## dela em VERGE_WIDTH metros. Longe da vila sobra um fio baixo entre os dois sulcos das rodas.

const VERGE_WIDTH: float = 2.2
const VERGE_HEIGHT: float = 0.3
const VERGE_RAGGEDNESS: float = 0.7
const STRIP_FROM: float = 40.0
const STRIP_HALF_WIDTH: float = 0.4
const STRIP_HEIGHT: float = 0.32
## Quanto da altura do campo tem a relva dentro de uma vila (número do Claude).
const LAWN_HEIGHT: float = 0.45
## O alfa do chão (quanto é terra) em que a cor dele deixa de valer para a relva: começo e fim.
const BARE: Vector2 = Vector2(0.02, 0.2)
## Do meio do ladrilho de relva até onde a beira de uma estrada ainda o alcança.
const TILE_REACH: float = WildsGrass.TILE_SIZE * 0.71 + VERGE_WIDTH + VERGE_RAGGEDNESS


## O mapa das estradas, se alguma passa perto do ladrilho de relva com esse canto.
static func map_near(clearing: WildsClearing, corner: Vector2) -> WildsRoadMap:
	var middle: Vector2 = corner + Vector2.ONE * WildsGrass.TILE_SIZE / 2.0

	var town: WildsPlaceLayout

	if clearing == null or not clearing.is_road(middle.x, middle.y, TILE_REACH):
		return null

	town = clearing.pads.street_layout(middle, TILE_REACH)

	if town != null:
		return town.street_map

	if clearing.trails != null and clearing.trails.is_on_trail(middle.x, middle.y, TILE_REACH):
		return clearing.trails

	return clearing.road_map


## O gramado aparado de cidade ou vila que cobre o ladrilho de relva com esse canto.
static func lawn_near(clearing: WildsClearing, corner: Vector2) -> Rect2:
	var middle: Vector2 = corner + Vector2.ONE * WildsGrass.TILE_SIZE / 2.0

	return Rect2() if clearing == null else clearing.pads.lawn_at(middle)


## O pátio pisado de um portão que manda no ladrilho de relva com esse canto (null sem um).
static func yard_near(clearing: WildsClearing, corner: Vector2) -> WornYard:
	var tile: Rect2 = Rect2(corner, Vector2.ONE * WildsGrass.TILE_SIZE)

	return null if clearing == null else clearing.pads.yard_near(tile)


## A relva pode nascer em volta desse vértice do chão (alpha: quanto ele é terra, areia ou água).
## Onde há um pátio pisado, a terra e as paredes dele são assunto de cada tufo.
static func is_turf(clearing: WildsClearing, yard: WornYard, spot: Vector2, alpha: float) -> bool:
	if yard != null:
		return alpha < WildsGrass.SHORE_LIMIT or yard.is_own_soil(spot, alpha)

	return (
		alpha < WildsGrass.SHORE_LIMIT
		and (clearing == null or not clearing.is_built(spot.x, spot.y))
	)


## Quanto da altura o tufo tem (0 = não nasce). road_spot: WildsRoadMap.spot_at; draw: o sorteio
## dele.
static func tuft_height(road_spot: Vector3, draw: float) -> float:
	var edge: float = road_spot.x + (draw - 0.5) * VERGE_RAGGEDNESS
	var is_between_ruts: bool = (
		road_spot.z > STRIP_FROM and absf(road_spot.y) < STRIP_HALF_WIDTH * (0.5 + draw)
	)

	if edge <= 0.0:
		return STRIP_HEIGHT if is_between_ruts and road_spot.x < -1.0 else 0.0

	return lerpf(VERGE_HEIGHT, 1.0, smoothstep(0.0, VERGE_WIDTH, edge))


## A cor da relva que nasce num vértice do chão: sem a da terra batida e da areia, que vai no alfa
## dele. O ladrilho leva a cor de quatro cantos só: um canto numa trilha avermelhava 16 m de relva.
static func tuft_tint(
	clearing: WildsClearing, spot: Vector2, ground: Color, yard: WornYard = null
) -> Color:
	var bare: float = smoothstep(BARE.x, BARE.y, ground.a)

	if yard != null:
		return yard.grass_at(spot, ground.lerp(WildsChunkBuilder.MEADOW_GRASS, bare))

	if clearing != null and clearing.pads.earth_share(spot.x, spot.y) > 0.0:
		return WildsChunkBuilder.MEADOW_GRASS

	if clearing != null and clearing.trails != null and FarmBelts.is_straw(spot.x, spot.y):
		return ground

	# A cor da flor e a da horta também não são da relva.
	if clearing != null and clearing.trails != null and FarmBelts.is_dyed(spot.x, spot.y):
		return WildsChunkBuilder.MEADOW_GRASS

	return Color(ground.lerp(WildsChunkBuilder.MEADOW_GRASS, bare), ground.a)
