class_name WaysidePlan
extends RefCounted
## O que há na beira das estradas do andar 1 (features/road/waysides.gd): que lugar, onde, virado
## para onde. O dono pediu que cada lugar pareça feito à mão, e a volta pelas estradas (uma foto a
## cada 500 m) mostrou quilômetros sem nada a ir ver. O traçado sai de tools_src/plan_waysides.gd;
## aqui se lê, e se diz onde não nasce árvore. Tamanhos: números do Claude.

const PATH: String = "res://world/floors/floor1_waysides.json"
## Os terreiros das roças em volta das cidades e postos (FarmBelts), da mesma lista de lá.
const FARMS_PATH: String = "res://world/floors/floor1_farms.json"
## Os que preenchem os trechos em que a volta a pé não achou nada (tools_src/plan_stretches.gd).
const STRETCHES_PATH: String = "res://world/floors/floor1_stretches.json"
## Raio do chão que cada um pede (m).
const ROOM: Dictionary[StringName, float] = {
	&"link": 4.4,
	&"ribs": 10.0,
	&"ring": 7.0,
	&"cairn": 5.0,
	&"tower": 6.0,
	&"charcoal": 7.0,
	&"hut": 8.5,
	&"shelter": 4.6,
	&"easel": 3.4,
	&"graves": 5.6,
	&"giant": 7.6,
	&"tree": 4.8,
	&"orchard": 8.5,
	&"camp": 5.0,
	&"sawyers": 6.0,
	&"hives": 5.4,
	&"stall": 5.0,
	&"farm": 17.0,
	&"grange": 18.0,
	&"farm_left": 13.0,
	&"reapers": 6.5,
	&"bees": 8.0,
	&"plough_left": 5.0,
	&"rick_den": 4.6,
	&"rain_stone": 4.0,
	&"kite_crow": 3.6,
	&"coat_crow": 3.6,
	&"cow_stone": 4.2,
	&"helm_post": 4.0,
	&"last_tree": 5.4,
	&"bridge_trestle": 10.0,
	&"bridge_log": 11.5,
	&"bridge_hump": 9.5,
	&"bridge_oath": 10.5,
	&"bridge_ropes": 11.0,
	&"lamp_wall": 5.4,
	&"cart_scale": 5.0,
	&"quintain": 5.8,
	&"lost_millstone": 4.4,
	&"chain_harp": 3.8,
	&"sky_ladder": 5.0,
	&"sword_row": 5.8,
	&"boat_house": 6.8,
	&"semaphore": 4.0,
	&"boot_fence": 5.0,
	&"bread_oven": 5.2,
	&"old_ram": 5.6,
}
const CELL: float = 64.0
## Os terreiros e os ceifeiros das roças (FarmBelts).
const STEADS: Array[StringName] = [&"farm", &"grange", &"farm_left", &"reapers"]
## O que se acha no meio da lavoura (tools_src/plan_farm_finds.gd). A cultura abre em volta deles
## até esta parte do raio.
const FINDS: Array[StringName] = [
	&"bees",
	&"plough_left",
	&"rick_den",
	&"rain_stone",
	&"kite_crow",
	&"coat_crow",
	&"cow_stone",
	&"helm_post",
	&"last_tree",
]
const FIND_CLEARING: float = 0.62


class Spot:
	extends RefCounted

	var kind: StringName
	var at: Vector2
	## Giro (radianos): a frente (+z) olha para a estrada.
	var turn: float
	var number: int

	## Um ponto à direita e à frente dele, no mapa.
	func beside(right: float, front: float) -> Vector2:
		return at + Vector2(right, front).rotated(-turn)


static var _spots: Array[Spot] = _read()
static var _by_cell: Dictionary[Vector2i, Array] = _sorted(_spots)


static func spots() -> Array[Spot]:
	return _spots


## As pontes e os lugares dos trechos vazios: cada um é o único do seu tipo no andar.
static func is_single(kind: StringName) -> bool:
	return _spots.filter(func(it: Spot) -> bool: return it.kind == kind).size() == 1


static func is_stead(kind: StringName) -> bool:
	return kind in STEADS


## Ali não nasce árvore nem pedra. Lida pelas threads do mundo: as listas não mudam mais.
static func is_kept(x: float, z: float, margin: float) -> bool:
	var here: Vector2 = Vector2(x, z)

	for spot: Spot in _by_cell.get(Vector2i((here / CELL).floor()), []):
		if spot.at.distance_to(here) < ROOM[spot.kind] + margin:
			return true

	return false


## Metros para fora da clareira do achado mais perto; INF longe de todos.
static func find_gap(x: float, z: float) -> float:
	var here: Vector2 = Vector2(x, z)
	var least: float = INF

	for spot: Spot in _by_cell.get(Vector2i((here / CELL).floor()), []):
		if spot.kind in FINDS:
			least = minf(least, spot.at.distance_to(here) - ROOM[spot.kind] * FIND_CLEARING)

	return least


static func _listed(path: String, key: String) -> Array:
	if not FileAccess.file_exists(path):
		return []

	return (JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary).get(key, [])


static func _read() -> Array[Spot]:
	var found: Array[Spot] = []

	# Os novos por último: o número dos outros, de que saem as palavras e o baú, não muda.
	for entry: Array in (
		_listed(PATH, "waysides") + _listed(FARMS_PATH, "steads") + _listed(FARMS_PATH, "finds")
	):
		_add(found, StringName(entry[0] as String), Vector2(entry[1], entry[2]), entry[3])

	# As pontes ficam em cima da estrada: o eixo delas é o dela, a frente é a margem de baixo.
	for bridge in RoadBridges.BRIDGES:
		var way: Vector2 = bridge["way"]

		_add(found, bridge["kind"], bridge["middle"], rad_to_deg(atan2(-way.y, way.x)))

	for entry: Array in _listed(STRETCHES_PATH, "stretches"):
		_add(found, StringName(entry[0] as String), Vector2(entry[1], entry[2]), entry[3])

	return found


static func _add(found: Array[Spot], kind: StringName, at: Vector2, degrees: float) -> void:
	var spot: Spot = Spot.new()

	spot.kind = kind
	spot.at = at
	spot.turn = deg_to_rad(degrees)
	spot.number = found.size()
	found.append(spot)


## Cada casa guarda os que a alcançam, com folga para a margem que o mundo pede.
static func _sorted(all: Array[Spot]) -> Dictionary[Vector2i, Array]:
	var cells: Dictionary[Vector2i, Array] = {}

	for spot in all:
		var middle: Vector2i = Vector2i((spot.at / CELL).floor())

		for index in 9:
			@warning_ignore("integer_division")
			var cell: Vector2i = middle + Vector2i(index % 3 - 1, index / 3 - 1)

			cells.get_or_add(cell, []).append(spot)

	return cells
