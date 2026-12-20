class_name WildsVillagePlan
extends RefCounted
## A planta da vila: rua de pedra que entra pelo pórtico, dobra de leve, abre num largo redondo e
## sai do outro lado; duas ruelas de terra que dão a volta por trás; casas de frente para a rua,
## coladas na rua principal e soltas na ruela; quintal cercado atrás de cada uma.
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
const MAIN_HALF: float = 3.8
const LANE_HALF: float = 1.5
const APPROACH_HALF: float = 2.3
const SQUARE_RADIUS: float = 14.5
## Da beira da rua à fachada: a pedra chega na soleira na principal; jardim na ruela.
const MAIN_SETBACK: float = 0.8
const LANE_SETBACK: float = 2.6
const MAIN_GAP: Vector2 = Vector2(0.9, 2.2)
const LANE_GAP: Vector2 = Vector2(4.0, 8.0)
const PALETTE: Array[int] = [
	WildsPlaceParts.Part.HOUSE_PEDRA,
	WildsPlaceParts.Part.HOUSE_CHALE,
	WildsPlaceParts.Part.HOUSE_TERREA,
	WildsPlaceParts.Part.HOUSE_TUDOR,
	WildsPlaceParts.Part.HOUSE_TERREA_B,
]
const LANE_PALETTE: Array[int] = [
	WildsPlaceParts.Part.HOUSE_TERREA,
	WildsPlaceParts.Part.HOUSE_PEDRA,
	WildsPlaceParts.Part.HOUSE_TERREA_B,
]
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
	[Vector2(1.0, 15.8), Vector2(5.0, 27.0), Vector2(4.0, 41.0)],
	[Vector2(-2.0, -15.8), Vector2(-5.0, -26.0), Vector2(-2.0, -41.0)],
]
## Casas em roda do largo: ângulo a partir da porta principal; a torre fica no fim da vista de
## quem entra.
const SQUARE_HOUSES: Dictionary[float, int] = {
	157.0: WildsPlaceParts.Part.TOWER_STONE,
	28.0: WildsPlaceParts.Part.HOUSE_CHALE,
	64.0: WildsPlaceParts.Part.HOUSE_TUDOR,
	118.0: WildsPlaceParts.Part.HOUSE_PEDRA,
	-31.0: WildsPlaceParts.Part.HOUSE_PEDRA,
	-66.0: WildsPlaceParts.Part.HOUSE_TERREA,
	-120.0: WildsPlaceParts.Part.HOUSE_CHALE,
	-154.0: WildsPlaceParts.Part.HOUSE_TERREA_B,
}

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
	_ring_the_square(layout)
	_line_street(layout, MAIN_STREET, true)

	for lane: Array in LANES:
		_line_street(layout, lane, false)

	WildsVillageDressing.dress(layout)

	return layout


static func _lay_streets(layout: WildsPlaceLayout) -> void:
	layout.streets.add_square(layout.at(0.0, 0.0), SQUARE_RADIUS)
	layout.streets.add_street(_placed(layout, MAIN_STREET), MAIN_HALF, true)

	for lane: Array in LANES:
		layout.streets.add_street(_placed(layout, lane), LANE_HALF, false)

	for approach: Array in APPROACHES:
		layout.streets.add_street(_placed(layout, approach), APPROACH_HALF, false)

	layout.settle_streets()


static func _ring_the_square(layout: WildsPlaceLayout) -> void:
	for degrees in SQUARE_HOUSES:
		var angle: float = deg_to_rad(degrees)
		var out: Vector2 = layout.way(cos(angle), sin(angle))
		var front: Vector2 = layout.place.center + out * (SQUARE_RADIUS + 1.4)

		layout.put_house(SQUARE_HOUSES[degrees], front, -out, 0.2)


## Casas dos dois lados de cada trecho reto da rua.
static func _line_street(layout: WildsPlaceLayout, street: Array, is_main: bool) -> void:
	var points: PackedVector2Array = _placed(layout, street)

	for index in points.size() - 1:
		_row_of_houses(layout, points[index], points[index + 1], 1.0, is_main)
		_row_of_houses(layout, points[index], points[index + 1], -1.0, is_main)


## Casas lado a lado de um lado do trecho, cada uma no primeiro vão em que couber.
static func _row_of_houses(
	layout: WildsPlaceLayout, start: Vector2, finish: Vector2, side: float, is_main: bool
) -> void:
	var along: Vector2 = start.direction_to(finish)
	var out: Vector2 = along.orthogonal() * side
	var setback: float = MAIN_HALF + MAIN_SETBACK if is_main else LANE_HALF + LANE_SETBACK
	var palette: Array[int] = PALETTE if is_main else LANE_PALETTE
	var gaps: Vector2 = MAIN_GAP if is_main else LANE_GAP
	var cursor: float = 0.0
	var pick: int = layout.random.randi()

	while cursor < start.distance_to(finish):
		var part: int = palette[pick % palette.size()]
		var width: float = WildsPlaceParts.size_of(part).x
		var front: Vector2 = start + along * (cursor + width * 0.5) + out * setback

		if layout.put_house(part, front, -out, gaps.x * 0.8):
			cursor += width + layout.random.randf_range(gaps.x, gaps.y)
			pick += 1
		else:
			cursor += 1.0
			pick += int(layout.random.randf() < 0.3)


static func _placed(layout: WildsPlaceLayout, points: Array) -> PackedVector2Array:
	var found: PackedVector2Array = PackedVector2Array()

	for point: Vector2 in points:
		found.append(layout.at(point.x, point.y))

	return found
