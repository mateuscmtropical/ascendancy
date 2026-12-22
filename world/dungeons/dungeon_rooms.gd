class_name DungeonRooms
extends RefCounted
## Ergue as salas de uma masmorra a partir de um mapa de quadrados de 4 m (TILE): a planta só diz
## que quadrados cada sala ocupa, em que andar (LEVEL m cada) e por onde se passa. Daqui saem os
## pisos, uma parede em cada divisa sem passagem, o arrimo por baixo do que é mais alto e o
## parapeito onde a sala olha para a lava. Só dados: devolve peças [nome, posição, giro em graus].
##
## Sala: {"name", "at": Rect2i(coluna, fileira, largura, fundo), "level", "floor": pisos que se
## sorteiam, "walls": paredes que se revezam}. Sem "floor" é o lago de lava. Passagem e nicho:
## [quadrado Vector3i(coluna, andar, fileira), lado Vector2i(x, z)].

const TILE: float = 4.0
const LEVEL: float = 3.2
const LEVELS: int = 4
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const RETAINING: String = "terrace"
const PARAPET: String = "terrace_parapet"
const NICHE: String = "niche_wall"
## A parede de salão desce 3,6 m abaixo do piso dela: dispensa o arrimo de cima.
const DEEP_WALL: String = "hall_wall"
## Parede de vala: dois arrimos empilhados, de face para dentro.
const TRENCH: String = "trench"
const TRENCH_LEVELS: int = 2

var _rooms: Array
var _origin: Vector2
var _room_by_cell: Dictionary[Vector3i, int] = {}
var _open_edges: Dictionary[Vector3i, bool] = {}
var _niche_edges: Dictionary[Vector3i, bool] = {}


## origin: o meio (x, z) do quadrado (0, 0).
static func pieces(rooms: Array, openings: Array, niches: Array, origin: Vector2) -> Array:
	return DungeonRooms.new(rooms, openings, niches, origin)._all_pieces()


## O chão da sala em metros da planta.
static func ground_of(room: Dictionary, origin: Vector2) -> Rect2:
	var cells: Rect2i = room["at"]

	return Rect2(
		origin + (Vector2(cells.position) - Vector2.ONE * 0.5) * TILE, Vector2(cells.size) * TILE
	)


## Só os pisos dos quadrados de room, sorteados entre names.
static func floor_of(room: Dictionary, names: Array, origin: Vector2) -> Array:
	return cells_of(room).map(_floor_piece.bind(names, origin))


static func cells_of(room: Dictionary) -> Array:
	var cells: Rect2i = room["at"]

	return range(cells.get_area()).map(
		func(index: int) -> Vector3i:
			@warning_ignore("integer_division")
			var row: int = index / cells.size.x

			return Vector3i(
				cells.position.x + index % cells.size.x, room["level"], cells.position.y + row
			)
	)


func _init(rooms: Array, openings: Array, niches: Array, origin: Vector2) -> void:
	_rooms = rooms
	_origin = origin

	for index in rooms.size():
		_claim(cells_of(rooms[index]), index)

	for opening: Array in openings:
		_open_edges[_edge_key(opening[0], opening[1])] = true

	for niche: Array in niches:
		_niche_edges[_edge_key(niche[0], niche[1])] = true


func _claim(cells: Array, room: int) -> void:
	for cell: Vector3i in cells:
		_room_by_cell[cell] = room


func _all_pieces() -> Array:
	var found: Array = []

	for cell: Vector3i in _room_by_cell.keys().filter(_has_floor):
		found.append(_floor_piece(cell, _rooms[_room_by_cell[cell]]["floor"], _origin))
		found.append_array(SIDES.reduce(_with_edge.bind(cell), []))

	return found


## A divisa entre dois quadrados do mesmo andar é a mesma vista dos dois lados.
static func _edge_key(cell: Vector3i, side: Vector2i) -> Vector3i:
	return Vector3i(cell.x * 2 + side.x, cell.y, cell.z * 2 + side.y)


func _has_floor(cell: Vector3i) -> bool:
	return _rooms[_room_by_cell[cell]].has("floor")


## O pé da divisa do lado side do quadrado, na altura de level.
func _spot(cell: Vector3i, side: Vector2i, level: int) -> Vector3:
	var flat: Vector2 = _origin + (Vector2(cell.x, cell.z) + Vector2(side) * 0.5) * TILE

	return Vector3(flat.x, level * LEVEL, flat.y)


## A peça e o giro saem de um sorteio fixo da posição (a mesma masmorra sempre).
static func _floor_piece(cell: Vector3i, names: Array, origin: Vector2) -> Array:
	var draw: int = absi(hash(cell))
	@warning_ignore("integer_division")
	var quarter_turns: int = (draw / 7) % 4

	return [
		names[draw % names.size()],
		Vector3(origin.x + cell.x * TILE, cell.y * LEVEL, origin.y + cell.z * TILE),
		90.0 * quarter_turns,
	]


func _with_edge(found: Array, side: Vector2i, cell: Vector3i) -> Array:
	return found + _edge(cell, side)


func _edge(cell: Vector3i, side: Vector2i) -> Array:
	var next: Vector3i = cell + Vector3i(side.x, 0, side.y)
	var turn: float = rad_to_deg(atan2(side.x, side.y))
	var top: Array
	var lowest_covered: int

	if _is_drawn_elsewhere(cell, next):
		return []

	top = _top_of_edge(cell, side, turn)

	# Do outro lado o piso é da mesma altura, ou passa uma sala por baixo: nada a arrimar.
	if _room_by_cell.has(next) or _is_over_a_passage(cell, next):
		return top

	lowest_covered = cell.y - (1 if _reaches_down(top) else 0)

	return (
		top
		+ range(_level_beyond(next), lowest_covered).map(
			func(level: int) -> Array: return [RETAINING, _spot(cell, side, level), turn]
		)
	)


## O que se ergue na divisa: nada na passagem, o nicho, o parapeito sobre a lava ou a parede.
func _top_of_edge(cell: Vector3i, side: Vector2i, turn: float) -> Array:
	var key: Vector3i = _edge_key(cell, side)

	if _open_edges.has(key):
		return []

	if _niche_edges.has(key):
		return [[NICHE, _spot(cell, side, cell.y), turn]]

	if _is_lava(cell + Vector3i(side.x, 0, side.y)):
		return [[PARAPET, _spot(cell, side, cell.y - 1), turn]]

	return _wall(cell, side, turn)


func _wall(cell: Vector3i, side: Vector2i, turn: float) -> Array:
	var names: Array = _rooms[_room_by_cell[cell]]["walls"]
	var wall: String = names[absi(hash(_edge_key(cell, side))) % names.size()]

	if wall != TRENCH:
		return [[wall, _spot(cell, side, cell.y), turn]]

	return range(TRENCH_LEVELS).map(
		func(level: int) -> Array:
			return [RETAINING, _spot(cell, side, cell.y + level), turn + 180.0]
	)


## A peça de cima já cobre o andar logo abaixo do piso.
func _reaches_down(top: Array) -> bool:
	return top.any(
		func(piece: Array) -> bool:
			return piece[0] == PARAPET or String(piece[0]).begins_with(DEEP_WALL)
	)


## Mesma sala: sem divisa. Outra sala no mesmo andar: uma parede só, da primeira da lista. Vizinho
## mais alto: a parede é dele e o arrimo desce até aqui.
func _is_drawn_elsewhere(cell: Vector3i, next: Vector3i) -> bool:
	if _room_by_cell.has(next) and _has_floor(next):
		return _room_by_cell[next] <= _room_by_cell[cell]

	return _levels_at(next).any(
		func(level: int) -> bool:
			return level > cell.y and not _room_by_cell.has(Vector3i(cell.x, level, cell.z))
	)


## Dos dois lados passa, por baixo, a mesma sala: ali é ponte, sem arrimo.
func _is_over_a_passage(cell: Vector3i, next: Vector3i) -> bool:
	return range(cell.y).any(
		func(level: int) -> bool:
			var here: int = _room_by_cell.get(Vector3i(cell.x, level, cell.z), -1)

			return here >= 0 and here == _room_by_cell.get(Vector3i(next.x, level, next.z), -1)
	)


## O andar mais alto do lado de lá, abaixo deste; fora das salas, o campo (0).
func _level_beyond(next: Vector3i) -> int:
	return (
		_levels_at(next)
		. filter(func(level: int) -> bool: return level < next.y)
		. reduce(func(highest: int, level: int) -> int: return maxi(highest, level), 0)
	)


func _levels_at(cell: Vector3i) -> Array:
	return range(LEVELS).filter(
		func(level: int) -> bool: return _room_by_cell.has(Vector3i(cell.x, level, cell.z))
	)


## O que se vê daquele lado, embaixo, é a lava.
func _is_lava(next: Vector3i) -> bool:
	return next.y > 0 and _levels_at(next) == [0] and not _has_floor(Vector3i(next.x, 0, next.z))
