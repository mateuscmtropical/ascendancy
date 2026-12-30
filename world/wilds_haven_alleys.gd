class_name WildsHavenAlleys
extends RefCounted
## As ruas de trás de Glasshaven por fora dos quintais: o beco entre duas casas (arco com lanterna,
## varal, coisas encostadas numa parede só), o que fica ao pé das fachadas e nos fundos de cada
## casa, o varal que cruza a rua onde os dois beirais são altos e as bancas à beira do calçamento.
## Tudo por sorteio próprio do quarteirão ou da rua. Medidas e quantidades são números do Claude.

const SALT: int = 9176
## O beco entre as paredes: 3 m, mais o vão que toda fileira já deixa entre as casas.
const WIDTH: float = 3.0
## A trilha de terra, longe o bastante das paredes para a relva do pé delas ficar.
const PATH_HALF: float = 0.95
## A trilha começa no calçamento.
const TO_STREET: float = 2.4
const MOST_PER_BLOCK: int = 2
const ARCH_SHARE: float = 0.6
const LINE_SHARE: float = 0.75
## O arco e o varal pedem parede até esta altura dos dois lados.
const LEAST_EAVE: float = 4.6
## O arco foi desenhado para um vão de 3 m, o varal também.
const SPAN: float = 3.0
const WALL_STEP: float = 3.1
const LAMP_SHARE: float = 0.8
const CORNER_SHOP_SHARE: float = 0.24
const FRONT_SHARE: float = 0.68
const BACK_SHARE: float = 0.8
const BACK_INSET: float = 1.7
## A parede do lado das casas de quina: do canto até a primeira coisa, e quanto dela é usado.
const SIDE_INSET: float = 0.7
const SIDE_SHARE: float = 0.75
const SIDE_LAMP_SHARE: float = 0.5
## A beira pisada das ruas de trás: do lado do quarteirão ao meio dela, e do canto ao fim.
const VERGE_OUT: float = 1.3
const VERGE_HALF: float = 0.6
const VERGE_PAST: float = 1.8
## Varal de fachada a fachada: a cada tantos metros de rua de trás, se os beirais deixam.
const LINE_STEP: float = 15.0
const STREET_LINE_SHARE: float = 0.6
const LINE_EAVE: float = 5.5
const LINE_REACH: float = 5.8
const LINE_GAP: float = 0.9
## Bancas à beira da rua: um trecho em cada tantos vira feira, os outros têm um carrinho ou nada.
const STALL_ROW_SHARE: float = 0.22
const CART_SHARE: float = 0.4
const STALL_OUT: float = 2.9
const STALL_STEP: float = 7.0
## Encostado na parede cega do beco: raso, para o herói passar.
const ALLEY_WALL: Array[int] = [
	WildsAlleyParts.Part.WALL_LOGS,
	WildsAlleyParts.Part.WALL_RAIN,
	WildsAlleyParts.Part.WALL_HERBS,
	WildsAlleyParts.Part.WALL_TOOLS,
	WildsAlleyParts.Part.WALL_JUNK,
	WildsAlleyParts.Part.WALL_CASKS,
	WildsAlleyParts.Part.WALL_POTS,
]
## Ao pé da fachada, baixo para não tapar janela.
const FRONT: Array[int] = [
	WildsAlleyParts.Part.WALL_BENCH,
	WildsAlleyParts.Part.WALL_SACKS,
	WildsAlleyParts.Part.WALL_WASH,
	WildsAlleyParts.Part.WALL_CART,
	WildsAlleyParts.Part.WALL_BENCH,
]
## Nos fundos da casa, ao lado da porta.
const BACK: Array[int] = [
	WildsAlleyParts.Part.WALL_LOGS,
	WildsAlleyParts.Part.WALL_RAIN,
	WildsAlleyParts.Part.WALL_WASH,
	WildsAlleyParts.Part.WALL_TOOLS,
	WildsAlleyParts.Part.WALL_CASKS,
	WildsAlleyParts.Part.WALL_HERBS,
	WildsAlleyParts.Part.WALL_JUNK,
]


## Um beco: do meio da boca, na linha das fachadas, até o quintal.
class Alley:
	var gate: Vector2
	var out: Vector2
	var width: float
	## Fundo da casa de cada lado (x: a da direita de quem entra) e altura do beiral mais baixo.
	var walls: Vector2
	var eave: float

	func mouth() -> Vector2:
		return gate - out * maxf(walls.x, walls.y)


var _plan: WildsHavenPlan
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(plan: WildsHavenPlan) -> void:
	_plan = plan


func open_block(block: Vector2i) -> void:
	_dice.seed = hash(Vector3i(block.x, block.y, SALT))


## Os lados do quarteirão que ganham beco: rua de trás, nunca avenida nem o lado da feira.
func sides_of(rect: Rect2, open: Vector2) -> Array[Vector2]:
	var found: Array[Vector2] = []

	for way in WildsPlaceTown.DIRECTIONS:
		var out: Vector2 = Vector2(way)

		if out != open and not _plan.is_on_avenue(rect.get_center() + out * rect.size * 0.5, out):
			found.append(out)

	while found.size() > MOST_PER_BLOCK:
		found.remove_at(_dice.randi() % found.size())

	return found


## O vão entre duas casas da fileira que cai mais perto do meio dela (0 se só há uma casa).
static func gap_nearest(middle: float, row: Array[int], from: float, room: float) -> int:
	var nearest: int = 0
	var away: float = INF
	var cursor: float = from

	for index in row.size():
		if index > 0 and absf(cursor - middle) < away:
			nearest = index
			away = absf(cursor - middle)

		cursor += WildsPlaceParts.size_of(row[index]).x + room

	return nearest


## O beco antes da casa gap da fileira, que começa em `edge`.
static func beside(row: Array[int], gap: int, edge: Vector2, out: Vector2, room: float) -> Alley:
	var alley: Alley = Alley.new()
	var along: Vector2 = out.orthogonal().abs()
	var before: Vector3 = WildsPlaceParts.size_of(row[gap - 1])
	var after: Vector3 = WildsPlaceParts.size_of(row[gap])

	alley.out = out
	alley.width = room + WIDTH
	alley.gate = edge - along * alley.width * 0.5
	alley.eave = minf(before.y, after.y)
	alley.walls = Vector2(after.z, before.z)

	if out.orthogonal().dot(along) < 0.0:
		alley.walls = Vector2(before.z, after.z)

	return alley


## O beco pronto: trilha, arco, varal, coisas numa parede e lanterna na outra.
func dress(alley: Alley, painter: WildsHavenStreets) -> void:
	var yaw: float = WildsPlaceSink.yaw_toward(alley.out)
	var fit: Vector3 = Vector3(alley.width / SPAN, 1.0, 1.0)
	var is_high: bool = alley.eave > LEAST_EAVE
	var cluttered: float = 1.0 if _dice.randf() < 0.5 else -1.0

	painter.add_path(alley.gate + alley.out * TO_STREET, alley.mouth(), PATH_HALF)

	if is_high and _dice.randf() < ARCH_SHARE:
		_plan.put(WildsAlleyParts.Part.ALLEY_ARCH, alley.gate - alley.out * 0.7, yaw, fit)

	if is_high and _dice.randf() < LINE_SHARE:
		_plan.put(WildsAlleyParts.Part.ALLEY_LINE, alley.gate - alley.out * 4.4, yaw, fit)

	_lean_on_wall(alley, cluttered)

	if _dice.randf() < LAMP_SHARE:
		_plan.put(
			WildsAlleyParts.Part.ALLEY_LAMP,
			wall_spot(alley, -cluttered, _depth_of(alley, -cluttered) * 0.6),
			_yaw_from_wall(alley, -cluttered)
		)


func _lean_on_wall(alley: Alley, side: float) -> void:
	var depth: float = _depth_of(alley, side)
	var first: int = _dice.randi() % ALLEY_WALL.size()

	for index in floori((depth - 1.0) / WALL_STEP):
		_plan.put(
			ALLEY_WALL[(first + index * 2) % ALLEY_WALL.size()],
			wall_spot(alley, side, 1.0 + (index + 0.5) * WALL_STEP),
			_yaw_from_wall(alley, side)
		)


## Ponto do pé da parede do beco, `back` metros para dentro; side 1 é a da direita de quem entra.
static func wall_spot(alley: Alley, side: float, back: float) -> Vector2:
	return alley.gate - alley.out * back + alley.out.orthogonal() * side * alley.width * 0.5


func _yaw_from_wall(alley: Alley, side: float) -> float:
	return WildsPlaceSink.yaw_toward(-alley.out.orthogonal() * side)


func _depth_of(alley: Alley, side: float) -> float:
	return alley.walls.x if side > 0.0 else alley.walls.y


## O pé da fachada de uma casa de rua de trás: uma lojinha, algo baixo encostado ou nada. Verdade
## se a loja ficou.
func dress_front(part: int, front: Vector2, yaw: float) -> bool:
	var side: float = WildsHavenParts.SHOP_SIDE.get(part, 0.0)
	var across: float = WildsPlaceParts.size_of(part).x * 0.5 - WildsHavenParts.SHOP_INSET
	var draw: float = _dice.randf()

	if side == 0.0:
		return false

	if draw < CORNER_SHOP_SHARE:
		_plan.open_shop(_plan.beside(front, yaw, across * side, 0.0), yaw, false)

		return true

	if draw < CORNER_SHOP_SHARE + FRONT_SHARE:
		_plan.put(
			FRONT[_dice.randi() % FRONT.size()], _plan.beside(front, yaw, across * side, 0.0), yaw
		)

	return false


## A parede do lado de uma casa de quina, que dá para a rua de través: coisas de beco e, às vezes, a
## lanterna. corner: o canto da fachada; out: o rumo dela; aside: o rumo da parede.
func dress_side(part: int, corner: Vector2, out: Vector2, aside: Vector2) -> void:
	var yaw: float = WildsPlaceSink.yaw_toward(aside)
	var deep: float = WildsPlaceParts.size_of(part).z
	var first: int = _dice.randi() % ALLEY_WALL.size()

	for index in floori((deep - SIDE_INSET) / WALL_STEP):
		if _dice.randf() < SIDE_SHARE:
			_plan.put(
				ALLEY_WALL[(first + index * 3) % ALLEY_WALL.size()],
				corner - out * (SIDE_INSET + (index + 0.5) * WALL_STEP),
				yaw
			)

	if _dice.randf() < SIDE_LAMP_SHARE:
		_plan.put(WildsAlleyParts.Part.ALLEY_LAMP, corner - out * deep * 0.5, yaw)


## A terra pisada entre as casas e o calçamento, em volta do quarteirão, nos lados de rua de trás.
## whole: o quarteirão antes do corte do trecho feito à mão, que não tem rua do lado cortado.
func tread_verges(rect: Rect2, whole: Rect2, painter: WildsHavenStreets) -> void:
	for way in WildsPlaceTown.DIRECTIONS:
		var out: Vector2 = Vector2(way)
		var side: Vector2 = rect.get_center() + out * rect.size * 0.5
		var reach: Vector2 = out.orthogonal().abs() * (rect.size * 0.5 + Vector2.ONE * VERGE_PAST)
		var is_on_street: bool = is_equal_approx(
			side.dot(out), (whole.get_center() + out * whole.size * 0.5).dot(out)
		)

		if is_on_street and not _plan.is_on_avenue(side, out):
			side += out * VERGE_OUT
			painter.add_verge(side - reach, side + reach, VERGE_HALF)


## Os fundos da casa: a porta do quintal e, ao lado, o que se guarda na parede. inner: o quintal;
## a casa da quina tem metade dos fundos tapada pela vizinha.
func dress_back(part: int, front: Vector2, yaw: float, inner: Rect2) -> void:
	var size: Vector3 = WildsPlaceParts.size_of(part)
	var side: float = 1.0 if _dice.randf() < 0.5 else -1.0
	var door: int = (
		WildsAlleyParts.Part.BACK_DOOR_RED
		if _dice.randf() < 0.4
		else WildsAlleyParts.Part.BACK_DOOR
	)

	_put_behind(door, front, yaw, (size.x * 0.5 - BACK_INSET) * side, size.z, inner)

	if _dice.randf() < BACK_SHARE:
		_put_behind(
			BACK[_dice.randi() % BACK.size()],
			front,
			yaw,
			(BACK_INSET - size.x * 0.5) * side,
			size.z,
			inner
		)


func _put_behind(
	part: int, front: Vector2, yaw: float, across: float, deep: float, inner: Rect2
) -> void:
	var spot: Vector2 = _plan.beside(front, yaw, across, -deep)
	var ahead: Vector2 = _plan.beside(front, yaw, across, -deep - 1.5)
	var along: Vector2 = _plan.beside(Vector2.ZERO, yaw, 1.3, 0.0)

	if inner.grow(1.6).has_point(ahead - along) and inner.grow(1.6).has_point(ahead + along):
		_plan.put(part, spot, yaw + PI)


## Os varais de fachada a fachada e as bancas das ruas de trás. Depois de todas as casas postas.
func dress_streets(painter: WildsHavenStreets) -> void:
	for index in painter.paved.size():
		var street: WildsHavenStreets.Street = painter.paved[index]

		if street.half != WildsHavenPlan.STREET_HALF:
			continue

		_dice.seed = hash(Vector2i(index, SALT))
		_hang_lines(street, painter)
		_set_out_stalls(street, painter)


func _hang_lines(street: WildsHavenStreets.Street, painter: WildsHavenStreets) -> void:
	var way: Vector2 = street.from.direction_to(street.to)

	for index in floori(street.from.distance_to(street.to) / LINE_STEP):
		var spot: Vector2 = street.from + way * (index + 0.2 + 0.6 * _dice.randf()) * LINE_STEP
		var lines: Array[int] = [
			WildsAlleyParts.Part.STREET_LINE, WildsAlleyParts.Part.STREET_LINE_SMALL
		]

		if _dice.randf() > STREET_LINE_SHARE or painter.is_crossing(street, spot):
			continue

		if _has_high_eave(spot, way.orthogonal()) and _has_high_eave(spot, -way.orthogonal()):
			_plan.put(lines[_dice.randi() % 2], spot, WildsPlaceSink.yaw_toward(way))


## Há fachada alta na ponta da corda deste lado.
func _has_high_eave(spot: Vector2, side: Vector2) -> bool:
	var end: Vector2 = spot + side * LINE_REACH
	var house: int = _plan.index_near(end)

	return (
		house >= 0
		and _plan.houses[house].distance_to(end) < LINE_GAP
		and WildsHavenParts.eave_of(_plan.house_parts[house]) > LINE_EAVE
	)


func _set_out_stalls(street: WildsHavenStreets.Street, painter: WildsHavenStreets) -> void:
	var way: Vector2 = street.from.direction_to(street.to)
	var pitch: float = WildsPlaceTown.BLOCK_PITCH

	for index in floori(street.from.distance_to(street.to) / pitch):
		var side: Vector2 = way.orthogonal() * (1.0 if _dice.randf() < 0.5 else -1.0)
		var middle: Vector2 = street.from + way * (index + 0.5) * pitch
		var draw: float = _dice.randf()
		var first: int = _dice.randi() % WildsHavenPlan.STALLS.size()

		if draw < STALL_ROW_SHARE:
			for stall in 3:
				_set_out(middle + way * (stall - 1) * STALL_STEP, side, first + stall, painter)
		elif draw < STALL_ROW_SHARE + CART_SHARE:
			_plan.put(
				WildsAlleyParts.Part.YARD_HANDCART,
				middle + way * _dice.randf_range(-12.0, 12.0) + side * STALL_OUT,
				WildsPlaceSink.yaw_toward(way) + _dice.randf_range(-0.3, 0.3)
			)


## Uma banca virada para o meio da rua, se não cai em cima de um cruzamento.
func _set_out(line: Vector2, side: Vector2, kind: int, painter: WildsHavenStreets) -> void:
	var spot: Vector2 = line + side * STALL_OUT
	var yaw: float = WildsPlaceSink.yaw_toward(-side)

	if painter.crossings_at(spot) > 1:
		return

	for part: int in WildsHavenPlan.STALLS[kind % WildsHavenPlan.STALLS.size()]:
		_plan.put(part, spot, yaw)

	_plan.put(WildsPlaceParts.Part.COLLIDER, spot, yaw, Vector3(2.0, 1.1, 1.0))
	_plan.stalls.append(Vector3(spot.x, spot.y, yaw))
