class_name WaysidePlan
extends RefCounted
## O que há na beira das estradas do andar 1 (features/road/waysides.gd): que lugar, onde, virado
## para onde. O dono pediu que cada lugar pareça feito à mão, e a volta pelas estradas (uma foto a
## cada 500 m) mostrou quilômetros sem nada a ir ver. O traçado sai de tools_src/plan_waysides.gd;
## aqui se lê, e se diz onde não nasce árvore. Tamanhos: números do Claude.

const PATH: String = "res://world/floors/floor1_waysides.json"
## Os terreiros das roças em volta das cidades e postos (FarmBelts), da mesma lista de lá.
const FARMS_PATH: String = "res://world/floors/floor1_farms.json"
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
}
const CELL: float = 64.0
## Os terreiros e os ceifeiros das roças (FarmBelts).
const STEADS: Array[StringName] = [&"farm", &"grange", &"farm_left", &"reapers"]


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


static func is_stead(kind: StringName) -> bool:
	return kind in STEADS


## Ali não nasce árvore nem pedra. Lida pelas threads do mundo: as listas não mudam mais.
static func is_kept(x: float, z: float, margin: float) -> bool:
	var here: Vector2 = Vector2(x, z)

	for spot: Spot in _by_cell.get(Vector2i((here / CELL).floor()), []):
		if spot.at.distance_to(here) < ROOM[spot.kind] + margin:
			return true

	return false


static func _listed(path: String, key: String) -> Array:
	if not FileAccess.file_exists(path):
		return []

	return JSON.parse_string(FileAccess.get_file_as_string(path))[key]


static func _read() -> Array[Spot]:
	var found: Array[Spot] = []

	for entry: Array in _listed(PATH, "waysides") + _listed(FARMS_PATH, "steads"):
		var spot: Spot = Spot.new()

		spot.kind = StringName(entry[0] as String)
		spot.at = Vector2(entry[1], entry[2])
		spot.turn = deg_to_rad(entry[3])
		spot.number = found.size()
		found.append(spot)

	return found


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
