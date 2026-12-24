class_name WildsSpireLayout
extends WildsPlaceLayout
## O chão de Spirewick: gramado aparado com as ruas em roda da Agulha. O muro é redondo e as casas
## ficam ou dentro dele ou bem do lado de fora; as casas são achadas por uma grade, porque a relva
## pergunta por elas em cada ponto. Quem desenha é WildsSpirePlan.

const CELL: float = 16.0
## Até onde a distância a uma casa é medida; mais longe é INF.
const REACH: float = 8.0
## Metros do meio do muro que nenhuma casa toma.
const WALL_CLEAR: float = 4.0

## Meio do muro redondo.
var wall_radius: float = 0.0
## Onde fica o vidro de cada poste, na ordem em que acendem: do largo para fora.
var lamps: PackedVector2Array = PackedVector2Array()
## As bancas do mercado: x, z e giro de quem vende.
var stalls: Array[Vector3] = []

var _near: Dictionary[Vector2i, Array] = {}
var _by_chunk: Dictionary[Vector2i, Array] = {}


func fits(lot: WildsPlaceLot, gap: float) -> bool:
	var grown: WildsPlaceLot = lot.grown(gap)
	var inside: Rect2 = place.core().grow(-1.0)

	for point in lot.outline():
		if not inside.has_point(point) or street_distance(point) < STREET_MARGIN:
			return false

		if absf(point.distance_to(place.center) - wall_radius) < WALL_CLEAR:
			return false

	return not (houses + yards).any(grown.overlaps)


func put_house(part: int, front: Vector2, facing: Vector2, gap: float) -> bool:
	if not super(part, front, facing, gap):
		return false

	var lot: WildsPlaceLot = houses.back()
	var reach: float = lot.half.length() + REACH
	var first: Vector2i = _cell_of(lot.center - Vector2.ONE * reach)
	var last: Vector2i = _cell_of(lot.center + Vector2.ONE * reach)

	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			_near.get_or_add(Vector2i(x, y), []).append(lot)

	return true


func house_distance(spot: Vector2) -> float:
	var nearest: float = INF

	for lot: WildsPlaceLot in _near.get(_cell_of(spot), []):
		nearest = minf(nearest, lot.distance_to(spot))

	return nearest if nearest < REACH else INF


## Separa as peças por pedaço do mundo, uma vez, no fim do desenho: são milhares.
func sort_by_chunk() -> void:
	for piece in pieces:
		_by_chunk.get_or_add(_chunk_of(piece[1]), [[], []])[0].append(piece)

	for plant in plants:
		_by_chunk.get_or_add(_chunk_of(plant[1]), [[], []])[1].append(plant)


func fill(sink: WildsPlaceSink) -> void:
	var found: Array = _by_chunk.get(sink.chunk.coords, [[], []])

	sink.chunk.street_map = street_map
	found[0].map(sink.put_planned)
	found[1].map(sink.plant)


static func _chunk_of(spot: Vector2) -> Vector2i:
	return Vector2i((spot / WildsChunk.SIZE).floor())


static func _cell_of(spot: Vector2) -> Vector2i:
	return Vector2i((spot / CELL).floor())
