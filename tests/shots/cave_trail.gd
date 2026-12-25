class_name CaveTrail
extends RefCounted
## O caminho a pé entre dois pontos de uma caverna, para o piloto que saiu da trilha: busca em
## largura numa grade sobre o chão dela (CaveFloor), só onde cabe um corpo e o degrau se sobe.

const CELL: float = 0.6
const STEP: float = 0.32
## O corpo com folga, do degrau à cabeça.
const BODY: float = 0.46
const TALL: float = 1.5
const CHEST: float = 0.98
const MOST: int = 9000
const WAYS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
	Vector2i(1, 1),
	Vector2i(-1, 1),
	Vector2i(1, -1),
	Vector2i(-1, -1),
]

var _floor: CaveFloor
var _space: PhysicsDirectSpaceState3D
var _body: CapsuleShape3D = CapsuleShape3D.new()
var _open: Dictionary[Vector2i, bool] = {}


func _init(cave: CaveDungeon) -> void:
	_floor = cave.cave_floor
	_space = cave.get_world_3d().direct_space_state
	_body.radius = BODY
	_body.height = TALL


## Os pontos de from até perto de target; vazio se não há caminho.
func between(from: Vector2, target: Vector2) -> Array[Vector2]:
	var start: Vector2i = _nearest_open(from)
	var came: Dictionary[Vector2i, Vector2i] = {start: start}
	var queue: Array[Vector2i] = [start]
	var found: Array[Vector2] = []
	var head: int = 0

	while head < queue.size() and head < MOST:
		var here: Vector2i = queue[head]

		head += 1

		if (Vector2(here) * CELL).distance_to(target) < CELL:
			while here != start:
				found.append(Vector2(here) * CELL)
				here = came[here]

			found.append(Vector2(start) * CELL)
			found.reverse()

			return found

		for way in WAYS:
			var next: Vector2i = here + way

			if not came.has(next) and _climbs(here, next) and _fits(next):
				came[next] = here
				queue.append(next)

	return found


## O herói empurrou e não passou por aqui: a próxima busca dá a volta.
func shut(spot: Vector2) -> void:
	_open[Vector2i((spot / CELL).round())] = false


## Encostado na rocha, a casa dele não serve: começa na mais perto em que ele cabe.
func _nearest_open(from: Vector2) -> Vector2i:
	var middle: Vector2i = Vector2i((from / CELL).round())
	var best: Vector2i = middle
	var least: float = INF

	for index in 25:
		var cell: Vector2i = middle + Vector2i(index % 5 - 2, index / 5 - 2)
		var away: float = (Vector2(cell) * CELL).distance_to(from)

		if away < least and not is_nan(_height(cell)) and _fits(cell):
			best = cell
			least = away

	return best


func _climbs(from: Vector2i, next: Vector2i) -> bool:
	return absf(_height(next) - _height(from)) < STEP


## NAN fora do chão: nenhum degrau serve.
func _height(cell: Vector2i) -> float:
	return _floor.height_at(cell.x * CELL, cell.y * CELL)


func _fits(cell: Vector2i) -> bool:
	var query: PhysicsShapeQueryParameters3D

	if _open.has(cell):
		return _open[cell]

	query = PhysicsShapeQueryParameters3D.new()
	query.shape = _body
	query.collision_mask = Destruction.WORLD_LAYER
	query.transform.origin = Vector3(cell.x * CELL, _height(cell) + CHEST, cell.y * CELL)
	_open[cell] = _space.intersect_shape(query, 1).is_empty()

	return _open[cell]
