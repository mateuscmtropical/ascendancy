class_name WildsSpireDressing
extends RefCounted
## O que enche Spirewick em volta das casas (WildsSpirePlan): as cerejeiras e os postes das
## alamedas, os canteiros do largo, os caramanchões, as quatro praças, a horta e o varal de cada
## quintal, e os campos de fora do muro. Quantidades e sorteios são números do Claude.

const SEEDLINGS: Array[int] = [
	WildsFlora.Kind.BLOOM_TREE,
	WildsFlora.Kind.BROADLEAF_ROUND,
	WildsFlora.Kind.BLOOM_TREE,
	WildsFlora.Kind.APPLE_TREE,
	WildsFlora.Kind.BROADLEAF_FULL,
]
const SHRUBS: Array[int] = [WildsFlora.Kind.FLOWER_BUSH, WildsFlora.Kind.BUSH]
## O que enche os quintais: peça e metros livres em volta.
const YARD_GOODS: Array[Array] = [
	[WildsAlleyParts.Part.YARD_BEDS, 2.7],
	[WildsAlleyParts.Part.YARD_BEANS, 2.3],
	[WildsAlleyParts.Part.YARD_SKEPS, 1.7],
	[WildsAlleyParts.Part.YARD_LINES, 2.4],
	[WildsAlleyParts.Part.YARD_COOP, 1.7],
	[WildsAlleyParts.Part.YARD_BEDS, 2.7],
	[WildsAlleyParts.Part.YARD_WELL, 1.8],
	[WildsAlleyParts.Part.YARD_HANDCART, 1.4],
]
const AT_FRONT: Array[int] = [
	WildsAlleyParts.Part.WALL_BENCH,
	WildsAlleyParts.Part.WALL_POTS,
	WildsAlleyParts.Part.WALL_POTS,
	WildsAlleyParts.Part.WALL_RAIN,
]
const AT_BACK: Array[int] = [
	WildsAlleyParts.Part.WALL_LOGS,
	WildsAlleyParts.Part.WALL_RAIN,
	WildsAlleyParts.Part.WALL_TOOLS,
	WildsAlleyParts.Part.WALL_CASKS,
	WildsAlleyParts.Part.WALL_HERBS,
	WildsAlleyParts.Part.WALL_WASH,
]
const TREE_ASIDE: float = 1.7
const TREE_STEP: float = 11.0
const LAMP_OUT: float = 0.45
const RING_LAMP_STEP: float = 21.0
const LAVENDER_STEP: Vector2 = Vector2(5.0, 2.3)
## Canteiros do largo: raio das árvores, dos bancos, das flores e da lavanda.
const GARDEN: Vector4 = Vector4(36.4, 32.4, 34.6, 39.6)
const GARDEN_TREES: int = 20
const YARD_TRIES: int = 520
const TREE_TRIES: int = 420
const SHRUB_TRIES: int = 520
const STALL_RING: float = 8.6
const STALLS: int = 8
const FIELD: Rect2 = Rect2(140.0, 140.0, 80.0, 80.0)
const FIELD_EDGE: float = 222.5
const APPLE_STEP: float = 7.0


static func dress(layout: WildsSpireLayout) -> void:
	_plant_avenues(layout)
	_dress_plaza(layout)
	_raise_walks(layout)
	_open_market(layout)
	_dress_pond(layout)
	_fill_foundry(layout)
	_plant_orchard(layout)
	_dress_houses(layout)
	_light_rings(layout)
	_fill_yards(layout)
	_sow_fields(layout)


static func _plant_avenues(layout: WildsSpireLayout) -> void:
	var edge: float = WildsSpirePlan.AVENUE_HALF

	for quarter in 4:
		var way: Vector2 = Vector2.from_angle(PI * 0.5 * quarter)
		var out: float = 55.0
		var number: int = 0

		while out < WildsSpirePlan.AVENUE_END:
			for side: float in [1.0, -1.0]:
				var foot: Vector2 = layout.place.center + way * out
				var aside: Vector2 = way.orthogonal() * side

				if number % 2 == 0:
					layout.plant_free(
						WildsFlora.Kind.BLOOM_TREE,
						foot + aside * (edge + TREE_ASIDE),
						layout.random.randf_range(0.78, 0.92),
						0.6
					)
				else:
					_stand_lamp(layout, foot + aside * (edge + LAMP_OUT))

			out += TREE_STEP * 0.5
			number += 1


## Poste com luz, onde houver lugar.
static func _stand_lamp(layout: WildsSpireLayout, spot: Vector2) -> void:
	if layout.put_free(WildsPlaceParts.Part.LAMP_POST, spot, 0.0, 0.3):
		layout.lamps.append(spot)


static func _dress_plaza(layout: WildsSpireLayout) -> void:
	var center: Vector2 = layout.place.center

	for index in GARDEN_TREES:
		var out: Vector2 = Vector2.from_angle(TAU * (index + 0.5) / GARDEN_TREES)

		layout.plant_free(WildsFlora.Kind.BLOOM_TREE, center + out * GARDEN.x, 0.8, 1.0)
		out = Vector2.from_angle(TAU * index / GARDEN_TREES)

		if layout.is_free(center + out * GARDEN.y, 1.0):
			layout.put(
				WildsPlaceParts.Part.BENCH, center + out * GARDEN.y, WildsPlaceSink.yaw_toward(-out)
			)
			layout.put(
				WildsPlaceParts.Part.FLOWER_BED,
				center + out * GARDEN.z,
				WildsPlaceSink.yaw_toward(-out)
			)

	for index in 44:
		var out: Vector2 = Vector2.from_angle(TAU * (index + 0.5) / 44.0)

		if layout.street_distance(center + out * GARDEN.w) > 0.6:
			WildsSpirePlan.put_both(
				layout,
				WildsSpireParts.Part.LAVENDER,
				center + out * GARDEN.w,
				WildsPlaceSink.yaw_toward(out)
			)


static func _raise_walks(layout: WildsSpireLayout) -> void:
	for index in 4:
		var way: Vector2 = WildsSpirePlan.square_at(index).normalized()
		var out: float = WildsSpirePlan.WALK.x + WildsSpirePlan.WALK_STEP * 0.5

		while out < WildsSpirePlan.WALK.y:
			var spot: Vector2 = layout.place.center + way * out

			WildsSpirePlan.put_both(
				layout, WildsSpireParts.Part.PERGOLA, spot, WildsPlaceSink.yaw_toward(way)
			)

			for side: float in [2.0, -2.0]:
				layout.take(spot + way.orthogonal() * side, 1.6)

			out += WildsSpirePlan.WALK_STEP


## A feira: bancas em roda, de costas para as casas, e a árvore velha com bancos no meio.
static func _open_market(layout: WildsSpireLayout) -> void:
	var middle: Vector2 = layout.place.center + WildsSpirePlan.square_at(WildsSpirePlan.MARKET)
	var first: float = WildsSpirePlan.square_at(WildsSpirePlan.MARKET).angle()

	layout.plants.append([WildsFlora.Kind.OLD_TREE_WIDE, middle, 0.8])

	for index in STALLS:
		var out: Vector2 = Vector2.from_angle(first + TAU * (index + 0.5) / STALLS)
		var is_candle: bool = index % 2 == 0
		var spot: Vector2 = middle + out * STALL_RING
		var yaw: float = WildsPlaceSink.yaw_toward(-out)

		layout.put(
			WildsSpireParts.Part.STALL_CANDLE if is_candle else WildsSpireParts.Part.STALL_FLOWER,
			spot,
			yaw
		)
		layout.stalls.append(Vector3(spot.x, spot.y, yaw))
		layout.put(WildsPlaceParts.Part.CRATE, spot + out * 1.9 + out.orthogonal() * 1.1, yaw + 0.3)

		if index % 2 == 0:
			layout.put(
				WildsPlaceParts.Part.BENCH, middle + out * 2.9, WildsPlaceSink.yaw_toward(out)
			)
		else:
			_stand_square_lamp(layout, middle + out.rotated(0.39) * 12.6)


static func _stand_square_lamp(layout: WildsSpireLayout, spot: Vector2) -> void:
	layout.put(WildsPlaceParts.Part.LAMP_POST, spot, 0.0)
	layout.lamps.append(spot)


## O tanque é peça da cena (Spirewick); aqui, o que fica em roda dele.
static func _dress_pond(layout: WildsSpireLayout) -> void:
	var middle: Vector2 = layout.place.center + WildsSpirePlan.square_at(WildsSpirePlan.POND)

	for index in 8:
		var out: Vector2 = Vector2.from_angle(TAU * (index + 0.5) / 8.0)

		if index % 2 == 0:
			layout.put(
				WildsPlaceParts.Part.BENCH, middle + out * 10.2, WildsPlaceSink.yaw_toward(-out)
			)
			layout.plants.append([WildsFlora.Kind.BLOOM_TREE, middle + out * 15.6, 0.95])
		else:
			_stand_square_lamp(layout, middle + out * 10.6)
			WildsSpirePlan.put_both(
				layout,
				WildsSpireParts.Part.LAVENDER,
				middle + out.rotated(0.2) * 12.7,
				WildsPlaceSink.yaw_toward(out.rotated(0.2))
			)


## A fundição do sino: forno, caldeira, serra e a lenha; o sino novo espera pendurado no meio.
static func _fill_foundry(layout: WildsSpireLayout) -> void:
	var middle: Vector2 = layout.place.center + WildsSpirePlan.square_at(WildsSpirePlan.FOUNDRY)
	var goods: Array[Array] = [
		[WildsAlleyParts.Part.YARD_KILN, 9.6],
		[WildsAlleyParts.Part.YARD_STAVES, 10.2],
		[WildsAlleyParts.Part.YARD_COPPER, 9.0],
		[WildsAlleyParts.Part.YARD_MASON, 9.6],
		[WildsAlleyParts.Part.YARD_CART, 10.4],
		[WildsAlleyParts.Part.YARD_SAW, 9.0],
	]

	for index in goods.size():
		var out: Vector2 = Vector2.from_angle(TAU * (index + 0.25) / goods.size())

		layout.put(goods[index][0], middle + out * goods[index][1], WildsPlaceSink.yaw_toward(-out))
		layout.put(
			[WildsPlaceParts.Part.BARREL, WildsPlaceParts.Part.CRATE][index % 2],
			middle + out.rotated(0.32) * 11.2,
			index * 0.7
		)

	for index in 3:
		_stand_square_lamp(layout, middle + Vector2.from_angle(TAU * (index + 0.6) / 3.0) * 12.8)


## O pomar das colmeias: macieiras em fileira e, no corredor do meio, os cortiços.
static func _plant_orchard(layout: WildsSpireLayout) -> void:
	var way: Vector2 = WildsSpirePlan.square_at(WildsSpirePlan.ORCHARD).normalized()
	var middle: Vector2 = layout.place.center + WildsSpirePlan.square_at(WildsSpirePlan.ORCHARD)

	for row in 4:
		for column: float in [-10.5, -4.8, 4.8, 10.5]:
			_stand_apple(layout, middle + way * (row * 6.4 - 9.6) + way.orthogonal() * column)

	for row in 5:
		var spot: Vector2 = middle + way * (row * 5.0 - 10.0)

		layout.put(
			WildsAlleyParts.Part.YARD_SKEPS,
			spot + way.orthogonal() * (1.9 if row % 2 == 0 else -1.9),
			WildsPlaceSink.yaw_toward(way.orthogonal() * (-1.0 if row % 2 == 0 else 1.0))
		)

	_stand_square_lamp(layout, middle - way * 13.6 + way.orthogonal() * 2.4)


static func _stand_apple(layout: WildsSpireLayout, spot: Vector2) -> void:
	var yaw: float = layout.random.randf() * TAU
	var size: Vector3 = Vector3.ONE * layout.random.randf_range(0.9, 1.12)

	layout.put(WildsAlleyParts.Part.YARD_APPLE, spot, yaw, size)
	layout.put(WildsAlleyParts.Part.YARD_APPLE_FAR, spot, yaw, size)
	layout.take(spot, 1.4)


## Em cada casa: banco, vasos ou barril de chuva ao pé da janela, canteiro na frente e as coisas de
## guardar encostadas nos fundos.
static func _dress_houses(layout: WildsSpireLayout) -> void:
	for index in layout.houses.size():
		var lot: WildsPlaceLot = layout.houses[index]
		var door: float = WildsSpireParts.DOORS[layout.house_parts[index]]
		var yaw: float = WildsPlaceSink.yaw_toward(lot.facing)
		var right: Vector2 = Vector2(cos(yaw), -sin(yaw))
		var front: Vector2 = lot.at(0.0, 0.0)
		var back: Vector2 = lot.at(0.0, lot.half.y * 2.0)
		var aside: float = (0.18 if door > 0.4 else 0.82) - 0.5

		_lean(layout, AT_FRONT, index, front + right * aside * lot.half.x * 2.0, lot.facing)
		_lean(layout, AT_BACK, index * 5 + 2, back - right * lot.half.x * 0.4, -lot.facing)

		if index % 3 != 0:
			layout.put_free(
				WildsPlaceParts.Part.FLOWER_BED,
				front + lot.facing * 1.5 - right * aside * lot.half.x * 1.6,
				yaw,
				0.8
			)


## Encosta na parede uma peça sorteada pelo número da casa.
static func _lean(
	layout: WildsSpireLayout, goods: Array[int], pick: int, wall: Vector2, out: Vector2
) -> void:
	if (
		layout.street_distance(wall + out * 0.5) > 0.4
		and not layout.yards.any(
			func(yard: WildsPlaceLot) -> bool: return yard.distance_to(wall) < 0.5
		)
	):
		layout.put(goods[posmod(pick, goods.size())], wall, WildsPlaceSink.yaw_toward(out))
		layout.take(wall + out * 0.5, 1.0)


static func _light_rings(layout: WildsSpireLayout) -> void:
	for street: Vector2 in [
		WildsSpirePlan.ROUND, WildsSpirePlan.WICK_STREET, WildsSpirePlan.GARDEN_LANE
	]:
		var count: int = roundi(TAU * street.x / RING_LAMP_STEP)

		for index in count:
			var out: Vector2 = Vector2.from_angle(TAU * (index + 0.5) / count)
			var side: float = 1.0 if index % 2 == 0 else -1.0

			_stand_lamp(
				layout, layout.place.center + out * (street.x + side * (street.y + LAMP_OUT))
			)


## Os quintais e jardins entre as ruas, até o muro.
static func _fill_yards(layout: WildsSpireLayout) -> void:
	for index in YARD_TRIES:
		var goods: Array = YARD_GOODS[index % YARD_GOODS.size()]

		layout.put_free(goods[0], _inside(layout), layout.random.randf() * TAU, goods[1])

	for index in TREE_TRIES:
		layout.plant_free(
			SEEDLINGS[index % SEEDLINGS.size()],
			_inside(layout),
			layout.random.randf_range(0.7, 0.95),
			2.6
		)

	for index in SHRUB_TRIES:
		layout.plant_free(
			SHRUBS[index % SHRUBS.size()], _inside(layout), layout.random.randf_range(0.7, 1.1), 0.9
		)


## Um ponto sorteado entre o largo e o muro, longe das praças.
static func _inside(layout: WildsSpireLayout) -> Vector2:
	var reach: float = lerpf(
		pow(WildsSpirePlan.ROUND.x + 6.0, 2.0),
		pow(WildsSpirePlan.WALL - 5.0, 2.0),
		layout.random.randf()
	)
	var spot: Vector2 = Vector2.from_angle(layout.random.randf() * TAU) * sqrt(reach)

	for index in 4:
		if spot.distance_to(WildsSpirePlan.square_at(index)) < WildsSpirePlan.SQUARE.y + 1.5:
			return layout.place.center + spot.normalized() * (WildsSpirePlan.WALL - 9.0)

	return layout.place.center + spot


## Fora do muro: lavanda nos dois cantos do sul, de onde chega a estrada, e macieiras nos do norte.
static func _sow_fields(layout: WildsSpireLayout) -> void:
	var edge: float = WildsSpirePlan.WALL_LANE.x + WildsSpirePlan.WALL_LANE.y + 2.0

	for way: Vector2 in [
		Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(-1.0, -1.0), Vector2(1.0, -1.0)
	]:
		var step: Vector2 = LAVENDER_STEP if way.y > 0.0 else Vector2.ONE * APPLE_STEP
		var spot: Vector2 = FIELD.position

		while spot.y < FIELD_EDGE:
			var foot: Vector2 = layout.place.center + spot * way

			if spot.length() > edge + step.x * 0.5 and layout.is_free(foot, step.y * 0.5):
				if way.y > 0.0:
					WildsSpirePlan.put_both(layout, WildsSpireParts.Part.LAVENDER, foot, 0.0)
				else:
					_stand_apple(layout, foot)

			spot.x += step.x

			if spot.x > FIELD_EDGE - step.x * 0.5:
				spot = Vector2(FIELD.position.x, spot.y + step.y)
