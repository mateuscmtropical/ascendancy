class_name WildsPlaceProbe
extends RefCounted
## Ajuda dos testes dos lugares do plano: monta os pedaços que um lugar toca e devolve as peças
## dele em coordenadas do mundo.

const FLOATS: int = WildsChunk.TRANSFORM_FLOATS
const ROCKS: Array[int] = [
	WildsOutlawParts.Part.ROCK_LONG,
	WildsOutlawParts.Part.ROCK_SHORT,
	WildsOutlawParts.Part.ROCK_TOWER,
	WildsOutlawParts.Part.ROCK_SLAB,
]
## De quantos em quantos graus se olha o morro atrás de uma pedra, para cada lado dela.
const HILL_SWEEP: Array[float] = [-15.0, 0.0, 15.0]

var terrain: WildsTerrain
var chunks: Array[WildsChunk] = []


func _init(of_terrain: WildsTerrain, place: WildsPlace) -> void:
	var core: Rect2 = place.core().grow(WildsPlacePlan.reach_of(place))
	var first: Vector2i = Vector2i((core.position / WildsChunk.SIZE).floor())
	var last: Vector2i = Vector2i((core.end / WildsChunk.SIZE).floor())
	var span: Vector2i = last - first + Vector2i.ONE

	terrain = of_terrain

	for index in span.x * span.y:
		@warning_ignore("integer_division")
		var coords: Vector2i = first + Vector2i(index % span.x, index / span.x)

		chunks.append(WildsChunkBuilder.build(terrain, coords))


static func place_of(terrain: WildsTerrain, kind: WildsPlace.Kind) -> WildsPlace:
	for place in terrain.clearing.pads.places:
		if place.kind == kind:
			return place

	return null


## Quanto o chão desenhado sobe atrás de `spot`, na direção que vai do meio do lugar a ele.
static func rise_behind(terrain: WildsTerrain, place: WildsPlace, spot: Vector2) -> float:
	var way: Vector2 = (spot - place.center).normalized()
	var rise: float = -INF

	for degrees in HILL_SWEEP:
		var far: Vector2 = (
			place.center
			+ way.rotated(deg_to_rad(degrees)) * (place.core_half + WildsPlace.HILL_REACH)
		)

		rise = maxf(rise, terrain.height_at(far.x, far.y) - place.floor_at(far.x, far.y))

	return rise


## As peças `part` do lugar: Transform3D no mundo de cada uma.
func pieces(part: int) -> Array[Transform3D]:
	var found: Array[Transform3D] = []

	for chunk in chunks:
		_collect(chunk, chunk.places.get(part, PackedFloat32Array()), found)

	return found


func count(part: int) -> int:
	return pieces(part).size()


## Pontos (x, z do mundo) de todas as plantas e pedras dos pedaços.
func flora_spots() -> Array[Vector2]:
	var found: Array[Transform3D] = []
	var spots: Array[Vector2] = []

	for chunk in chunks:
		for key: int in chunk.flora:
			_collect(chunk, chunk.flora[key], found)

	spots.assign(
		found.map(func(at: Transform3D) -> Vector2: return Vector2(at.origin.x, at.origin.z))
	)

	return spots


## Quantos metros de cada lado do retângulo ficam sem nenhuma das peças dadas por cima (as peças
## têm o comprimento no eixo X delas). Devolve um número por lado, na ordem de WildsPlaceWall.SIDES.
static func open_meters(rect: Rect2, wall_pieces: Array[Transform3D]) -> Array[int]:
	var open: Array[int] = []
	var length: int = roundi(rect.size.x)
	var covered: Dictionary[int, bool] = {}

	for piece in wall_pieces:
		_cover(rect, piece, covered)

	for side in WildsPlaceWall.SIDES.size():
		var missing: Array = range(length).filter(
			func(meter: int) -> bool: return not covered.has(side * 100000 + meter)
		)

		open.append(missing.size())

	return open


static func _cover(rect: Rect2, piece: Transform3D, covered: Dictionary[int, bool]) -> void:
	var middle: Vector2 = Vector2(piece.origin.x, piece.origin.z)
	var half: float = piece.basis.get_scale().x * 0.5
	var side: int = _side_of(rect, middle)
	var along: Vector2 = WildsPlaceWall.SIDES[side]["along"]
	var corner: Vector2 = WildsPlaceWall._corner_of(rect, side)
	var at: float = (middle - corner).dot(along)

	for meter in range(floori(at - half + 0.5), ceili(at + half - 0.5)):
		covered[side * 100000 + meter] = true


## O lado do retângulo em cuja linha o ponto está (o mais perto).
static func _side_of(rect: Rect2, point: Vector2) -> int:
	var gaps: Array[float] = [
		absf(point.y - rect.position.y),
		absf(point.x - rect.end.x),
		absf(point.y - rect.end.y),
		absf(point.x - rect.position.x),
	]

	return gaps.find(gaps.min())


func _collect(chunk: WildsChunk, transforms: PackedFloat32Array, found: Array[Transform3D]) -> void:
	var origin: Vector3 = chunk.origin()

	@warning_ignore("integer_division")
	for index in transforms.size() / FLOATS:
		var at: Transform3D = WildsPlaceView._transform_at(transforms, index)

		at.origin += origin
		found.append(at)
