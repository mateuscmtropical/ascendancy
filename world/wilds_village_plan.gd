class_name WildsVillagePlan
extends RefCounted
## A planta da vila: rua de pedra que entra pelo pórtico, dobra de leve, abre num largo redondo e
## sai do outro lado; duas ruelas de terra que dão a volta por trás; casas de frente para a rua,
## coladas na rua principal e soltas na ruela; quintal cercado atrás de cada uma. Quais casas e
## quais marcos, quem diz é o tema da vila (WildsVillageTheme).
## Medidas: a rua principal tem 124 m de porta a porta (a de Hateno, em Zelda Breath of the Wild,
## tem 200 m e 24 prédios), e a rua é larga o bastante para a altura das casas fechá-la (1 para
## 1,2). Números do Claude, o dono não escolheu.

## Folga do miolo até o muro baixo.
const WALL_INSET: float = 3.0
const WALL_THICKNESS: float = 0.55
const WALL_HEIGHT: float = 1.0
const GATE_GAP: float = 10.0
## Metros fora do miolo até onde há lavoura e arvoredo.
const OUTSKIRTS: float = 62.0
## Metade da rua: pista de 5,6 m e 1,4 m de calçada de cada lado (WildsPlaceSidewalk).
const MAIN_HALF: float = 4.2
const LANE_HALF: float = 1.5
const APPROACH_HALF: float = 2.3
const SQUARE_RADIUS: float = 14.5
## Da beira da rua à fachada: a pedra chega na soleira na principal; jardim na ruela.
const MAIN_SETBACK: float = 0.6
const LANE_SETBACK: float = 2.6
const MAIN_GAP: Vector2 = Vector2(0.9, 2.2)
const LANE_GAP: Vector2 = Vector2(4.0, 8.0)
## Ruas em metros para fora do portão (x) e de lado (y).
const MAIN_STREET: Array[Vector2] = [
	Vector2(66.0, 0.0),
	Vector2(46.0, -5.0),
	Vector2(14.0, 0.0),
	Vector2(-14.0, 2.0),
	Vector2(-46.0, 7.0),
	Vector2(-66.0, 0.0),
]
const APPROACHES: Array[Array] = [
	[Vector2(65.0, 0.0), Vector2(84.0, 2.0), Vector2(104.0, 9.0), Vector2(122.0, 12.0)],
	[Vector2(-65.0, 0.0), Vector2(-84.0, -5.0), Vector2(-108.0, -6.0)],
]
## A ruela começa na beira da pedra, não no meio dela.
const LANES: Array[Array] = [
	[
		Vector2(48.0, 0.8),
		Vector2(49.0, 20.0),
		Vector2(39.0, 36.0),
		Vector2(8.0, 41.0),
		Vector2(-22.0, 39.0),
		Vector2(-44.0, 30.0),
		Vector2(-47.0, 12.2),
	],
	[
		Vector2(47.0, -10.0),
		Vector2(47.0, -24.0),
		Vector2(32.0, -39.0),
		Vector2(0.0, -41.0),
		Vector2(-28.0, -38.0),
		Vector2(-46.0, -22.0),
		Vector2(-46.0, 1.8),
	],
	[Vector2(10.2, 12.4), Vector2(13.0, 26.0), Vector2(8.0, 41.0)],
	[Vector2(-2.0, -15.8), Vector2(-5.0, -26.0), Vector2(-2.0, -41.0)],
]
## Caminhos a pé dos moradores, de ida (metros para fora do portão, de lado): sem casa nem colisão.
const WALKS: Array[Array] = [
	[
		Vector2(59.0, 0.0),
		Vector2(46.0, -2.9),
		Vector2(14.0, 2.0),
		Vector2(5.0, 4.4),
		Vector2(-5.0, 4.4),
		Vector2(-14.0, 4.0),
		Vector2(-46.0, 9.0),
		Vector2(-58.0, 4.8),
	],
	[
		Vector2(-58.0, 0.6),
		Vector2(-46.0, 5.0),
		Vector2(-14.0, 0.2),
		Vector2(-4.0, -2.6),
		Vector2(1.5, -5.2),
		Vector2(14.0, -2.0),
		Vector2(46.0, -7.0),
		Vector2(59.0, -4.4),
	],
	[Vector2(49.0, 20.0), Vector2(39.0, 36.0), Vector2(8.0, 41.0), Vector2(-22.0, 39.0)],
	[Vector2(-46.0, -22.0), Vector2(-28.0, -38.0), Vector2(0.0, -41.0), Vector2(32.0, -39.0)],
]
## Onde dois moradores param de frente um para o outro: dois a dois.
const CHATS: Array[Vector2] = [
	Vector2(-9.6, 4.6), Vector2(-10.4, 5.6), Vector2(31.0, -0.4), Vector2(32.2, -1.0)
]
static var _plans: Dictionary[Vector2, WildsPlaceLayout] = {}
static var _lock: Mutex = Mutex.new()


## A planta da vila, feita uma vez só (não depende do relevo nem da semente do mundo).
static func of(place: WildsPlace) -> WildsPlaceLayout:
	var layout: WildsPlaceLayout

	_lock.lock()
	layout = _plans.get(place.center)

	if layout == null:
		layout = _draw(WildsPlaceLayout.new(place, gate_of(place)))
		_plans[place.center] = layout

	_lock.unlock()

	return layout


## Os caminhos a pé da vila no mundo, cada um só de ida.
static func walks(place: WildsPlace) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []

	found.assign(WALKS.map(_placed.bind(of(place))))

	return found


## Os pontos de conversa da vila no mundo, dois a dois.
static func chats(place: WildsPlace) -> PackedVector2Array:
	return _placed(CHATS, of(place))


static func gate_of(place: WildsPlace) -> Vector2:
	return WildsPlacePlan.side_toward(place, Vector2.ZERO)


## O muro baixo de pedra seca em volta da vila, com um vão em cada ponta da rua principal.
static func wall_of(place: WildsPlace) -> WildsPlaceWall.Spec:
	var spec: WildsPlaceWall.Spec = WildsPlaceWall.Spec.new()
	var gate: Vector2 = gate_of(place)

	spec.rect = place.core().grow(-WALL_INSET)
	spec.thickness = WALL_THICKNESS
	spec.height = WALL_HEIGHT
	spec.piece_length = 5.0
	spec.gates = [gate, -gate]
	spec.gate_gap = GATE_GAP

	return spec


static func _draw(layout: WildsPlaceLayout) -> WildsPlaceLayout:
	_lay_streets(layout)
	_lay_sidewalks(layout)
	_ring_the_square(layout)
	_line_street(layout, MAIN_STREET, true)

	for lane: Array in LANES:
		_line_street(layout, lane, false)

	WildsVillageDressing.dress(layout)

	return layout


static func _lay_streets(layout: WildsPlaceLayout) -> void:
	layout.streets.add_square(layout.at(0.0, 0.0), SQUARE_RADIUS)
	layout.streets.add_street(_placed(MAIN_STREET, layout), MAIN_HALF, true)

	for lane: Array in LANES:
		layout.streets.add_street(_placed(lane, layout), LANE_HALF, false)

	for approach: Array in APPROACHES:
		layout.streets.add_street(_placed(approach, layout), APPROACH_HALF, false)

	layout.settle_streets()


## As calçadas, abertas na boca de cada ruela.
static func _lay_sidewalks(layout: WildsPlaceLayout) -> void:
	var gaps: PackedVector3Array = PackedVector3Array()

	for lane: Array in LANES:
		var mouths: PackedVector2Array = _placed([lane[0], lane[-1]], layout)

		gaps.append(Vector3(mouths[0].x, mouths[0].y, LANE_HALF + WildsPlaceSidewalk.WIDTH))
		gaps.append(Vector3(mouths[1].x, mouths[1].y, LANE_HALF + WildsPlaceSidewalk.WIDTH))

	WildsPlaceSidewalk.ring_square(layout, layout.at(0.0, 0.0), SQUARE_RADIUS, gaps)
	gaps.append(Vector3(layout.place.center.x, layout.place.center.y, SQUARE_RADIUS + 0.4))
	WildsPlaceSidewalk.line_street(layout, _placed(MAIN_STREET, layout), MAIN_HALF, gaps)


## Casas e marcos em roda do largo, pelo ângulo a partir da porta principal.
static func _ring_the_square(layout: WildsPlaceLayout) -> void:
	var ring: Dictionary = WildsVillageTheme.of(layout.place)[&"square"]

	for degrees: float in ring:
		var angle: float = deg_to_rad(degrees)
		var out: Vector2 = layout.way(cos(angle), sin(angle))
		var front: Vector2 = layout.place.center + out * (SQUARE_RADIUS + 1.4)

		if layout.put_house(ring[degrees], front, -out, 0.2):
			_block(layout, ring[degrees], layout.houses.back())


## As caixas de colisão de um marco ou da casa que não é caixa.
static func _block(layout: WildsPlaceLayout, part: int, lot: WildsPlaceLot) -> void:
	var own: Array = WildsPlaceParts.spec_of(part).get("blocks", [])

	for block: Array in WildsVillageTheme.BLOCKS.get(part, own):
		layout.put(
			WildsPlaceParts.Part.COLLIDER,
			lot.at(block[0].x, block[0].y),
			WildsPlaceSink.yaw_toward(lot.facing),
			block[1]
		)


## Casas dos dois lados de cada trecho reto da rua.
static func _line_street(layout: WildsPlaceLayout, street: Array, is_main: bool) -> void:
	var points: PackedVector2Array = _placed(street, layout)

	for index in points.size() - 1:
		var pick: int = layout.random.randi() % 1000

		# Começos diferentes na paleta: a rua não abre com duas casas iguais, uma de cada lado.
		_row_of_houses(layout, points[index], points[index + 1], 1.0, is_main, pick)
		_row_of_houses(layout, points[index], points[index + 1], -1.0, is_main, pick + 2)


## Casas lado a lado de um lado do trecho, cada uma no primeiro vão em que couber.
static func _row_of_houses(
	layout: WildsPlaceLayout, start: Vector2, finish: Vector2, side: float, is_main: bool, pick: int
) -> void:
	var along: Vector2 = start.direction_to(finish)
	var out: Vector2 = along.orthogonal() * side
	var setback: float = MAIN_HALF + MAIN_SETBACK if is_main else LANE_HALF + LANE_SETBACK
	var palette: Array = WildsVillageTheme.of(layout.place)[&"main" if is_main else &"lane"]
	var gaps: Vector2 = MAIN_GAP if is_main else LANE_GAP
	var cursor: float = 0.0

	while cursor < start.distance_to(finish):
		var part: int = palette[pick % palette.size()]
		var width: float = WildsPlaceParts.size_of(part).x
		var front: Vector2 = start + along * (cursor + width * 0.5) + out * setback

		if layout.put_house(part, front, -out, gaps.x * 0.8):
			_block(layout, part, layout.houses.back())
			cursor += width + layout.random.randf_range(gaps.x, gaps.y)
			pick += 1
		else:
			cursor += 1.0
			pick += int(layout.random.randf() < 0.3)


static func _placed(points: Array, layout: WildsPlaceLayout) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()

	for point: Vector2 in points:
		found.append(layout.at(point.x, point.y))

	return found
