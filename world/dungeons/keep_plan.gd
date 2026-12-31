class_name KeepPlan
extends RefCounted
## A planta da masmorra das armaduras vivas (armor_keep.json, o mapa do dono, P36) já lida e
## cruzada: que cômodo ocupa cada quadrado de cada andar, por onde se passa, onde o piso tem buraco
## e que cantos são chanfrados. Só dados; quem ergue é KeepRooms. Pode ler só alguns trechos: o que
## liga a um trecho de fora fica fechado.
##
## Quadrado: Vector3i(coluna, andar, fileira). Divisa: a soma dos dois quadrados dela, a mesma
## vista dos dois lados.

const PATH: String = "res://world/dungeons/armor_keep.json"
const TILE: float = 4.0
const LEVEL: float = 3.2
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const NOBODY: int = -1

var data: Dictionary
## Os cômodos lidos: como no arquivo, mais "cells" (os quadrados dele, em todo andar que ocupa) e,
## na escada, "low" e "down" (Vector2i).
var rooms: Array[Dictionary] = []
var room_by_cell: Dictionary[Vector3i, int] = {}
## Divisas por onde se passa; as que têm grade levam o nome do cômodo da alavanca em gates.
var open_edges: Dictionary[Vector3i, bool] = {}
var gates: Dictionary[Vector3i, String] = {}
## Quadrados de piso com buraco, por onde se cai.
var holes: Dictionary[Vector3i, bool] = {}
## Quadrado chanfrado -> para que canto ele olha.
var cuts: Dictionary[Vector3i, Vector2i] = {}

var _index_by_name: Dictionary[String, int] = {}


## regions: as letras dos trechos ("ABH"); vazio, a masmorra inteira. without: cômodos que ficam de
## fora, com a parede fechada onde eles abriam.
static func read(regions: String = "", without: Array[String] = []) -> KeepPlan:
	var plan: KeepPlan = KeepPlan.new()

	plan.data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	plan._read_rooms(regions, without)
	plan._settle_shared_squares()
	plan.data["paths"].map(plan._open_path)
	plan.data["drops"].map(plan._open_drop)
	(
		plan
		. rooms
		. filter(func(room: Dictionary) -> bool: return room.has("outside"))
		. map(plan._open_foot)
	)
	plan.rooms.filter(func(room: Dictionary) -> bool: return room.has("cut")).map(plan._cut_corners)

	return plan


## O meio do quadrado em metros, no piso do andar dele.
static func spot_of(cell: Vector3i) -> Vector3:
	return Vector3((cell.x + 0.5) * TILE, cell.y * LEVEL, (cell.z + 0.5) * TILE)


static func edge_of(cell: Vector3i, side: Vector2i) -> Vector3i:
	return Vector3i(cell.x * 2 + side.x, cell.y, cell.z * 2 + side.y)


static func beside(cell: Vector3i, side: Vector2i) -> Vector3i:
	return cell + Vector3i(side.x, 0, side.y)


static func to_cell(pair: Array, level: int) -> Vector3i:
	return Vector3i(int(pair[0]), level, int(pair[1]))


static func is_stairs(room: Dictionary) -> bool:
	return room["kind"] == "stairs"


static func is_lift(room: Dictionary) -> bool:
	return room["kind"] == "lift"


## O andar do terreno debaixo do quadrado: o morro da metade norte ou o chão.
func ground_at(cell: Vector3i) -> int:
	var under: Array = data["ground"].filter(
		func(at: Array) -> bool:
			return Rect2i(at[0], at[1], at[2], at[3]).has_point(Vector2i(cell.x, cell.z))
	)

	return 0 if under.is_empty() else int(under[0][4])


func room_named(called: String) -> Dictionary:
	return rooms[_index_by_name[called]] if _index_by_name.has(called) else {}


func room_at(cell: Vector3i) -> int:
	return room_by_cell.get(cell, NOBODY)


## Onde o cômodo liga com os outros: divisa -> quadrado dele. A escada só pelas duas pontas.
func exits_of(room: Dictionary) -> Dictionary[Vector3i, Vector3i]:
	var found: Dictionary[Vector3i, Vector3i] = {}

	for index in room["cells"].size() * SIDES.size():
		@warning_ignore("integer_division")
		var cell: Vector3i = room["cells"][index / SIDES.size()]
		var side: Vector2i = SIDES[index % SIDES.size()]

		if _is_way_out(room, cell, side):
			found[edge_of(cell, side)] = cell

	return found


## O maior retângulo de piso do cômodo, sem buraco nem canto cortado, que tem o primeiro destes
## guardas e, se couberem todos num só, os outros: cresce um lado de cada vez enquanto houver piso.
func widest_floor(room: Dictionary, guards: Array) -> Rect2i:
	var spots: Array = guards.map(
		func(who: Array) -> Vector2i: return Vector2i(int(who[0][0]), int(who[0][1]))
	)
	var alone: Rect2i = Rect2i(spots[0], Vector2i.ONE)
	var together: Rect2i = spots.reduce(
		func(all: Rect2i, spot: Vector2i) -> Rect2i: return all.merge(Rect2i(spot, Vector2i.ONE)),
		alone
	)

	return _grown(room, together if _is_all_floor(room, together) else alone)


func _grown(room: Dictionary, area: Rect2i) -> Rect2i:
	for side in SIDES:
		var wider: Rect2i = area.merge(Rect2i(area.position + side, area.size))

		if _is_all_floor(room, wider):
			return _grown(room, wider)

	return area


func _is_all_floor(room: Dictionary, area: Rect2i) -> bool:
	return squares_of(area).all(
		func(at: Vector2i) -> bool:
			var cell: Vector3i = Vector3i(at.x, room["level"], at.y)

			return cell in room["cells"] and not holes.has(cell) and not cuts.has(cell)
	)


## As divisas entre dois cômodos, em ordem.
func shared_edges(one: Dictionary, other: Dictionary) -> Array:
	var others: Dictionary[Vector3i, Vector3i] = exits_of(other)
	var shared: Array = exits_of(one).keys().filter(
		func(edge: Vector3i) -> bool: return others.has(edge)
	)

	shared.sort()

	return shared


func _read_rooms(regions: String, without: Array[String]) -> void:
	for listed: Dictionary in data["rooms"]:
		var is_wanted: bool = regions.is_empty() or listed["region"] in regions

		if is_wanted and listed["name"] not in without:
			_add_room(listed)


func _add_room(room: Dictionary) -> void:
	var flat: Array = []

	room["level"] = int(room["level"])
	room["low"] = int(room.get("low", room["level"]))
	room["down"] = (
		Vector2i(int(room["down"][0]), int(room["down"][1])) if is_stairs(room) else Vector2i.ZERO
	)
	room["at"] = room["at"].map(
		func(rect: Array) -> Rect2i:
			return Rect2i(int(rect[0]), int(rect[1]), int(rect[2]), int(rect[3]))
	)

	for rect: Rect2i in room["at"]:
		flat.append_array(squares_of(rect))

	room["cells"] = []

	for level in range(room["low"], room["level"] + 1):
		room["cells"].append_array(
			flat.map(func(at: Vector2i) -> Vector3i: return Vector3i(at.x, level, at.y))
		)

	for cell: Vector3i in room["cells"]:
		room_by_cell[cell] = rooms.size()

	_index_by_name[room["name"]] = rooms.size()
	rooms.append(room)


## Onde dois cômodos se cruzam no mesmo andar, o quadrado é da escada ou do elevador, senão do
## último da lista (a casa dentro do pátio): o piso e as paredes do outro abrem ali.
func _settle_shared_squares() -> void:
	for room in rooms.filter(_climbs):
		for cell: Vector3i in room["cells"]:
			room_by_cell[cell] = _index_by_name[room["name"]]

	for index in rooms.size():
		rooms[index]["cells"] = rooms[index]["cells"].filter(
			func(cell: Vector3i) -> bool: return room_by_cell[cell] == index
		)


static func _climbs(room: Dictionary) -> bool:
	return is_stairs(room) or is_lift(room)


static func squares_of(rect: Rect2i) -> Array:
	return range(rect.get_area()).map(
		func(index: int) -> Vector2i:
			@warning_ignore("integer_division")
			return rect.position + Vector2i(index % rect.size.x, index / rect.size.x)
	)


func _is_way_out(room: Dictionary, cell: Vector3i, side: Vector2i) -> bool:
	if not is_stairs(room):
		return true

	return (
		(
			(cell.y == room["low"] and side == room["down"])
			or (cell.y == room["level"] and side == -room["down"])
		)
		and room_at(beside(cell, side)) != room_at(cell)
	)


func _open_path(path: Array) -> void:
	for index in path.size() - 1:
		_open_between(room_named(path[index]), room_named(path[index + 1]))


## Entre dois cômodos abre-se a divisa inteira; casa e grade têm uma porta só, a do meio.
func _open_between(one: Dictionary, other: Dictionary) -> void:
	if one.is_empty() or other.is_empty():
		return

	var edges: Array = shared_edges(one, other)
	var lever: String = _lever_between(one["name"], other["name"])
	var has_door: bool = (
		"wood" in [one["kind"], other["kind"]] and not (is_stairs(one) or is_stairs(other))
	)

	if has_door or not lever.is_empty():
		@warning_ignore("integer_division")
		edges = [edges[edges.size() / 2]]

	for edge: Vector3i in edges:
		open_edges[edge] = true

		if not lever.is_empty():
			gates[edge] = lever


func _lever_between(one: String, other: String) -> String:
	var found: Array = data["gates"].filter(
		func(gate: Array) -> bool: return one in gate.slice(0, 2) and other in gate.slice(0, 2)
	)

	return "" if found.is_empty() else found[0][2]


## Queda: buraco no piso, se o cômodo de cima passa por cima do quadrado; senão, a beira aberta.
func _open_drop(drop: Array) -> void:
	var from: Dictionary = room_named(drop[0])

	if from.is_empty() or room_named(drop[1]).is_empty():
		return

	var above: Vector3i = to_cell(drop[2], from["level"])

	if above in from["cells"]:
		holes[above] = true
		return

	for side in SIDES.filter(
		func(way: Vector2i) -> bool: return beside(above, way) in from["cells"]
	):
		open_edges[edge_of(above, side)] = true


## O pé da escada de fora dá para o campo, onde não há cômodo.
func _open_foot(stair: Dictionary) -> void:
	for cell: Vector3i in stair["cells"]:
		if cell.y == stair["low"] and room_at(beside(cell, stair["down"])) == NOBODY:
			open_edges[edge_of(cell, stair["down"])] = true


func _cut_corners(room: Dictionary) -> void:
	for cell: Vector3i in room["cells"]:
		var shut: Array = SIDES.filter(
			func(side: Vector2i) -> bool:
				return (
					room_at(beside(cell, side)) == NOBODY
					and not open_edges.has(edge_of(cell, side))
				)
		)

		if shut.size() == 2 and shut[0] + shut[1] != Vector2i.ZERO:
			cuts[cell] = shut[0] + shut[1]
