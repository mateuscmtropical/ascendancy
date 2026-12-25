class_name WildsHavenPlan
extends RefCounted
## Os quarteirões da cidade grande em volta da rua de Glasshaven: a mesma grade de WildsPlaceTown,
## com rua calçada em cada vão, casas da rua (WildsHavenParts) nos quatro lados de cada quarteirão,
## becos (WildsHavenAlleys) que entram no quintal do meio (WildsHavenYards) e, aqui e ali, uma
## pracinha de feira. As duas ruas do meio, que vão dos portões ao largo, são mais largas e têm
## calçada.
## Nada depende do relevo nem da semente do mundo: planeja-se uma vez e depois só se lê. Medidas,
## quantidades e sorteios são números do Claude, o dono não escolheu nenhum.

const SALT: int = 7717
## Metade da pista: rua comum, avenida do meio e o caminho de terra ao pé do muro.
const STREET_HALF: float = 4.0
const AVENUE_HALF: float = 5.5
const WALL_LANE_HALF: float = 3.0
## Do meio do caminho ao muro.
const WALL_LANE_INSET: float = 10.0
## Folga entre o trecho feito à mão (o morro dele) e o quarteirão mais perto.
const CLEAR_OF_HILL: float = 6.0
## Quarteirão cortado por ele: menor que isso, fica gramado.
const LEAST_SIDE: float = 22.0
const LEAST_GAP: float = 0.7
const DEEPEST_HOUSE: float = 7.6
## Uma pracinha a cada tantos quarteirões, no sorteio.
const MARKET_SHARE: float = 0.14
const MARKET_RADIUS: float = 9.0
const LAMP_STEP: float = 18.0
## O poste fica fora da rua; na avenida, na beira da calçada, longe do toldo das lojas.
const LAMP_OUT: float = 0.35
## Do chão ao meio da lanterna do poste.
const LAMP_GLOW: float = 3.55
const AVENUE_LAMP_IN: float = 1.7
const BUNTING_STEP: float = 28.0
const BUNTING_HEIGHT: float = 5.2
const BUNTING_SIZE: float = 1.3
const LOOK_CELL: float = 32.0
const COMMON: Array[int] = [
	WildsHavenParts.Part.GATE_INN,
	WildsHavenParts.Part.WELL_HOUSE,
	WildsHavenParts.Part.CLOCK_HOUSE,
	WildsHavenParts.Part.WEAVER_HOUSE,
	WildsHavenParts.Part.COTTAGE,
	WildsHavenParts.Part.HILL_HOUSE,
	WildsHavenParts.Part.CHANDLER,
	WildsHavenParts.Part.CORNER_HOUSE,
]
## As que chamam atenção: uma por fileira, no máximo.
const RARE: Array[int] = [WildsHavenParts.Part.INN, WildsHavenParts.Part.GLASS_SHOP]
## As duas ruas do meio são de comércio: das casas delas, tantas têm loja no térreo. A casinha, sem
## lugar para uma, fica nas ruas de trás.
const SHOP_SHARE: float = 0.85
## Da fachada ao meio da avenida, no máximo.
const AVENUE_REACH: float = AVENUE_HALF + 6.0
const DOORSTEP: Array[int] = [
	WildsPlaceParts.Part.FLOWER_TUB,
	WildsPlaceParts.Part.BENCH,
	WildsPlaceParts.Part.BARREL,
	WildsPlaceParts.Part.FLOWER_TUB,
	WildsPlaceParts.Part.CRATE,
	WildsPlaceParts.Part.FLOWER_BED,
]
const STALLS: Array[Array] = [
	[WildsPlaceParts.Part.STALL, WildsPlaceParts.Part.GOODS_FRUIT],
	[WildsPlaceParts.Part.STALL_CART, WildsPlaceParts.Part.GOODS_BREAD],
	[WildsPlaceParts.Part.STALL, WildsPlaceParts.Part.GOODS_CLOTH],
]

static var _drawn: Dictionary[Vector2, WildsHavenPlan] = {}
static var _lock: Mutex = Mutex.new()

var place: WildsPlace
var streets: WildsPlaceStreets = WildsPlaceStreets.new()
var street_map: WildsRoadMap
var houses: Array[WildsPlaceLot] = []
var house_parts: Array[int] = []
## Os postes das duas avenidas, que têm luz de verdade (HavenLamps).
var avenue_lamps: PackedVector2Array = PackedVector2Array()
## Os trechos das duas avenidas e o balcão de cada loja delas (x, z e giro), por onde anda e onde
## para a gente da cidade (HavenCrowd).
var avenues: Array[WildsHavenStreets.Street] = []
var counters: PackedVector3Array = PackedVector3Array()
## O mesmo nas ruas de trás: as ruas, o balcão das lojinhas e as bancas soltas (HavenBackFolk).
var back_streets: Array[WildsHavenStreets.Street] = []
var corner_counters: PackedVector3Array = PackedVector3Array()
var stalls: PackedVector3Array = PackedVector3Array()
var yards: Array[WildsHavenYards.Yard] = []
var square: WildsHavenSquare
## Lanternas e brasas dos becos e quintais: x, metros acima do chão e z (HavenAlleyLights).
var lanterns: PackedVector3Array = PackedVector3Array()
var hearths: PackedVector3Array = PackedVector3Array()
## Bancos ao pé das fachadas (leste, sul, giro).
var seats: PackedVector3Array = PackedVector3Array()

## As peças de cada pedaço do mundo, como em WildsPlaceLayout.pieces.
var _pieces: Dictionary[Vector2i, Array] = {}
## As casas perto de cada célula de LOOK_CELL.
var _near: Dictionary[Vector2i, Array] = {}
var _region: Rect2 = GlasshavenSite.region()
## O quintal do quarteirão que está sendo desenhado.
var _yard: Rect2
## Fundo das lojas do largo no quarteirão que dá para ele, e a folga (0 nos outros).
var _open_deep: float = 0.0
## A última loja posta: a seguinte é de outro ofício.
var _trade: int = 0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _alleys: WildsHavenAlleys = WildsHavenAlleys.new(self)
var _yards: WildsHavenYards = WildsHavenYards.new(self)


static func of(town: WildsPlace) -> WildsHavenPlan:
	var plan: WildsHavenPlan

	_lock.lock()
	plan = _drawn.get(town.center)

	if plan == null:
		plan = WildsHavenPlan.new()
		plan.place = town
		plan._draw()
		_drawn[town.center] = plan

	_lock.unlock()

	return plan


func pieces_in(chunk: Vector2i) -> Array:
	return _pieces.get(chunk, [])


## Metros do ponto à casa mais perto; INF longe de todas.
func house_distance(spot: Vector2) -> float:
	var lot: WildsPlaceLot = house_near(spot)

	return INF if lot == null else lot.distance_to(spot)


## A casa mais perto do ponto; null longe de todas.
func house_near(spot: Vector2) -> WildsPlaceLot:
	var index: int = index_near(spot)

	return null if index < 0 else houses[index]


## O número dela em houses e house_parts; -1 longe de todas.
func index_near(spot: Vector2) -> int:
	var nearest: int = -1
	var away: float = INF

	for index: int in _near.get(Vector2i((spot / LOOK_CELL).floor()), []):
		var distance: float = houses[index].distance_to(spot)

		if distance < away:
			nearest = index
			away = distance

	return nearest


## O chão de cada quarteirão de casas: a grade menos o largo, o casarão, a
## estufa grande e o trecho feito à mão.
func blocks() -> Dictionary[Vector2i, Rect2]:
	var side: int = WildsPlaceTown.blocks_per_side(place)
	var found: Dictionary[Vector2i, Rect2] = {}

	for index in side * side:
		@warning_ignore("integer_division")
		var block: Vector2i = Vector2i(index % side, index / side)
		var rect: Rect2 = _off_the_hill(WildsPlaceTown.block_rect(place, block))

		if GlasshouseSite.has_block(block):
			continue

		if minf(rect.size.x, rect.size.y) >= LEAST_SIDE and WildsPlaceTown.is_common(place, block):
			found[block] = rect

	return found


## O maior pedaço do quarteirão que o trecho feito à mão deixa livre.
func _off_the_hill(rect: Rect2) -> Rect2:
	var hill: Rect2 = _region.grow(CLEAR_OF_HILL)
	var best: Rect2 = Rect2(rect.position, Vector2.ZERO)
	var ends: Vector2 = rect.end

	if not hill.intersects(rect):
		return rect

	for part: Rect2 in [
		Rect2(rect.position, Vector2(hill.position.x - rect.position.x, rect.size.y)),
		Rect2(hill.end.x, rect.position.y, ends.x - hill.end.x, rect.size.y),
		Rect2(rect.position, Vector2(rect.size.x, hill.position.y - rect.position.y)),
		Rect2(rect.position.x, hill.end.y, rect.size.x, ends.y - hill.end.y),
	]:
		if minf(part.size.x, part.size.y) > minf(best.size.x, best.size.y):
			best = part

	return best


func _draw() -> void:
	var grounds: Dictionary[Vector2i, Rect2] = blocks()
	var painter: WildsHavenStreets = WildsHavenStreets.new(place, streets)

	painter.lay()

	for block in grounds:
		_random.seed = hash(Vector3i(block.x, block.y, SALT))
		_fill_block(block, grounds[block], painter)

	street_map = painter.measure()

	for index in houses.size():
		_index_house(index)

	_light_streets(painter)
	_alleys.dress_streets(painter)
	square = WildsHavenSquare.new(self)


func _index_house(index: int) -> void:
	var lot: WildsPlaceLot = houses[index]
	var reach: Vector2 = Vector2.ONE * (lot.half.length() + WildsHavenLayout.PAD.y)
	var first: Vector2i = Vector2i(((lot.center - reach) / LOOK_CELL).floor())
	var last: Vector2i = Vector2i(((lot.center + reach) / LOOK_CELL).floor())

	for x in range(first.x, last.x + 1):
		for y in range(first.y, last.y + 1):
			_near.get_or_add(Vector2i(x, y), []).append(index)


func _fill_block(block: Vector2i, rect: Rect2, painter: WildsHavenStreets) -> void:
	var to_square: Vector2 = WildsPlaceTown.way_to_square(place, block)
	var open: Vector2 = Vector2.ZERO
	var is_whole: bool = rect.size == WildsPlaceTown.block_rect(place, block).size
	var sides: Array[Vector2]
	var alleys: Array[WildsHavenAlleys.Alley] = []
	var alley: WildsHavenAlleys.Alley

	_open_deep = 0.0
	_alleys.tread_verges(rect, WildsPlaceTown.block_rect(place, block), painter)

	if to_square != Vector2.ZERO:
		open = to_square

		for shop: Array in WildsPlaceTown.shops_of(rect, to_square, block):
			put(shop[0], shop[1], shop[2])
			_open_deep = maxf(_open_deep, WildsPlaceParts.size_of(shop[0]).z + LEAST_GAP)
	elif is_whole and _random.randf() < MARKET_SHARE:
		open = Vector2(WildsPlaceTown.DIRECTIONS[_random.randi() % 4])
		_open_market(rect, open, painter)

	_alleys.open_block(block)
	_yard = WildsHavenYards.ground_of(rect, open, _open_deep)
	sides = _alleys.sides_of(rect, open)

	for way in WildsPlaceTown.DIRECTIONS:
		if Vector2(way) != open:
			alley = _row_of_houses(rect, Vector2(way), open, sides.has(Vector2(way)))

		if Vector2(way) != open and alley != null:
			_alleys.dress(alley, painter)
			alleys.append(alley)

	_yards.furnish(block, _yard, alleys, painter)


## Casas lado a lado, de frente para a rua `out`. As fileiras de norte e sul tomam a quina; as de
## leste e oeste ficam entre elas. Nenhum modelo se repete antes de a fileira usar todos. Com
## has_alley, o vão mais perto do meio da fileira é um beco, que ela devolve (null sem beco).
func _row_of_houses(
	rect: Rect2, out: Vector2, open: Vector2, has_alley: bool = false
) -> WildsHavenAlleys.Alley:
	var along: Vector2 = out.orthogonal().abs()
	var is_short: bool = out.y == 0.0
	var from: float = 0.0
	var to: float = (rect.size * along).length()
	var row: Array[int]
	var room: float
	var cursor: float
	var ends: PackedFloat32Array = PackedFloat32Array()
	var corner: Vector2 = rect.get_center() + (out - along) * (rect.size * 0.5)
	var gap: int = 0

	if open == -along:
		from = _open_deep
	elif is_short:
		from = DEEPEST_HOUSE + LEAST_GAP

	if open == along:
		to -= _open_deep
	elif is_short:
		to -= DEEPEST_HOUSE + LEAST_GAP

	room = to - from - (WildsHavenAlleys.WIDTH if has_alley else 0.0)
	row = _houses_for(room, is_on_avenue(rect.get_center() + out * rect.size * 0.5, out))

	for part in row:
		room -= WildsPlaceParts.size_of(part).x

	room /= row.size() + 1.0
	cursor = from + room
	gap = (
		WildsHavenAlleys.gap_nearest((rect.size * along).length() * 0.5, row, cursor, room)
		if has_alley
		else 0
	)

	for index in row.size():
		var width: float = WildsPlaceParts.size_of(row[index]).x

		cursor += WildsHavenAlleys.WIDTH if gap > 0 and index == gap else 0.0
		_put_house(row[index], corner + along * (cursor + width * 0.5), out)

		# A parede do lado da casa da quina dá para a outra rua.
		if index == 0 and is_zero_approx(from):
			_alleys.dress_side(row[index], corner + along * cursor, out, -along)

		if index == row.size() - 1 and is_equal_approx(to, (rect.size * along).length()):
			_alleys.dress_side(row[index], corner + along * (cursor + width), out, along)

		ends.append(cursor)
		cursor += width + room

	if gap == 0:
		return null

	return WildsHavenAlleys.beside(row, gap, corner + along * ends[gap], out, room)


## A fachada em `front`, virada para `out`, dá para uma das duas ruas do meio.
func is_on_avenue(front: Vector2, out: Vector2) -> bool:
	return absf((front - place.center).dot(out)) < AVENUE_REACH


func _houses_for(room: float, is_on_avenue: bool) -> Array[int]:
	var bag: Array[int] = COMMON.duplicate()
	var row: Array[int] = []
	var left: float = room - LEAST_GAP

	if is_on_avenue:
		bag.erase(WildsHavenParts.Part.COTTAGE)

	_shuffle(bag)
	bag.insert(_random.randi() % 4, RARE[_random.randi() % RARE.size()])

	for part in bag:
		var width: float = WildsPlaceParts.size_of(part).x + LEAST_GAP

		if width <= left:
			row.append(part)
			left -= width

	return row


func _put_house(part: int, front: Vector2, out: Vector2) -> void:
	var size: Vector3 = WildsPlaceParts.size_of(part)
	var lot: WildsPlaceLot = WildsPlaceLot.new(
		front - out * size.z * 0.5, out, Vector2(size.x, size.z) * 0.5
	)
	var yaw: float = WildsPlaceSink.yaw_toward(out)
	var side: float = 1.0 if _random.randf() < 0.5 else -1.0

	houses.append(lot)
	house_parts.append(part)
	put(part, front, yaw)

	if is_on_avenue(front, out):
		if _random.randf() < SHOP_SHARE:
			side = WildsHavenParts.SHOP_SIDE[part]
			open_shop(
				beside(front, yaw, (lot.half.x - WildsHavenParts.SHOP_INSET) * side, 0.0), yaw, true
			)
			side = -side
	else:
		side = -WildsHavenParts.SHOP_SIDE.get(part, side)
		_alleys.dress_front(part, front, yaw)

	_alleys.dress_back(part, front, yaw, _yard)

	put(
		DOORSTEP[_random.randi() % DOORSTEP.size()],
		beside(front, yaw, (lot.half.x - 0.9) * side, 0.75),
		yaw
	)


func open_shop(wall: Vector2, yaw: float, is_avenue: bool) -> void:
	var shops: Array[WildsHavenParts.Part] = WildsHavenParts.SHOPS

	var counter: Vector2 = beside(wall, yaw, 0.0, WildsHavenParts.SHOP_BACK)

	_trade = (_trade + 1 + _random.randi() % (shops.size() - 1)) % shops.size()
	put(shops[_trade], counter, yaw)
	(counters if is_avenue else corner_counters).append(Vector3(counter.x, counter.y, yaw))


## Ponto a `across` metros à direita de quem olha a fachada e `out` à frente dela.
func beside(front: Vector2, yaw: float, across: float, out: float) -> Vector2:
	var way: Vector3 = Basis(Vector3.UP, yaw) * Vector3(across, 0.0, out)

	return front + Vector2(way.x, way.z)


## Feira num canto calçado do quarteirão: bancas em roda, viradas para a árvore do meio.
func _open_market(rect: Rect2, open: Vector2, painter: WildsHavenStreets) -> void:
	var middle: Vector2 = (
		rect.get_center() + open * ((rect.size * open.abs()).length() * 0.5 - MARKET_RADIUS)
	)
	var first: int = _random.randi() % STALLS.size()

	painter.add_square(middle, MARKET_RADIUS)
	put(WildsAlleyParts.Part.YARD_TREE, middle, _random.randf() * TAU)

	for index in 4:
		var out: Vector2 = Vector2.from_angle(TAU * index / 4.0 + 0.5)

		put(WildsPlaceParts.Part.BENCH, middle + out * 1.9, WildsPlaceSink.yaw_toward(out))

	for index in 5:
		var spot: Vector2 = -open.rotated(lerpf(-1.75, 1.75, index / 4.0)) * (MARKET_RADIUS - 1.6)
		var yaw: float = WildsPlaceSink.yaw_toward(-spot)
		var side: Vector2 = spot.normalized().orthogonal()

		for part: int in STALLS[(first + index) % STALLS.size()]:
			put(part, middle + spot, yaw)

		put(WildsPlaceParts.Part.COLLIDER, middle + spot, yaw, Vector3(2.0, 1.1, 1.0))
		put(
			[WildsPlaceParts.Part.BARREL_APPLES, WildsPlaceParts.Part.CRATE][index % 2],
			middle + spot + side * 1.8,
			yaw
		)


## Postes ora de um lado, ora do outro, e bandeirinhas de fachada a fachada nas avenidas.
func _light_streets(painter: WildsHavenStreets) -> void:
	for street in painter.paved:
		var length: float = street.from.distance_to(street.to)
		var way: Vector2 = street.from.direction_to(street.to)
		var is_avenue: bool = street.half == AVENUE_HALF
		var away: float = street.half + (-AVENUE_LAMP_IN if is_avenue else LAMP_OUT)

		(avenues if is_avenue else back_streets).append(street)

		for index in floori(length / LAMP_STEP):
			var side: float = 1.0 if index % 2 == 0 else -1.0
			var spot: Vector2 = street.from + way * (index + 0.5) * LAMP_STEP
			var edge: Vector2 = way.orthogonal() * side * away

			if painter.is_crossing(street, spot + edge):
				continue

			put(WildsPlaceParts.Part.LAMP_POST, spot + edge, 0.0)

			if is_avenue:
				avenue_lamps.append(spot + edge)
			else:
				lanterns.append(Vector3(spot.x + edge.x, LAMP_GLOW, spot.y + edge.y))

		for index in floori(length / BUNTING_STEP) if is_avenue else 0:
			var spot: Vector2 = street.from + way * (index + 0.5) * BUNTING_STEP

			if not painter.is_crossing(street, spot):
				put(
					WildsPlaceParts.Part.BUNTING,
					spot,
					WildsPlaceSink.yaw_toward(way),
					Vector3.ONE * BUNTING_SIZE,
					BUNTING_HEIGHT
				)


func put(
	part: int, spot: Vector2, yaw: float, scale: Vector3 = Vector3.ONE, lift: float = 0.0
) -> void:
	if WildsAlleyParts.GLOWS.has(part):
		var glow: Vector3 = Basis(Vector3.UP, yaw) * WildsAlleyParts.GLOWS[part]
		var kept: PackedVector3Array = hearths if WildsAlleyParts.has_fire(part) else lanterns

		kept.append(Vector3(spot.x + glow.x, glow.y, spot.y + glow.z))

	if part == WildsAlleyParts.Part.WALL_BENCH:
		seats.append(Vector3(spot.x, spot.y, yaw))

	_pieces.get_or_add(WildsChunk.coords_of(spot.x, spot.y), []).append(
		[part, spot, yaw, scale, lift]
	)


func _shuffle(bag: Array[int]) -> void:
	for index in range(bag.size() - 1, 0, -1):
		var other: int = _random.randi() % (index + 1)
		var held: int = bag[index]

		bag[index] = bag[other]
		bag[other] = held
