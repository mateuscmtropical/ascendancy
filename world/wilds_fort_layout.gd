class_name WildsFortLayout
extends WildsOutlawLayout
## A planta do forte dos bandidos: uma cidade murada de toras como a das forjas do anime, num
## polígono de paliçada dupla com passarela e torre em cada canto, cercada de vala (o chão afunda de
## verdade). A estrada cruza a vala numa ponte, entra pelo portão e sobe o pátio até o morro do
## fundo, onde fica a casa do chefe, com pinheiros nas costas. Pedra, só do lado em que um morro de
## verdade encosta no forte (WildsPlace.is_hill_toward), como no acampamento. No pátio: largo com a
## fogueira grande, forja, curral, galpões de saque junto ao muro, ranchos e barracas do bando, cada
## um com a trilha dele. Tudo sai do sorteio do lugar. Os números são do Claude, o dono não
## escolheu.

const CORNERS: int = 8
## Raio dos cantos (parte da metade do miolo) e quanto cada um varia.
const WALL_SHARE: float = 0.7
const CORNER_JITTER: float = 0.06
## Comprimento de um pedaço de muro (o modelo), o vão que a torre de canto toma em cada ponta,
## e cada quantos pedaços um tem escada.
const WALL_PIECE: float = 8.0
const TOWER_CLEAR: float = 2.6
const LADDER_EVERY: int = 5
## Torre do portão: a quantos metros do meio, e a metade do chão que ela toma.
const GATE_TOWER_OUT: float = 4.7
const GATE_TOWER_HALF: Vector2 = Vector2(2.3, 2.3)
## Vala: o meio dela a x metros para fora do muro, meia largura, meia largura do fundo chato e o
## fundo; a beira fica em ~38 graus, dá para sair andando.
const DITCH_OUT: float = 10.0
const DITCH_HALF: float = 5.0
const DITCH_FLAT: float = 1.2
const DITCH_DEPTH: float = 2.0
## Morro do chefe: o centro (parte do raio do muro, para o fundo), topo chato, pé e altura.
const MOUND_BACK: float = 0.5
const MOUND_TOP: float = 13.0
const MOUND_FOOT: float = 25.0
const MOUND_HEIGHT: float = 6.0
const ROAD_HALF: float = 2.2
const ROAD_REACH: float = 60.0
## Terra gasta: cheia a mais de x metros para dentro do muro, nenhuma a menos de y.
const WORN_INSIDE: Vector2 = Vector2(16.0, 6.0)
## A subida do largo à casa do chefe é pisada: sem capim a menos de x metros dela, inteiro a mais
## de y.
const HALL_WALK: Vector2 = Vector2(6.0, 13.0)
## O que vai no pátio: [peça, quantas]. As maiores primeiro.
const YARD: Array[Array] = [
	[WildsOutlawParts.Part.RANCHO, 6],
	[WildsOutlawParts.Part.TENT_ROUND, 8],
	[WildsOutlawParts.Part.TENT_RIDGE, 10],
	[WildsOutlawParts.Part.AWNING, 5],
	[WildsOutlawParts.Part.LOOT_CART, 3],
	[WildsOutlawParts.Part.SADDLES, 3],
	[WildsOutlawParts.Part.LOOT_PILE, 8],
	[WildsOutlawParts.Part.MEAT_RACK, 4],
	[WildsOutlawParts.Part.CAGE, 3],
	[WildsOutlawParts.Part.WEAPON_RACK, 6],
	[WildsOutlawParts.Part.FIRE, 5],
]
## A rua do portão ao largo, ladeada como a da cidade das forjas: o que vai de cada lado, em ordem,
## um a cada STREET_PITCH metros.
const STREET: Array[int] = [
	WildsOutlawParts.Part.RANCHO,
	WildsOutlawParts.Part.LOOT_PILE,
	WildsOutlawParts.Part.TENT_RIDGE,
	WildsOutlawParts.Part.AWNING,
	WildsOutlawParts.Part.RANCHO,
	WildsOutlawParts.Part.WEAPON_RACK,
]
const STREET_PITCH: float = 11.0
## Galpões encostados em cada lado do muro (partes do lado, a partir do meio).
const SHEDS_ALONG: Array[float] = [-0.24, 0.24]
const TRIES: int = 40
const LOOSE_CLUTTER: int = 130
## Nas costas da casa do chefe, um a cada tanto: paredão do lado do morro, pinheiro no resto.
const HALL_BACK: Array[int] = [
	WildsOutlawParts.Part.ROCK_LONG,
	WildsOutlawParts.Part.ROCK_SHORT,
	WildsOutlawParts.Part.ROCK_TOWER,
	WildsOutlawParts.Part.ROCK_LONG,
	WildsOutlawParts.Part.ROCK_SHORT,
]
const HALL_PINES: int = 3
## Fora da vala: bosques, ou estas pedras do lado do morro, e moitas soltas.
const GROVES: int = 18
const OUTCROPS: Array[int] = [
	WildsOutlawParts.Part.ROCK_TOWER,
	WildsOutlawParts.Part.ROCK_SLAB,
	WildsOutlawParts.Part.ROCK_LONG,
	WildsOutlawParts.Part.ROCK_SHORT,
	WildsOutlawParts.Part.ROCK_SLAB,
]
const BUSHES: int = 40

## Os cantos do muro, em volta, a partir do portão.
var _corners: PackedVector2Array = PackedVector2Array()
var _mound: Vector2
var _plaza: Vector2
var _wall_count: int = 0


static func of(of_place: WildsPlace) -> WildsFortLayout:
	var layout: WildsFortLayout = WildsFortLayout.new(
		of_place, WildsPlacePlan.side_toward(of_place, Vector2.ZERO)
	)

	layout._draw()

	return layout


## A vala em volta do muro e o morro do chefe.
func relief(spot: Vector2) -> float:
	var lift: float = (
		MOUND_HEIGHT * (1.0 - smoothstep(MOUND_TOP, MOUND_FOOT, spot.distance_to(_mound)))
	)
	var away: float = spot.distance_to(place.center)
	var wall: float = place.core_half * WALL_SHARE

	if away < wall * 0.8 or away > wall * 1.4:
		return lift

	return (
		lift
		- (
			DITCH_DEPTH
			* (1.0 - smoothstep(DITCH_FLAT, DITCH_HALF, absf(wall_distance(spot) - DITCH_OUT)))
		)
	)


## Metros do ponto ao muro: positivo fora, negativo dentro.
func wall_distance(spot: Vector2) -> float:
	var nearest: float = INF

	for index in CORNERS:
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(
			spot, _corners[(index + CORNERS - 1) % CORNERS], _corners[index]
		)

		nearest = minf(nearest, spot.distance_to(closest))

	return -nearest if Geometry2D.is_point_in_polygon(spot, _corners) else nearest


## Terra gasta no pátio inteiro (menos o pé do muro e as manchas de capim) e nas trilhas.
func earth_share(spot: Vector2) -> float:
	var edge: float = sin(spot.x * 0.7) * sin(spot.y * 0.9) * 0.8
	var wall: float = wall_distance(spot)
	var share: float = smoothstep(-WORN_INSIDE.y, -WORN_INSIDE.x, wall + edge)
	# O fundo da vala é barro pisado: lê-se de longe como vala, não como relva afundada.
	var ditch: float = 1.0 - smoothstep(DITCH_FLAT, DITCH_HALF * 0.75, absf(wall - DITCH_OUT))

	share -= (
		_tuft_cut(spot)
		* (0.4 + 0.6 * smoothstep(0.0, MOUND_FOOT, spot.distance_to(_plaza)))
		* smoothstep(HALL_WALK.x, HALL_WALK.y, _hall_walk_distance(spot))
	)

	return maxf(maxf(share, ditch), _trail_share(spot, edge))


func _hall_walk_distance(spot: Vector2) -> float:
	return spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, _plaza, _mound))


func _draw() -> void:
	_tufts.seed = random.randi()
	_tufts.frequency = TUFT_FREQUENCY
	_mound = at(-place.core_half * WALL_SHARE * MOUND_BACK, 0.0)
	_plaza = at(place.core_half * WALL_SHARE * 0.12, 0.0)
	_draw_corners()
	_lay_road()
	_raise_walls()
	_raise_hall()
	_put_lot(WildsOutlawParts.Part.FIRE, _plaza, _gate)
	_raise_works()
	_fill_yard()
	_scatter_outside()
	_scatter_clutter(LOOSE_CLUTTER, _loose_spot)


func corners() -> PackedVector2Array:
	return _corners


## Oito cantos em volta do centro; os dois do portão ficam simétricos, para ele cair no meio do
## lado.
func _draw_corners() -> void:
	var radius: float = place.core_half * WALL_SHARE
	var step: float = TAU / CORNERS

	for index in CORNERS:
		var is_gate_side: bool = index == 0 or index == CORNERS - 1
		var angle: float = (index + 0.5) * step
		var reach: float = radius

		if not is_gate_side:
			angle += random.randf_range(-0.06, 0.06)
			reach *= 1.0 + random.randf_range(-CORNER_JITTER, CORNER_JITTER)

		_corners.append(at(cos(angle) * reach, sin(angle) * reach))


func _gate_spot() -> Vector2:
	return (_corners[CORNERS - 1] + _corners[0]) * 0.5


## Vem do lado da vila inicial, cruza a vala, passa o portão e o largo e sobe até a casa do chefe.
func _lay_road() -> void:
	var out: float = (_gate_spot() - place.center).length()
	var bend: float = random.randf_range(6.0, 14.0) * (1.0 if random.randf() < 0.5 else -1.0)

	(
		streets
		. add_street(
			PackedVector2Array(
				[
					at(out + ROAD_REACH, bend * 1.5),
					at(out + 24.0, bend * 0.4),
					at(out + DITCH_OUT * 2.0, 0.0),
					at(out - 10.0, 0.0),
					_plaza + _gate * 6.0,
				]
			),
			ROAD_HALF,
			false
		)
	)
	streets.add_street(
		PackedVector2Array([_plaza - _gate * 6.0, _mound + _gate * (MOUND_TOP - 3.0)]),
		ROAD_HALF * 0.8,
		false
	)
	settle_streets()


## Cada lado do polígono: pedaços de muro de canto a canto, o portão no meio do lado da estrada,
## torre em cada canto e estacas na beira de fora da vala.
func _raise_walls() -> void:
	var gate: Vector2 = _gate_spot()
	var along: Vector2 = (_corners[0] - _corners[CORNERS - 1]).normalized()
	# O muro encosta nas torres do portão: o vão que a run deixa na ponta é o que a torre já toma.
	var reach: float = GATE_TOWER_OUT + GATE_TOWER_HALF.x - TOWER_CLEAR

	_put(WildsOutlawParts.Part.FORT_GATEHOUSE, gate, _gate)

	# Só as torres do portão tomam chão: o vão entre elas é a passagem.
	for side: float in [-1.0, 1.0]:
		houses.append(
			WildsPlaceLot.new(gate + along * side * GATE_TOWER_OUT, _gate, GATE_TOWER_HALF)
		)
		house_parts.append(WildsOutlawParts.Part.FORT_GATEHOUSE)

	_put(
		WildsOutlawParts.Part.FORT_BRIDGE,
		gate + _gate * DITCH_OUT,
		_gate,
		Vector3.ONE,
		-relief(gate + _gate * DITCH_OUT)
	)
	_wall_run(_corners[CORNERS - 1], gate - along * reach, _gate)
	_wall_run(gate + along * reach, _corners[0], _gate)

	for index in range(1, CORNERS):
		var out: Vector2 = (_corners[index - 1] + _corners[index] - place.center * 2.0).normalized()

		_wall_run(_corners[index - 1], _corners[index], _side_out(index, out))

	for corner in _corners:
		_put_lot(WildsOutlawParts.Part.FORT_TOWER, corner, (corner - place.center).normalized())

	for index in 4:
		var side: float = -1.0 if index % 2 == 0 else 1.0

		@warning_ignore("integer_division")
		_put(
			WildsOutlawParts.Part.TORCH,
			gate + _gate * [DITCH_OUT * 2.0 + 1.5, -4.0][index / 2] + along * side * 3.4,
			_gate
		)


## A direção de fora do lado `index` (perpendicular a ele, para longe do centro).
func _side_out(index: int, rough: Vector2) -> Vector2:
	var normal: Vector2 = (_corners[index] - _corners[index - 1]).normalized().orthogonal()

	return normal if normal.dot(rough) > 0.0 else -normal


## Pedaços de muro iguais de `from` a `to`, esticados para fechar a conta, com a frente para `out`.
func _wall_run(from: Vector2, to: Vector2, out: Vector2) -> void:
	var along: Vector2 = (to - from).normalized()
	var start: Vector2 = from + along * TOWER_CLEAR
	var length: float = from.distance_to(to) - TOWER_CLEAR * 2.0
	var count: int = maxi(roundi(length / WALL_PIECE), 1)
	var stretch: float = length / count / WALL_PIECE

	for index in count:
		var part: int = WildsOutlawParts.Part.FORT_WALL

		_wall_count += 1
		part = WildsOutlawParts.Part.FORT_WALL_LADDER if _wall_count % LADDER_EVERY == 0 else part
		_put_lot(
			part,
			start + along * WALL_PIECE * stretch * (index + 0.5),
			out,
			Vector3(stretch, 1.0, 1.0)
		)
		_put_stakes(start + along * WALL_PIECE * stretch * (index + 0.5), out, index)


## Uma fileira de estacas na beira de fora da vala, a cada dois pedaços de muro.
func _put_stakes(wall: Vector2, out: Vector2, index: int) -> void:
	if index % 2 == 0:
		_put(WildsOutlawParts.Part.STAKES, wall + out * (DITCH_OUT + DITCH_HALF + 1.4), out)


## A casa do chefe no topo do morro, virada para o portão, com as costas do morro tomadas.
func _raise_hall() -> void:
	_put_lot(WildsOutlawParts.Part.FORT_HALL, _mound, _gate)
	_floors.append(houses[-1])

	for index in HALL_BACK.size():
		var angle: float = (
			PI * (0.42 + 1.16 * (index + random.randf_range(0.3, 0.7)) / HALL_BACK.size())
		)
		var out: Vector2 = way(cos(angle), sin(angle)).normalized()
		var spot: Vector2 = _mound + out * random.randf_range(17.0, 20.0)

		if is_hillside(spot):
			_put_lot(
				HALL_BACK[index], spot, -out, Vector3(1.0, random.randf_range(0.55, 0.8), 1.0), -1.6
			)
		else:
			_plant_hall_back(spot)


## Um punhado de pinheiros altos e moitas na encosta do morro do chefe.
func _plant_hall_back(spot: Vector2) -> void:
	for index in HALL_PINES * 2:
		var foot: Vector2 = (
			spot + Vector2.from_angle(random.randf() * TAU) * random.randf_range(0.0, 5.0)
		)

		if index < HALL_PINES:
			put_free(
				WildsPlaceParts.Part.UMBRELLA_PINE,
				foot,
				random.randf() * TAU,
				1.6,
				Vector3.ONE * random.randf_range(0.9, 1.3)
			)
		else:
			plant_free(WildsFlora.Kind.BUSH, foot, random.randf_range(0.8, 1.4), 0.9)


## Forja num lado do largo, curral no outro, e os galpões de saque encostados no muro.
func _raise_works() -> void:
	var radius: float = place.core_half * WALL_SHARE

	_find_room(WildsOutlawParts.Part.FORT_FORGE, _forge_spot)
	_find_room(WildsOutlawParts.Part.FORT_CORRAL, _corral_spot)

	for index in (CORNERS - 1) * SHEDS_ALONG.size():
		@warning_ignore("integer_division")
		var edge: int = 1 + index / SHEDS_ALONG.size()
		var from: Vector2 = _corners[edge - 1]
		var along: float = SHEDS_ALONG[index % SHEDS_ALONG.size()] + random.randf_range(-0.05, 0.05)
		var spot: Vector2 = from.lerp(_corners[edge], 0.5 + along)
		var inward: Vector2 = -_side_out(edge, spot - place.center)

		_try_lot(WildsOutlawParts.Part.FORT_SHED, spot + inward * 8.5, inward, _plaza)

	_line_street(radius)


## Os dois lados da rua do portão ao largo, cada peça virada para ela.
func _line_street(radius: float) -> void:
	var start: float = (_gate_spot() - place.center).length() - 16.0
	var count: int = floori((start - radius * 0.2) / STREET_PITCH)

	for index in count * 2:
		var side: float = -1.0 if index % 2 == 0 else 1.0
		@warning_ignore("integer_division")
		var slot: int = index / 2
		var part: int = STREET[(slot * 2 + index % 2) % STREET.size()]
		var off: float = ROAD_HALF + 1.4 + HALF_BY_PART[part].y

		_try_lot(part, at(start - slot * STREET_PITCH, side * off), -_side * side, _plaza)


func _forge_spot() -> Vector2:
	return _plaza + _side * random.randf_range(20.0, 34.0) + _gate * random.randf_range(-14.0, 14.0)


func _corral_spot() -> Vector2:
	return _plaza - _side * random.randf_range(28.0, 42.0) + _gate * random.randf_range(-6.0, 24.0)


func _fill_yard() -> void:
	for entry: Array in YARD:
		range(entry[1]).map(func(_copy: int) -> void: _find_room(entry[0], _yard_spot))


## Ponto do pátio longe do muro e fora do morro.
func _yard_spot() -> Vector2:
	var radius: float = place.core_half * WALL_SHARE

	return (
		place.center
		+ Vector2.from_angle(random.randf() * TAU) * radius * sqrt(random.randf_range(0.04, 0.62))
	)


## Tenta `spot_of` até achar onde a peça caiba, virada para o largo.
func _find_room(part: int, spot_of: Callable) -> void:
	for _try in TRIES:
		var spot: Vector2 = spot_of.call()
		var facing: Vector2 = (_plaza - spot).normalized().rotated(random.randf_range(-0.35, 0.35))

		if spot.distance_to(_mound) > MOUND_FOOT and _try_lot(part, spot, facing, _plaza):
			return


func _loose_spot() -> Vector2:
	return _yard_spot()


## Além da vala: bosques em volta, pedra solta só do lado do morro, e moitas.
func _scatter_outside() -> void:
	var outside: float = place.core_half * WALL_SHARE + DITCH_OUT + DITCH_HALF + 8.0

	for index in GROVES:
		var angle: float = lerpf(0.4, TAU - 0.4, (index + random.randf()) / GROVES)
		var spot: Vector2 = _around(angle, outside + random.randf_range(8.0, 40.0))

		if is_hillside(spot):
			_put_lot(
				OUTCROPS[index % OUTCROPS.size()],
				spot,
				Vector2.from_angle(random.randf() * TAU),
				Vector3.ONE,
				-0.7
			)
		else:
			_plant_grove(spot)

	for index in BUSHES:
		var kind: WildsFlora.Kind = (
			WildsFlora.Kind.FLOWER_BUSH if index % 4 == 3 else WildsFlora.Kind.BUSH
		)

		plant_free(
			kind,
			_around(random.randf_range(0.3, TAU - 0.3), outside + random.randf_range(-3.0, 30.0)),
			random.randf_range(0.8, 1.6),
			0.9
		)


## Ponto a `angle` radianos do portão e `reach` metros do centro.
func _around(angle: float, reach: float) -> Vector2:
	return at(cos(angle) * reach, sin(angle) * reach)
