class_name WildsPostLayout
extends WildsOutlawLayout
## Posto dos soldados na estrada: forte baixo de pedra e cal como os fortes coloniais do litoral
## (muro grosso de alvenaria com cordão e parapeito caiado, baluarte com guarita em cada canto,
## portão de arco de cantaria com o brasão, canhões), pátio de armas calçado com o mastro, a casa
## do comandante e o quartel caiados como o casario da cidade histórica, estrebaria, rancho e campo
## de treino; na estrada, a cancela com a guarita. O posto tomado é o mesmo depois dos bandidos:
## bandeira trocada, portão arrombado, fogo apagado, uma guarita caída, um trecho de muro no chão,
## tendas e restos de luta. Números do Claude, o dono não escolheu.

## Meia medida do muro: para fora do portão e de lado.
const WALL_HALF: Vector2 = Vector2(38.0, 34.0)
const WALL_PIECE: float = 8.0
## O baluarte toma estes metros de cada muro a partir do canto (STUB de tools_src/post_fort.py) e
## a peça dele vai deste tanto para fora do canto (o meio da ponta de lança).
const BASTION_STUB: float = 6.5
const BASTION_MIDDLE: float = 2.4
const GATE_HALF: float = 6.0
## Os cantos, em (para fora, de lado), na volta: frente, lado de menos, fundo, lado de mais.
const CORNERS: Array[Vector2] = [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]
## Altura da passarela (WALK de post_fort.py) e o recuo do canhão para dentro do parapeito.
const WALK: float = 3.55
const CANNON_BACK: float = 0.45
## Ladrilho de calçada (cobbles.gltf) e onde ele vai, em (para fora, de lado): o pátio de armas, o
## caminho até o portão e o da casa do comandante.
const PAVING: float = 6.0
const PAVED: Array[Vector2] = [
	Vector2(3, -9), Vector2(3, -3), Vector2(3, 3), Vector2(3, 9),
	Vector2(9, -9), Vector2(9, -3), Vector2(9, 3), Vector2(9, 9),
	Vector2(15, -9), Vector2(15, -3), Vector2(15, 3), Vector2(15, 9),
	Vector2(21, -9), Vector2(21, -3), Vector2(21, 3), Vector2(21, 9),
	Vector2(27, -3), Vector2(27, 3), Vector2(33, -3), Vector2(33, 3),
	Vector2(-3, -3), Vector2(-3, 3), Vector2(-9, -3), Vector2(-9, 3),
	Vector2(-15, -3), Vector2(-15, 3), Vector2(-21, -3), Vector2(-21, 3),
]
const SQUARE: Vector2 = Vector2(12.0, 0.0)
const BARRIER_OUT: float = 24.0
const ROAD_HALF: float = 2.4
const ROAD_REACH: float = 70.0
## Terra pisada até x metros para fora do meio do muro, capim a partir de y.
const WORN_EDGE: Vector2 = Vector2(1.0, 3.2)
const BARRACKS: Array[int] = [
	WildsPlaceParts.Part.HOUSE_TERREA,
	WildsPlaceParts.Part.HOUSE_TERREA_B,
	WildsPlaceParts.Part.HOUSE_TERREA,
	WildsPlaceParts.Part.HOUSE_TERREA_B,
]
## Miudeza do pátio dos soldados e a do posto tomado (como CLUTTER: peça, raio, chance).
const POST_CLUTTER: Array[Array] = [
	[WildsPlaceParts.Part.BARREL, 0.6, 0.25],
	[WildsPlaceParts.Part.CRATE, 0.7, 0.25],
	[WildsPlaceParts.Part.BUCKET, 0.4, 0.2],
	[WildsOutlawParts.Part.WOODPILE, 1.2, 0.15],
	[WildsOutlawParts.Part.STOOLS, 1.3, 0.15],
]
const TAKEN_CLUTTER: Array[Array] = [
	[WildsOutlawParts.Part.POST_DEBRIS, 2.0, 0.3],
	[WildsOutlawParts.Part.BONES, 1.0, 0.1],
	[WildsOutlawParts.Part.CLOTH_HEAP, 1.4, 0.15],
	[WildsPlaceParts.Part.CRATE, 0.7, 0.15],
	[WildsPlaceParts.Part.BARREL, 0.6, 0.15],
	[WildsOutlawParts.Part.STOOLS, 1.3, 0.15],
]
## As tendas que os bandidos armaram no pátio tomado.
const TENTS: Array[int] = [
	WildsOutlawParts.Part.TENT_RIDGE,
	WildsOutlawParts.Part.TENT_ROUND,
	WildsOutlawParts.Part.TENT_RIDGE,
	WildsOutlawParts.Part.LOOT_PILE,
	WildsOutlawParts.Part.TENT_ROUND,
	WildsOutlawParts.Part.LOOT_PILE,
	WildsOutlawParts.Part.CAGE,
	WildsOutlawParts.Part.TENT_RIDGE,
]
const TRIES: int = 30
const LOOSE_CLUTTER: int = 60
const DEBRIS: int = 22
const PINES: int = 10
const BUSHES: int = 34

var taken: bool = false


static func of(of_place: WildsPlace) -> WildsPostLayout:
	var layout: WildsPostLayout = WildsPostLayout.new(
		of_place, WildsPlacePlan.side_toward(of_place, Vector2.ZERO)
	)

	layout.taken = of_place.kind == WildsPlace.Kind.POST_TAKEN
	layout._draw()

	return layout


## Terra batida dentro do muro e numa faixa no pé dele; capim em manchas encostado no muro (por todo
## lado no posto tomado, que ninguém mais varre).
func earth_share(spot: Vector2) -> float:
	var local: Vector2 = local_of(spot)
	var outside: float = maxf(absf(local.x) - WALL_HALF.x, absf(local.y) - WALL_HALF.y)
	var edge: float = sin(spot.x * 0.7) * sin(spot.y * 0.9) * 0.6
	var share: float = 1.0 - smoothstep(WORN_EDGE.x, WORN_EDGE.y, outside + edge)
	var neglect: float = 0.7 if taken else smoothstep(-9.0, -3.0, outside)

	share -= _tuft_cut(spot) * neglect

	return maxf(share, _trail_share(spot, edge))


## O ponto em metros para fora do portão (x) e de lado (y), do centro.
func local_of(spot: Vector2) -> Vector2:
	var offset: Vector2 = spot - place.center

	return Vector2(offset.dot(_gate), offset.dot(_side))


func _clutter() -> Array[Array]:
	return TAKEN_CLUTTER if taken else POST_CLUTTER


func _draw() -> void:
	_tufts.seed = random.randi()
	_tufts.frequency = TUFT_FREQUENCY
	_lay_road()
	_raise_walls()
	_raise_houses()
	_pave()
	_fill_yard()

	if taken:
		_leave_the_fight()

	_scatter_clutter(LOOSE_CLUTTER, _loose_spot)
	_scatter_outside()


## A estrada vem do lado da vila inicial até o portão; a cancela fica nela, antes do posto.
func _lay_road() -> void:
	var bend: float = random.randf_range(5.0, 12.0) * (1.0 if random.randf() < 0.5 else -1.0)
	var barrier: Vector2 = at(WALL_HALF.x + BARRIER_OUT, 0.0)

	(
		streets
		. add_street(
			PackedVector2Array(
				[
					at(WALL_HALF.x + ROAD_REACH, bend * 1.6),
					at(WALL_HALF.x + BARRIER_OUT + 12.0, bend * 0.3),
					barrier,
					at(WALL_HALF.x + 2.4, 0.0),
				]
			),
			ROAD_HALF,
			false
		)
	)
	settle_streets()
	put(
		(
			WildsOutlawParts.Part.POST_BARRIER_BROKEN
			if taken
			else WildsOutlawParts.Part.POST_BARRIER
		),
		barrier,
		WildsPlaceSink.yaw_toward(_gate)
	)
	put_on_street(
		WildsPlaceParts.Part.SIGNPOST, at(WALL_HALF.x + BARRIER_OUT + 4.0, -ROAD_HALF - 1.2), 0.0, 0.5
	)


## Baluarte em cada canto, muro de um a outro com o portão no meio da frente e canhões na passarela.
## No posto tomado um baluarte perdeu a guarita e um trecho de um dos outros lados caiu.
func _raise_walls() -> void:
	var ruin: int = random.randi() % CORNERS.size()
	var breach_side: int = 1 + random.randi() % (CORNERS.size() - 1)

	for index in CORNERS.size():
		var corner: Vector2 = at(CORNERS[index].x * WALL_HALF.x, CORNERS[index].y * WALL_HALF.y)
		var facing: Vector2 = way(CORNERS[index].x, CORNERS[index].y).normalized()
		var bastion: int = (
			WildsOutlawParts.Part.POST_BASTION_RUIN
			if taken and index == ruin
			else WildsOutlawParts.Part.POST_BASTION
		)

		houses.append(
			WildsPlaceLot.new(
				corner + facing * BASTION_MIDDLE,
				facing,
				HALF_BY_PART[WildsOutlawParts.Part.POST_BASTION]
			)
		)
		house_parts.append(bastion)
		_put(bastion, corner, facing)
		_wall_side(index, taken and index == breach_side)


## O lado `index` (do canto `index` ao seguinte); o da frente tem o portão no meio.
func _wall_side(index: int, has_breach: bool) -> void:
	var first: Vector2 = CORNERS[index]
	var second: Vector2 = CORNERS[(index + 1) % CORNERS.size()]
	var from: Vector2 = at(first.x * WALL_HALF.x, first.y * WALL_HALF.y)
	var to: Vector2 = at(second.x * WALL_HALF.x, second.y * WALL_HALF.y)
	var out: Vector2 = way((first.x + second.x) * 0.5, (first.y + second.y) * 0.5).normalized()
	var along: Vector2 = (to - from).normalized()
	var middle: Vector2 = (from + to) * 0.5

	if index > 0:
		_wall_run(from + along * BASTION_STUB, to - along * BASTION_STUB, out, has_breach, false)
		return

	_raise_gate(middle, along)
	_wall_run(from + along * BASTION_STUB, middle - along * GATE_HALF, out, false, true)
	_wall_run(middle + along * GATE_HALF, to - along * BASTION_STUB, out, false, true)


## Pedaços iguais de muro de `from` a `to`, esticados para fechar a conta; canhão em cada um
## (`armed`) ou só no do meio, e o do meio no chão se `has_breach`.
func _wall_run(from: Vector2, to: Vector2, out: Vector2, has_breach: bool, armed: bool) -> void:
	var along: Vector2 = (to - from).normalized()
	var length: float = from.distance_to(to)
	var count: int = maxi(roundi(length / WALL_PIECE), 1)
	var stretch: float = length / count / WALL_PIECE

	for index in count:
		var spot: Vector2 = from + along * WALL_PIECE * stretch * (index + 0.5)
		var is_middle: bool = index == count / 2
		var part: int = (
			WildsOutlawParts.Part.POST_WALL_BREACH
			if has_breach and is_middle
			else WildsOutlawParts.Part.POST_WALL
		)

		_put_lot(part, spot, out, Vector3(stretch, 1.0, 1.0))

		if (armed or is_middle) and part == WildsOutlawParts.Part.POST_WALL:
			_put(WildsOutlawParts.Part.POST_CANNON, spot - out * CANNON_BACK, out, Vector3.ONE, WALK)


## O portão no meio da frente: só os dois blocos dele tomam chão, o arco é passagem.
func _raise_gate(middle: Vector2, along: Vector2) -> void:
	_put(
		WildsOutlawParts.Part.POST_GATE_BROKEN if taken else WildsOutlawParts.Part.POST_GATE,
		middle,
		_gate
	)

	for side: float in [-1.0, 1.0]:
		houses.append(WildsPlaceLot.new(middle + along * side * 4.0, _gate, Vector2(2.0, 2.2)))
		house_parts.append(WildsOutlawParts.Part.POST_GATE)

	for side: float in [-1.0, 1.0]:
		put_on_street(
			WildsPlaceParts.Part.LAMP_POST, at(WALL_HALF.x - 5.0, side * 5.5), 0.0, 0.4
		)


## A casa do comandante no fundo, de frente para o portão, entre duas térreas; o quartel em fila
## encostado no muro de um lado, a estrebaria no do outro.
func _raise_houses() -> void:
	var back: float = -WALL_HALF.x + 4.0
	var wall_in: float = WALL_HALF.y - 3.0

	_house(WildsPlaceParts.Part.HOUSE_SOBRADO_8, at(back + 5.0, 0.0), _gate)

	for side: float in [-1.0, 1.0]:
		_house(WildsPlaceParts.Part.HOUSE_TERREA, at(back + 4.5, side * 9.5), _gate)

	for index in BARRACKS.size():
		_house(BARRACKS[index], at(-17.0 + index * 6.0, wall_in - 4.5), -_side)

	_put_lot(WildsOutlawParts.Part.POST_STABLE, at(-8.0, -wall_in + 2.9), _side)


## Casa de cidade num terreno do pátio: o modelo dela tem a origem no meio da frente.
func _house(part: int, center: Vector2, facing: Vector2) -> void:
	houses.append(WildsPlaceLot.new(center, facing, HALF_BY_PART[part]))
	house_parts.append(part)
	_put(part, center + facing * HALF_BY_PART[part].y, facing)


## Calçada de pedra no pátio de armas e nos caminhos, o mastro da bandeira no meio.
func _pave() -> void:
	var yaw: float = WildsPlaceSink.yaw_toward(_gate)

	for tile in PAVED:
		put(WildsOutlawParts.Part.COBBLES, at(tile.x, tile.y), yaw)

	_put_lot(
		WildsOutlawParts.Part.POST_FLAG_BANDIT if taken else WildsOutlawParts.Part.POST_FLAG,
		at(SQUARE.x, SQUARE.y),
		_gate
	)


## Rancho (fogo e mesa), poço, feno e mantimentos; o campo de treino só no posto de pé.
func _fill_yard() -> void:
	var kitchen: Vector2 = at(16.0, -21.0)

	if taken:
		put(WildsOutlawParts.Part.POST_FIRE_OUT, kitchen, random.randf() * TAU)
		take(kitchen, 1.6)
	else:
		_put_lot(WildsOutlawParts.Part.FIRE, kitchen, _side)
		_put_lot(WildsOutlawParts.Part.POST_TRAINING, at(28.0, -25.0), _side)

	_put_lot(WildsOutlawParts.Part.POST_TABLE, kitchen + _side * -4.6, _side)
	_put_lot(WildsPlaceParts.Part.WELL, at(22.0, 14.0), -_gate)

	for spot: Vector2 in [at(-19.0, -26.5), at(4.0, -27.0)]:
		put_free(WildsPlaceParts.Part.HAYSTACK, spot, random.randf() * TAU, 1.3)

	for index in 8:
		var spot: Vector2 = at(-14.0 + random.randf_range(-5.0, 5.0), -20.0 + random.randf_range(-2.5, 2.5))
		var part: int = WildsPlaceParts.Part.CRATE if index % 2 == 0 else WildsPlaceParts.Part.BARREL

		put_free(part, spot, random.randf() * TAU, 0.7)


## Tendas e saque dos bandidos pelo pátio, uma carroça virada no portão e os restos da luta do
## portão até o pátio de armas.
func _leave_the_fight() -> void:
	for part in TENTS:
		_find_room(part)

	_try_lot(WildsOutlawParts.Part.WAGON_WRECK, at(WALL_HALF.x - 9.0, 11.0), -_side, at(SQUARE.x, 0.0))

	for _try in DEBRIS:
		var spot: Vector2 = at(random.randf_range(SQUARE.x - 8.0, WALL_HALF.x + 12.0), random.randf_range(-12.0, 12.0))

		put_free(WildsOutlawParts.Part.POST_DEBRIS, spot, random.randf() * TAU, 1.6)


func _find_room(part: int) -> void:
	for _try in TRIES:
		var spot: Vector2 = _loose_spot()
		var facing: Vector2 = (at(SQUARE.x, SQUARE.y) - spot).normalized().rotated(random.randf_range(-0.4, 0.4))

		if _try_lot(part, spot, facing, at(SQUARE.x, SQUARE.y)):
			return


func _loose_spot() -> Vector2:
	return at(
		random.randf_range(-WALL_HALF.x + 5.0, WALL_HALF.x - 5.0),
		random.randf_range(-WALL_HALF.y + 5.0, WALL_HALF.y - 5.0)
	)


## Araucárias e moitas em volta, longe da estrada.
func _scatter_outside() -> void:
	var reach: float = WALL_HALF.length() + 8.0

	for index in PINES:
		var angle: float = lerpf(0.6, TAU - 0.6, (index + random.randf()) / PINES)

		put_free(
			WildsPlaceParts.Part.UMBRELLA_PINE,
			at(cos(angle) * (reach + random.randf_range(2.0, 24.0)), sin(angle) * (reach + random.randf_range(2.0, 24.0))),
			random.randf() * TAU,
			1.5,
			Vector3.ONE * random.randf_range(0.8, 1.25)
		)

	for index in BUSHES:
		var angle: float = random.randf_range(0.4, TAU - 0.4)
		var kind: WildsFlora.Kind = WildsFlora.Kind.FLOWER_BUSH if index % 4 == 3 else WildsFlora.Kind.BUSH
		var away: float = reach + random.randf_range(-6.0, 20.0)

		plant_free(kind, at(cos(angle) * away, sin(angle) * away), random.randf_range(0.8, 1.6), 0.9)
