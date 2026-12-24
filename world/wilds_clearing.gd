class_name WildsClearing
extends RefCounted
## Clareira achatada no mundo gerado para encaixar uma vila fixa (ou outra área construída) sem
## degrau: dentro dos retângulos da pegada (`footprint_rects`) o chão fica exatamente na altura
## `ground_height`; em volta deles há um anel suave de `blend_width` metros que devolve o relevo
## natural com inclinação zero nas duas bordas. Nenhuma planta, bicho, rio, lago ou vila gerada
## nasce dentro da pegada + anel.
##
## Campo aberto (`open_rects`) é achatado igual, mas o chão continua sendo o do mundo: tem grama e
## miudeza, abre cratera e pega fogo, e as árvores chegam perto dele (campo de ruínas).
##
## Os retângulos de recorte (`cutout_rects`) marcam onde a cena fixa já fornece o próprio chão e
## colisão (cidade murada): pedaços 100% cobertos por um recorte nem são carregados, e pedaços de
## borda não emitem triângulos ali.

## Constantes derivadas do plano da vila inicial em tools_src/build_hub_scene.py:
## CITY_MIN=(-102,-96), CITY_MAX=(102,88), TOWN_WALL_THICKNESS=1.2, STREET_DROP=0.12,
## FARM_FIELDS=(103.2, 150, -46, 46), RUINS_FIELD=(200, 0).
const HUB_GROUND_HEIGHT: float = -0.12
const HUB_BLEND_WIDTH: float = 60.0
## O gramado claro da vila some entre estes metros fora da pegada, e a beira dele e a da mata vão e
## vêm por WANDER metros: com a distância pura a vila ganhava uma moldura quadrada.
const LAWN: Vector2 = Vector2(4.0, 30.0)
const WANDER: float = 9.0
## O relevo volta ao natural em blend_width vezes isto: a encosta ao sul caía em cima das casas de
## fora do muro.
const GROUND_RING: float = 1.9
## Distâncias fora da pegada a partir das quais nascem arbustos/flores e árvores no anel.
const FLORA_BUSH_START: float = 15.0
const FLORA_TREE_START: float = 30.0
## Em volta do campo aberto a flora começa este tanto mais perto que em volta da vila.
const OPEN_FLORA_ADVANCE: float = 26.0
const HUB_CITY_FOOTPRINT: Rect2 = Rect2(-108.0, -102.0, 216.0, 196.0)
const HUB_FARM_FOOTPRINT: Rect2 = Rect2(102.0, -52.0, 54.0, 104.0)
const HUB_RUINS_FIELD: Rect2 = Rect2(150.0, -28.0, 78.0, 56.0)
## O muro fica do lado de fora do recorte; a relva começa a esta distância dele.
const WALL_FOOT: float = 1.5
## Recortes com bordas em múltiplos de WildsChunk.CELL (2 m): emenda sem fresta nem z-fighting.
const HUB_CITY_CUTOUT: Rect2 = Rect2(-102.0, -96.0, 204.0, 184.0)

## Fora do muro, o que a cena fixa pousa em volta dos portões da avenida (alas, barris, banco e
## caixas: GATE_WINGS e GATE_ROADSIDE de tools_src/build_hub_scene.py). Ele não desce com o chão.
const HUB_GATES: Array[Rect2] = [Rect2(-110.0, -72.0, 8.0, 30.0), Rect2(102.0, -72.0, 8.0, 26.0)]

var footprint_rects: Array[Rect2] = []
var open_rects: Array[Rect2] = []
var cutout_rects: Array[Rect2] = []
var gate_rects: Array[Rect2] = []
var ground_height: float = 0.0
var blend_width: float = HUB_BLEND_WIDTH
var roads: WildsRoads
## As estradas na grade que o shader do chão e a relva leem (null sem estradas).
var road_map: WildsRoadMap
## As casas, hortas e árvores do lado de fora do muro da vila inicial (null sem elas).
var outskirts: TownOutskirts
## As estradas que ligam os lugares do andar (null onde não foram traçadas); o WildsTerrain põe na
## cópia dele, como os pads.
var trails: WildsTrails
## Os chãos achatados dos lugares do plano do andar (cidades, postos, acampamentos), cada um com a
## própria altura. Vazio na clareira que o andar dá; o WildsTerrain mede os dele numa cópia
## da clareira (as alturas dependem da semente, e a mesma clareira serve a vários relevos).
var pads: WildsPads = WildsPads.new()

## O que é construído de verdade na pegada: o recorte murado ou, sem recorte, o retângulo inteiro.
var _built_rects: Array[Rect2] = []


func _init(
	footprints: Array[Rect2],
	target_height: float,
	ring_width: float = HUB_BLEND_WIDTH,
	cutouts: Array[Rect2] = [],
	clearing_roads: WildsRoads = null,
	open_fields: Array[Rect2] = []
) -> void:
	footprint_rects = footprints
	ground_height = target_height
	blend_width = ring_width
	cutout_rects = cutouts
	roads = clearing_roads
	open_rects = open_fields
	_built_rects.assign(footprint_rects.map(_built_part_of))

	if roads != null and roads.road_count() > 0:
		road_map = WildsRoadMap.measure(roads)


## Clareira padrão da vila inicial (muros, lavouras além do muro leste, ruínas e estradas).
static func hub_default() -> WildsClearing:
	var footprints: Array[Rect2] = [HUB_CITY_FOOTPRINT, HUB_FARM_FOOTPRINT]
	var open_fields: Array[Rect2] = [HUB_RUINS_FIELD]
	var cutouts: Array[Rect2] = [HUB_CITY_CUTOUT]
	var hub_roads: WildsRoads = WildsRoads.hub_default()
	var hub: WildsClearing = WildsClearing.new(
		footprints, HUB_GROUND_HEIGHT, HUB_BLEND_WIDTH, cutouts, hub_roads, open_fields
	)

	hub.gate_rects = HUB_GATES
	hub.outskirts = TownOutskirts.new(hub.road_map)

	return hub


## Distância euclidiana do ponto (x, z) até o chão achatado (0 dentro da vila ou do campo aberto).
func distance_to_footprint(x: float, z: float) -> float:
	return minf(distance_to_town(x, z), _nearest_of(open_rects, x, z))


## Distância até a vila e as lavouras, sem contar o campo aberto.
func distance_to_town(x: float, z: float) -> float:
	return _nearest_of(footprint_rects, x, z)


## 0 dentro da pegada, 1 fora do anel de mistura, transição suave com inclinação zero nas bordas.
func wilds_share(x: float, z: float) -> float:
	return _ring_share(distance_to_footprint(x, z))


## Como wilds_share, mas o campo aberto já é mundo (cor da relva).
func share_beyond_town(x: float, z: float) -> float:
	return smoothstep(LAWN.x, LAWN.y, distance_to_town(x, z) + _wander(x, z))


## Mistura a altura natural com `ground_height` conforme a distância até a pegada. trail_share:
## quanto a estrada do andar aplaina o chão ali (0 na margem de um rio, que ela não pode rebaixar).
func blend_height(x: float, z: float, natural_height: float, trail_share: float = 1.0) -> float:
	var share: float = smoothstep(0.0, blend_width * GROUND_RING, distance_to_footprint(x, z))
	var trodden: float = natural_height

	if trails != null and trail_share > 0.0:
		trodden = lerpf(natural_height, trails.graded(x, z, natural_height), trail_share)

	return pads.blend_height(x, z, lerpf(ground_height, trodden, share))


## Fração da densidade normal de flora a partir de `start_distance` fora da pegada até o anel.
func flora_share(x: float, z: float, start_distance: float) -> float:
	var distance: float = _flora_distance(x, z)

	if distance < start_distance:
		return 0.0

	if blend_width <= start_distance:
		return pads.flora_share(x, z)

	return smoothstep(start_distance, blend_width, distance) * pads.flora_share(x, z)


## Verdadeiro quando o retângulo inteiro fica antes do início da flora (nenhuma espécie nasce ali).
func is_area_without_flora(area: Rect2) -> bool:
	return is_area_in_town(area, FLORA_BUSH_START) or pads.is_area_bare(area)


## Participação da estrada de terra no ponto (0 fora, 1 no miolo da pista).
func road_share(x: float, z: float) -> float:
	var share: float = 0.0 if roads == null else roads.share_at(x, z)

	if trails == null:
		return share

	return maxf(share, 1.0 - smoothstep(0.0, WildsRoads.EDGE_BLEND_WIDTH, trails.spot_at(x, z).x))


## Verdadeiro quando o ponto cai sobre uma estrada da vila ou rua de um lugar (+ folga opcional).
func is_road(x: float, z: float, extra_margin: float = 0.0) -> bool:
	var is_on_dirt: bool = roads != null and roads.is_on_road(x, z, extra_margin)

	if is_on_dirt or pads.is_street(x, z, extra_margin):
		return true

	return trails != null and trails.is_on_trail(x, z, extra_margin)


## Verdadeiro quando o ponto cai dentro da pegada + anel de mistura (+ folga opcional).
func is_excluded(x: float, z: float, extra_margin: float = 0.0) -> bool:
	var limit: float = blend_width + extra_margin

	return distance_to_footprint(x, z) < limit or pads.distance_to_clear(x, z) <= extra_margin


## Verdadeiro quando o ponto está a menos de margin da vila (o campo aberto não conta).
func is_in_town(x: float, z: float, margin: float = 0.0) -> bool:
	return distance_to_town(x, z) < margin


## Verdadeiro quando o retângulo inteiro está coberto por um mesmo retângulo da pegada + alcance.
func is_area_excluded(area: Rect2, extra_margin: float = 0.0) -> bool:
	return (
		_is_area_covered(area, footprint_rects + open_rects, blend_width + extra_margin)
		or pads.covers_area(area, extra_margin)
	)


## O mesmo para a vila + margin, sem o campo aberto.
func is_area_in_town(area: Rect2, margin: float) -> bool:
	return _is_area_covered(area, footprint_rects, margin)


## Verdadeiro sobre as construções e o pé do muro: a relva do mundo encosta até ali.
func is_built(x: float, z: float) -> bool:
	if outskirts != null and outskirts.is_house_ground(x, z):
		return true

	return _nearest_of(_built_rects, x, z) < WALL_FOOT or pads.is_built(x, z)


## Distância (x, z) até onde o chão não pode mudar (WildsTownEdge.kept_rects); 0 ou menos lá dentro.
func distance_to_kept(x: float, z: float) -> float:
	return minf(_nearest_of(_built_rects, x, z) - WALL_FOOT, _nearest_of(gate_rects, x, z))


## Os retângulos sem grama do mundo: o chão das cenas fixas e o pé do muro delas.
func built_rects() -> Array[Rect2]:
	var grown: Array[Rect2] = []

	grown.assign(_built_rects.map(func(rect: Rect2) -> Rect2: return rect.grow(WALL_FOOT)))

	return grown


func is_area_built(area: Rect2) -> bool:
	return _is_area_covered(area, _built_rects, WALL_FOOT) or pads.is_area_built(area)


## Verdadeiro quando o ponto cai dentro de um recorte onde o hub fornece o próprio chão.
func is_in_cutout(x: float, z: float) -> bool:
	var point: Vector2 = Vector2(x, z)

	for cutout in cutout_rects:
		if cutout.has_point(point):
			return true

	return false


## Verdadeiro no interior estrito de um recorte (a borda fica intacta para emendar colisão).
func is_strictly_in_cutout(x: float, z: float) -> bool:
	for cutout in cutout_rects:
		var inside_x: bool = x > cutout.position.x and x < cutout.end.x
		var inside_z: bool = z > cutout.position.y and z < cutout.end.y

		if inside_x and inside_z:
			return true

	return false


## Verdadeiro quando o retângulo inteiro fica escondido sob um recorte (pedaço nem é carregado).
func is_area_hidden(area: Rect2) -> bool:
	for cutout in cutout_rects:
		if cutout.encloses(area):
			return true

	return false


func _built_part_of(footprint: Rect2) -> Rect2:
	for cutout in cutout_rects:
		if footprint.encloses(cutout):
			return cutout

	return footprint


func _ring_share(distance: float) -> float:
	if distance <= 0.0:
		return 0.0

	if blend_width <= 0.0:
		return 1.0

	return smoothstep(0.0, blend_width, distance)


## Distância que vale para a flora: nada nasce dentro do campo aberto, mas perto dele já nasce.
func _flora_distance(x: float, z: float) -> float:
	var to_open: float = _nearest_of(open_rects, x, z)

	if to_open <= 0.0:
		return 0.0

	var to_town: float = distance_to_town(x, z)

	# Encostada na vila a conta é a de sempre: nada nasce antes da hora.
	to_town += _wander(x, z) * smoothstep(FLORA_BUSH_START, FLORA_TREE_START, to_town)

	return minf(to_town, to_open + OPEN_FLORA_ADVANCE)


## De -WANDER a WANDER, em curvas largas.
static func _wander(x: float, z: float) -> float:
	return WANDER * sin(x * 0.047 + 1.9 * sin(z * 0.031)) * cos(z * 0.053 + 1.3 * sin(x * 0.027))


static func _nearest_of(rects: Array[Rect2], x: float, z: float) -> float:
	var point: Vector2 = Vector2(x, z)
	var nearest: float = INF

	for rectangle in rects:
		nearest = minf(nearest, _distance_to_rect(point, rectangle))

	return nearest


static func _is_area_covered(area: Rect2, rects: Array[Rect2], limit: float) -> bool:
	for rectangle in rects:
		if _is_area_within_rect_reach(area, rectangle, limit):
			return true

	return false


static func _distance_to_rect(point: Vector2, rectangle: Rect2) -> float:
	var below_x: float = maxf(rectangle.position.x - point.x, 0.0)
	var delta_x: float = maxf(below_x, point.x - rectangle.end.x)
	var below_z: float = maxf(rectangle.position.y - point.y, 0.0)
	var delta_z: float = maxf(below_z, point.y - rectangle.end.y)

	return Vector2(delta_x, delta_z).length()


## A soma de Minkowski de um retângulo com um disco é convexa, então basta testar os 4 cantos.
static func _is_area_within_rect_reach(area: Rect2, footprint: Rect2, limit: float) -> bool:
	var top_left: Vector2 = area.position
	var top_right: Vector2 = Vector2(area.end.x, area.position.y)
	var bottom_left: Vector2 = Vector2(area.position.x, area.end.y)
	var bottom_right: Vector2 = area.end
	var corners: Array[Vector2] = [top_left, top_right, bottom_left, bottom_right]

	for corner in corners:
		if _distance_to_rect(corner, footprint) >= limit:
			return false

	return true
