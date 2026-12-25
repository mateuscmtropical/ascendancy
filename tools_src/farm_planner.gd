extends RefCounted
## Escolhe os talhões da roça em volta das cidades, vilas e postos do andar 1 (FarmBelts), sobre o
## relevo de verdade: enxutos, mansos, fora do que já tem dono; o que se planta sai do lugar (o
## Middle Post, tomado, só tem roça largada). Depois os terreiros, junto de uma estrada. Números do
## Claude. Quem o chama é tools_src/plan_farms.gd.

const CROPS: Array[String] = [
	"WHEAT",
	"PALE",
	"BARLEY",
	"STUBBLE",
	"FLAX",
	"LAVENDER",
	"POPPY",
	"PASTURE",
	"ORCHARD",
	"GREENS"
]
## at; from e to: metros do miolo do lugar em que a roça começa e acaba; mix: peso de cada cultura,
## na ordem de CROPS; steads: os terreiros.
const BELTS: Array[Dictionary] = [
	{
		"name": "Westfold",
		"at": Vector2(-2510.0, 1640.0),
		"from": 26.0,
		"to": 250.0,
		"turn": 0.42,
		"plot": Vector2(68.0, 48.0),
		"fence": "rail",
		"fruit": 0,
		"mix": [7, 4, 4, 2, 1, 0, 1, 2, 2, 2],
		"steads": ["farm", "grange", "farm", "reapers", "reapers"],
	},
	{
		"name": "Eastwater",
		"at": Vector2(3170.0, 2390.0),
		"from": 26.0,
		"to": 270.0,
		"turn": -0.2,
		"plot": Vector2(60.0, 50.0),
		"fence": "drystone",
		"fruit": 1,
		"mix": [2, 2, 5, 2, 3, 0, 1, 3, 5, 3],
		"steads": ["grange", "farm", "farm", "reapers"],
	},
	{
		"name": "Spirewick",
		"at": Vector2(-3810.0, -4000.0),
		"from": 24.0,
		"to": 300.0,
		"turn": 0.24,
		"plot": Vector2(62.0, 44.0),
		"fence": "drystone",
		"fruit": 0,
		"mix": [2, 2, 2, 1, 1, 7, 1, 2, 2, 1],
		"steads": ["farm", "grange", "farm", "reapers"],
	},
	{
		"name": "Glasshaven",
		"at": Vector2(3650.0, -3650.0),
		"from": 26.0,
		"to": 420.0,
		"turn": -0.36,
		"plot": Vector2(72.0, 52.0),
		"fence": "rail",
		"fruit": 0,
		"mix": [8, 4, 2, 2, 4, 1, 1, 2, 2, 1],
		"steads": ["grange", "farm", "farm", "grange", "reapers", "reapers"],
	},
	{
		"name": "North Post",
		"at": Vector2(1920.0, -4130.0),
		"from": 34.0,
		"to": 200.0,
		"turn": 0.15,
		"plot": Vector2(56.0, 44.0),
		"fence": "drystone",
		"fruit": 0,
		"mix": [0, 3, 5, 2, 0, 0, 0, 5, 0, 1],
		"steads": ["farm", "reapers"],
	},
	{
		"name": "East Post",
		"at": Vector2(4280.0, -1840.0),
		"from": 34.0,
		"to": 210.0,
		"turn": -0.5,
		"plot": Vector2(58.0, 46.0),
		"fence": "rail",
		"fruit": 1,
		"mix": [2, 1, 2, 2, 1, 0, 2, 6, 2, 1],
		"steads": ["farm", "reapers"],
	},
	{
		"name": "Middle Post",
		"at": Vector2(1860.0, -1785.0),
		"from": 40.0,
		"to": 210.0,
		"turn": 0.3,
		"plot": Vector2(60.0, 46.0),
		"fence": "rail",
		"fruit": 0,
		"mix": [0, 6, 1, 1, 0, 0, 8, 0, 1, 0],
		"steads": ["farm_left", "farm_left"],
	},
	# O que o forte dos bandidos fez com a roça de quem morava ali.
	{
		"name": "Bandit Stronghold",
		"at": Vector2(4250.0, 700.0),
		"from": 30.0,
		"to": 190.0,
		"turn": -0.25,
		"plot": Vector2(58.0, 44.0),
		"fence": "rail",
		"fruit": 0,
		"mix": [0, 1, 0, 2, 0, 0, 2, 0, 0, 0, 0, 7],
		"steads": ["farm_left"],
	},
]
const REACH: int = 12
const GRID: int = 5
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
## Queda de ponta a ponta do talhão, e quanto dele pode ser estrada.
const MOST_FALL: float = 13.0
const PASTURE_FALL: float = 9.0
const STEAD_FALL: float = 0.13
const MOST_ROAD: float = 0.24
const DRY: float = 0.5
## Na mata fechada não se lavra, a não ser até estes metros do chão que o lugar já limpou.
const WOODS: float = 0.86
const CLEARED: float = 70.0
const TOWARD_ROAD: float = 95.0

var _terrain: WildsTerrain
## Por que os talhões ficaram de fora, para quem lê a saída.
var _refused: Dictionary[String, int] = {}


func plan() -> void:
	var belts: PackedStringArray = PackedStringArray()
	var steads: PackedStringArray = PackedStringArray()

	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())

	for index in BELTS.size():
		var entry: Dictionary = BELTS[index]
		var belt: FarmBelts.Belt = _belt_of(entry, index)
		var cells: PackedStringArray = PackedStringArray()
		var taken: Array = _give_steads(belt, entry["steads"])

		for one: Array in taken:
			steads.append('["%s",%.1f,%.1f,%.1f]' % one)

		for cell in belt.cells:
			cells.append("[%d,%d,%d]" % [cell.x, cell.y, belt.cells[cell]])

		(
			belts
			. append(
				(
					(
						'{"name":"%s","at":[%.1f,%.1f],"turn":%.3f,"plot":[%.1f,%.1f],'
						+ '"fence":"%s","fruit":%d,"cells":[%s]}'
					)
					% [
						entry["name"],
						belt.at.x,
						belt.at.y,
						belt.turn,
						belt.plot.x,
						belt.plot.y,
						entry["fence"],
						entry["fruit"],
						",".join(cells),
					]
				)
			)
		)
		print(
			(
				"FARMS %s %d plots, %d steads; out: %s"
				% [entry["name"], cells.size(), taken.size(), _refused]
			)
		)
		_refused.clear()

	FileAccess.open(FarmBelts.PATH, FileAccess.WRITE).store_string(
		(
			(
				'{"note":"cells: column, row, FarmBelts.Crop; steads: kind, x, z, turn in degrees. '
				+ 'Written by tools_src/plan_farms.gd","belts":[\n%s\n],"steads":[\n%s\n]}\n'
			)
			% [",\n".join(belts), ",\n".join(steads)]
		)
	)


func _belt_of(entry: Dictionary, index: int) -> FarmBelts.Belt:
	var at: Vector2 = entry["at"]
	var belt: FarmBelts.Belt = (
		FarmBelts
		. make(
			{
				"name": entry["name"],
				"at": [at.x, at.y],
				"turn": entry["turn"],
				"plot": [entry["plot"].x, entry["plot"].y],
				"fence": entry["fence"],
				"fruit": entry["fruit"],
			},
			index
		)
	)
	var place: WildsPlace = _place_at(at)

	for row in range(-REACH, REACH):
		for column in range(-REACH, REACH):
			var cell: Vector2i = Vector2i(column, row)
			var fall: float = _fit(belt, cell, place, entry)

			if fall < MOST_FALL:
				belt.cells[cell] = _crop_for(belt, cell, entry["mix"], fall)

	# Talhão sozinho no meio do mato parece engano.
	for cell: Vector2i in belt.cells.keys():
		if SIDES.all(func(side: Vector2i) -> bool: return not belt.cells.has(cell + side)):
			belt.cells.erase(cell)

	return belt


func _place_at(at: Vector2) -> WildsPlace:
	for place in _terrain.clearing.pads.places:
		if place.center.distance_to(at) < 60.0:
			return place

	return null


## A queda do talhão, ou INF se ele não cabe.
func _fit(belt: FarmBelts.Belt, cell: Vector2i, place: WildsPlace, entry: Dictionary) -> float:
	var low: float = INF
	var high: float = -INF
	var on_road: int = 0

	for index in GRID * GRID:
		@warning_ignore("integer_division")
		var share: Vector2 = Vector2(index % GRID, index / GRID) / (GRID - 1.0)
		var spot: Vector2 = belt.in_cell(cell, share)
		var away: float = WildsPlace.distance_to_rect(place.core(), spot.x, spot.y)
		var wave: float = 1.0 + 0.24 * sin((spot - belt.at).angle() * 3.0 + belt.turn * 9.0)

		if away < entry["from"] or away > entry["to"] * wave:
			return INF

		if not _is_free(spot, place):
			return _refuse(_owner_of(spot))

		var height: float = _terrain.height_at(spot.x, spot.y)

		if height < _terrain.water_level_at(spot.x, spot.y) + DRY:
			return _refuse("water")

		low = minf(low, height)
		high = maxf(high, height)
		on_road += int(_terrain.clearing.is_road(spot.x, spot.y, 2.0))

	if on_road > GRID * GRID * MOST_ROAD:
		return _refuse("road")

	if _has_a_house(belt, cell, place):
		return _refuse("house")

	return high - low if high - low < MOST_FALL else _refuse("steep")


func _refuse(why: String) -> float:
	_refused[why] = _refused.get(why, 0) + 1

	return INF


func _owner_of(spot: Vector2) -> String:
	if WaysidePlan.is_kept(spot.x, spot.y, 3.0):
		return "wayside"

	return "woods" if _terrain.forest_share(spot.x, spot.y) > WOODS else "kept"


func _is_free(spot: Vector2, place: WildsPlace) -> bool:
	var is_wood: bool = (
		_terrain.forest_share(spot.x, spot.y) > WOODS
		and place.distance_to_clear(spot.x, spot.y) > CLEARED
	)

	if is_wood or spot.length() < 420.0:
		return false

	return not (
		_terrain._is_kept(spot.x, spot.y, 5.0)
		or WaysidePlan.is_kept(spot.x, spot.y, 3.0)
		or WestfoldSite.BOUNDS.grow(4.0).has_point(spot)
	)


## Peça da vila (casa de fora do muro, quintal) dentro do talhão?
func _has_a_house(belt: FarmBelts.Belt, cell: Vector2i, place: WildsPlace) -> bool:
	if place.layout == null:
		return false

	return place.layout.pieces.any(
		func(piece: Array) -> bool:
			var grid: Vector2 = belt.to_grid(piece[1]) / belt.plot - Vector2(cell)

			return grid.x > -0.06 and grid.x < 1.06 and grid.y > -0.06 and grid.y < 1.06
	)


## Sorteio com peso; não repete o vizinho do oeste nem o do norte, a não ser que só reste ele.
func _crop_for(belt: FarmBelts.Belt, cell: Vector2i, mix: Array, fall: float) -> int:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var weights: Array = mix.duplicate()
	var total: float = 0.0

	random.seed = hash(Vector3i(cell.x, cell.y, belt.number + 11))

	for side: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
		if belt.cells.has(cell + side):
			weights[belt.cells[cell + side]] *= 0.25

	if fall > PASTURE_FALL or _touches_road(belt, cell):
		weights[FarmBelts.Crop.PASTURE] = 0

	for weight: float in weights:
		total += weight

	var draw: float = random.randf() * total

	for crop in weights.size():
		draw -= weights[crop]

		if draw <= 0.0:
			return crop

	return FarmBelts.Crop.WHEAT


func _touches_road(belt: FarmBelts.Belt, cell: Vector2i) -> bool:
	for index in 81:
		@warning_ignore("integer_division")
		var spot: Vector2 = belt.in_cell(cell, Vector2(index % 9, index / 9) / 8.0)

		if _terrain.clearing.is_road(spot.x, spot.y, 3.0) or RoadsidePlan.is_near(spot, 1.0):
			return true

	return false


## Cada terreiro no talhão que mais serve: manso, sem estrada dentro e perto de uma; longe dos
## outros. O dos ceifeiros vai no restolho.
func _give_steads(belt: FarmBelts.Belt, kinds: Array) -> Array:
	var given: Array = []

	for kind: String in kinds:
		var room: float = WaysidePlan.ROOM[StringName(kind)]
		var best: Array = []
		var most: float = -INF
		var chosen: Vector2i

		for cell in belt.cells:
			var middle: Vector2 = belt.in_cell(cell, Vector2.ONE * 0.5)
			var fall: float = _fall(middle, room)

			if belt.cells[cell] == FarmBelts.Crop.YARD or _touches_road(belt, cell):
				continue

			if fall > room * STEAD_FALL or not _is_off(middle, given):
				continue

			var toward: Vector2 = _road_near(middle)
			var worth: float = -fall * 0.4 - toward.length() / TOWARD_ROAD - _apart(middle, given)

			if kind == "reapers" and belt.cells[cell] == FarmBelts.Crop.STUBBLE:
				worth += 2.0

			if worth > most:
				most = worth
				chosen = cell
				best = [kind, middle.x, middle.y, rad_to_deg(atan2(toward.x, toward.y))]

		if best.is_empty():
			continue

		belt.cells[chosen] = (FarmBelts.Crop.STUBBLE if kind == "reapers" else FarmBelts.Crop.YARD)
		given.append(best)

	return given


func _is_off(spot: Vector2, given: Array) -> bool:
	return given.all(
		func(one: Array) -> bool: return Vector2(one[1], one[2]).distance_to(spot) > 75.0
	)


## Perto de outro terreiro vale menos.
func _apart(spot: Vector2, given: Array) -> float:
	var nearest: float = 400.0

	for one: Array in given:
		nearest = minf(nearest, Vector2(one[1], one[2]).distance_to(spot))

	return 1.4 * (1.0 - nearest / 400.0)


func _fall(spot: Vector2, room: float) -> float:
	var level: float = _terrain.height_at(spot.x, spot.y)
	var worst: float = 0.0

	for step in 12:
		var edge: Vector2 = spot + Vector2.from_angle(TAU * step / 12.0) * room
		var half: Vector2 = spot.lerp(edge, 0.55)

		worst = maxf(worst, absf(_terrain.height_at(edge.x, edge.y) - level))
		worst = maxf(worst, absf(_terrain.height_at(half.x, half.y) - level))

	return worst


## Do ponto à estrada mais perto (o caminho até ela).
func _road_near(spot: Vector2) -> Vector2:
	var nearest: Vector2 = Vector2.INF
	var least: float = INF

	for road: Dictionary in _terrain.clearing.trails.roads:
		for point: Vector2 in road["points"]:
			var away: float = point.distance_squared_to(spot)

			if away < least:
				least = away
				nearest = point

	return nearest - spot
