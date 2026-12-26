class_name WildsPlaceTown
extends RefCounted
## Cidade murada: muro de pedra com torres e um portão em cada lado, e dentro dele quarteirões
## numa grade (BLOCK_PITCH). Cada pedaço só gera os quarteirões que toca; o sorteio de cada um sai
## do índice dele, então o quarteirão é o mesmo em todo pedaço que o cruza. No meio fica o largo
## com o que é só daquela cidade (GlassworksSite), e em volta do largo as casas maiores dela.
## Nenhum marco da cidade inicial se repete aqui: ordem do dono, cada lugar tem os seus.
## Sem ruas nem calçamento: o vão entre os quarteirões é terra batida. A cidade grande usa a mesma
## grade, o muro, o largo e as lojas, mas os quarteirões dela são os de WildsHavenPlan.

const WALL_INSET: float = 4.0
const WALL_HEIGHT: float = 8.0
const GATE_GAP: float = 22.4
const TOWER_SPACING: float = 90.0
## Quarteirão + rua, e a largura da rua.
const BLOCK_PITCH: float = 56.0
const STREET: float = 12.0
## Folga do muro até o primeiro quarteirão.
const WALL_LANE: float = 14.0
const HOUSE_GAP: Vector2 = Vector2(0.6, 2.4)
## Paleta de casas por tipo de cidade (4 a 5 modelos: cada modelo são 5 malhas por pedaço).
const PALETTE_BY_KIND: Dictionary[WildsPlace.Kind, Array] = {
	WildsPlace.Kind.CITY_MEDIUM:
	[
		WildsPlaceParts.Part.HOUSE_SOBRADO_8,
		WildsPlaceParts.Part.HOUSE_MEDITERRANEA,
		WildsPlaceParts.Part.HOUSE_ARTDECO,
		WildsPlaceParts.Part.HOUSE_CHALE,
		WildsPlaceParts.Part.HOUSE_TERREA,
	],
}
const SHOPS: Array[int] = [
	WildsHavenParts.Part.INN,
	WildsHavenParts.Part.GLASS_SHOP,
	WildsHavenParts.Part.CLOCK_HOUSE,
	WildsHavenParts.Part.GATE_INN,
	WildsHavenParts.Part.WELL_HOUSE,
]
const SHOP_PITCH: float = 26.0
## Lado do largo em quarteirões (par, como a grade: as ruas do meio cruzam nele).
const SQUARE_BLOCKS: int = 2
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)
]


static func fill_city(sink: WildsPlaceSink) -> void:
	var place: WildsPlace = sink.place
	var side: int = blocks_per_side(place)
	var reach: Rect2 = sink.area.grow(WildsPlacePlan.REACH)

	if place.layout is WildsSpireLayout:
		(place.layout as WildsSpireLayout).fill(sink)

		return

	WildsPlaceWall.fill(sink, wall_of(place))

	if place.layout is WildsHavenLayout:
		(place.layout as WildsHavenLayout).fill(sink)

		return

	for index in side * side:
		@warning_ignore("integer_division")
		var block: Vector2i = Vector2i(index % side, index / side)

		if block_rect(place, block).intersects(reach):
			_fill_block(sink, block)


static func wall_of(place: WildsPlace) -> WildsPlaceWall.Spec:
	var spec: WildsPlaceWall.Spec = WildsPlaceWall.Spec.new()

	spec.rect = place.core().grow(-WALL_INSET)
	spec.style = WildsPlaceWall.Style.STONE
	spec.thickness = 2.4
	spec.height = WALL_HEIGHT
	spec.piece_length = 10.0
	spec.gates.assign(DIRECTIONS.map(func(way: Vector2i) -> Vector2: return Vector2(way)))
	spec.gate_gap = GATE_GAP
	spec.gate_part = WildsPlaceParts.Part.GLASS_GATE
	spec.tower_part = WildsPlaceParts.Part.GLASS_TOWER
	spec.tower_every = TOWER_SPACING

	if place.layout is WildsHavenLayout:
		spec.is_taken = (place.layout as WildsHavenLayout).has_own_wall_at

	return spec


## Sempre par: a rua do meio sai de cada portão e chega ao largo.
static func blocks_per_side(place: WildsPlace) -> int:
	var inner: float = (place.core_half - WALL_INSET - WALL_LANE) * 2.0 + STREET
	var pairs: int = floori(inner / (BLOCK_PITCH * 2.0))

	return maxi(pairs * 2, 2)


## O chão construído do quarteirão (sem a rua em volta).
static func block_rect(place: WildsPlace, block: Vector2i) -> Rect2:
	var side: int = blocks_per_side(place)
	var span: float = side * BLOCK_PITCH - STREET
	var corner: Vector2 = place.center - Vector2.ONE * span * 0.5 + Vector2(block) * BLOCK_PITCH

	return Rect2(corner, Vector2.ONE * (BLOCK_PITCH - STREET))


## Os quarteirões do meio que viram o largo.
static func square_blocks(place: WildsPlace) -> Rect2i:
	var side: int = blocks_per_side(place)
	var size: int = mini(SQUARE_BLOCKS, side)

	@warning_ignore("integer_division")
	return Rect2i(Vector2i.ONE * ((side - size) / 2), Vector2i.ONE * size)


static func square_rect(place: WildsPlace) -> Rect2:
	var blocks: Rect2i = square_blocks(place)
	var first: Rect2 = block_rect(place, blocks.position)

	return first.merge(block_rect(place, blocks.end - Vector2i.ONE))


## Quarteirão comum: duas fileiras de casas de costas uma para a outra, de frente para as ruas de
## um eixo (o eixo alterna de quarteirão em quarteirão). Vizinho do largo: lojas viradas para ele.
static func _fill_block(sink: WildsPlaceSink, block: Vector2i) -> void:
	var place: WildsPlace = sink.place
	var square: Rect2i = square_blocks(place)
	var rect: Rect2 = block_rect(place, block)
	var toward_square: Vector2i = _way_to_square(block, square)
	var out: Vector2 = Vector2(0.0, 1.0) if (block.x + block.y) % 2 == 0 else Vector2(1.0, 0.0)

	if not is_common(place, block):
		return

	if toward_square != Vector2i.ZERO:
		_row_of_shops(sink, rect, Vector2(toward_square), block)
		_row_of_houses(sink, rect, -Vector2(toward_square), block, 1)

		return

	_row_of_houses(sink, rect, out, block, 0)
	_row_of_houses(sink, rect, -out, block, 1)


## Quarteirão de casas: nem o largo nem a bolsa do vidro o tomam.
static func is_common(place: WildsPlace, block: Vector2i) -> bool:
	return not square_blocks(place).has_point(block) and not _holds_exchange(place, block)


static func way_to_square(place: WildsPlace, block: Vector2i) -> Vector2:
	return Vector2(_way_to_square(block, square_blocks(place)))


## Para onde fica o largo se o quarteirão encosta nele por um lado (ZERO se não encosta).
static func _way_to_square(block: Vector2i, square: Rect2i) -> Vector2i:
	for way in DIRECTIONS:
		if square.has_point(block + way) and not square.has_point(block):
			return way

	return Vector2i.ZERO


## Na cidade grande a bolsa do vidro (GlassworksSite) toma os quarteirões logo ao sul do largo.
static func _holds_exchange(place: WildsPlace, block: Vector2i) -> bool:
	var square: Rect2i = square_blocks(place)
	var is_below: bool = block.y == square.end.y and block.x >= square.position.x

	return place.kind == WildsPlace.Kind.CITY_BIG and is_below and block.x < square.end.x


## Casas lado a lado na borda do quarteirão virada para `out`, com vãos sorteados.
static func _row_of_houses(
	sink: WildsPlaceSink, rect: Rect2, out: Vector2, block: Vector2i, row: int
) -> void:
	var random: RandomNumberGenerator = sink.random_for(block.x, block.y, 100 + row)
	var palette: Array = PALETTE_BY_KIND[sink.place.kind]
	var along: Vector2 = out.orthogonal().abs()
	var length: float = rect.size.x
	var front: Vector2 = rect.get_center() + out * rect.size.y * 0.5 - along * length * 0.5
	var yaw: float = WildsPlaceSink.yaw_toward(out)
	var cursor: float = random.randf_range(0.0, HOUSE_GAP.y)
	var part: int = palette[random.randi() % palette.size()]

	while cursor + WildsPlaceParts.size_of(part).x <= length:
		var width: float = WildsPlaceParts.size_of(part).x

		sink.put_house(part, front + along * (cursor + width * 0.5), yaw)
		cursor += width + random.randf_range(HOUSE_GAP.x, HOUSE_GAP.y)
		part = palette[random.randi() % palette.size()]


static func _row_of_shops(sink: WildsPlaceSink, rect: Rect2, out: Vector2, block: Vector2i) -> void:
	for shop: Array in shops_of(rect, out, block):
		sink.put_house(shop[0], shop[1], shop[2])


## Duas lojas na borda do quarteirão virada para o largo: [peça, meio da fachada, giro].
static func shops_of(rect: Rect2, out: Vector2, block: Vector2i) -> Array[Array]:
	var along: Vector2 = out.orthogonal().abs()
	var front: Vector2 = rect.get_center() + out * rect.size.y * 0.5
	var first: int = posmod(block.x * 3 + block.y * 5, SHOPS.size())
	var yaw: float = WildsPlaceSink.yaw_toward(out)

	return [
		[SHOPS[first], front - along * SHOP_PITCH * 0.42, yaw],
		[SHOPS[(first + 1) % SHOPS.size()], front + along * SHOP_PITCH * 0.42, yaw],
	]
