class_name CaveTrail
extends RefCounted
## O caminho do piloto (CaveRun) numa caverna: da porta ao salão pelos pontos que os testes já andam
## e, quando ele sai da trilha, a volta: busca em largura numa grade sobre o chão dela (CaveFloor),
## só onde cabe um corpo e o degrau se sobe. No castelo, o KeepTrail.

## O caminho de cada lugar: o teste dele e as constantes, em ordem.
const ROUTES: Dictionary[StringName, Array] = {
	&"mini_south": ["test_mine", "TO_THE_HALL", "DOWN_THE_RAMP", "TO_THE_ARENA"],
	&"mini_island": ["test_temple", "TO_THE_SANCTUM"],
	&"mini_southwest": ["test_ravine", "TO_THE_TANK"],
	&"mini_east": ["test_tower", "UP_THE_SHAFT"],
	&"mini_north": ["test_burrow", "TO_THE_ROOTS", "TO_THE_PIT", "TO_THE_DEN"],
	&"boss_3": ["test_mire", "TO_THE_CELLS", "DOWN_THE_WELL", "TO_THE_HALL"],
	&"floor_boss": ["test_citadel", "DOWN_TO_THE_TOWN", "UP_TO_THE_HALL"],
}
const YARD: Vector3 = Vector3(80.0, 2.0, 70.0)
const STARTS_AWAY: float = 12.0
const CELL: float = 0.6
const STEP: float = 0.32
const LEAP: float = 2.0
## O corpo com folga, do degrau à cabeça.
const BODY: float = 0.4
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
## Onde o zero da planta está no mundo (no CaveRun, no zero dele).
var _origin: Vector3
var _space: PhysicsDirectSpaceState3D
var _body: CapsuleShape3D = CapsuleShape3D.new()
var _open: Dictionary[Vector2i, bool] = {}


func _init(place: Dungeon) -> void:
	_space = place.get_world_3d().direct_space_state
	_origin = place.global_position
	_body.radius = BODY
	_body.height = TALL

	if place is CaveDungeon:
		_floor = (place as CaveDungeon).cave_floor


## Os pontos da porta ao salão. O terreiro diante da boca, onde esperam os guardas da porta, ganha
## chão em yard, e o herói começa nele.
func route(place: Dungeon, yard: StaticBody3D) -> Array[Vector3]:
	var inward: float = signf(place.arena_center().z)
	var found: Array[Vector3] = [_foot(Vector2(0.0, -inward * STARTS_AWAY))]
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	for spot in tested_way(place.boss_id):
		if spot.y * inward > 0.0:
			found.append(_foot(spot))

	box.size = YARD
	shape.shape = box
	yard.add_child(shape)
	shape.global_position = Vector3(0.0, -YARD.y * 0.5, -inward * (YARD.z * 0.5 + 0.5))

	return found


## O caminho que os testes do lugar andam, em (x, z) da planta.
static func tested_way(boss_id: StringName) -> Array[Vector2]:
	var names: Array = ROUTES[boss_id]
	var tested: Dictionary = (
		(load("res://tests/unit/%s.gd" % names[0]) as GDScript).get_script_constant_map()
	)
	var found: Array[Vector2] = []

	for name: String in names.slice(1):
		found.append_array(tested[name])

	return found


## Os pontos de from até perto de target; vazio se não há caminho.
func between(from: Vector3, target: Vector3) -> Array[Vector3]:
	var found: Array[Vector3] = []

	found.assign(
		_search(_flat(from), _flat(target)).map(
			func(spot: Vector2) -> Vector3: return _origin + _foot(spot)
		)
	)

	return found


func _foot(spot: Vector2) -> Vector3:
	var height: float = _floor.height_at(spot.x, spot.y)

	return Vector3(spot.x, 0.0 if is_nan(height) else height, spot.y)


func _search(from: Vector2, target: Vector2) -> Array[Vector2]:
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


## Do mundo para a planta, sem altura.
func _flat(spot: Vector3) -> Vector2:
	return Vector2(spot.x - _origin.x, spot.z - _origin.z)


## O herói empurrou e não passou por aqui: a próxima busca dá a volta.
func shut(spot: Vector3) -> void:
	_open[Vector2i((_flat(spot) / CELL).round())] = false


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


## Sobe um degrau de cada vez e desce de um pulo.
func _climbs(from: Vector2i, next: Vector2i) -> bool:
	var rise: float = _height(next) - _height(from)

	return rise < STEP and rise > -LEAP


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
	query.transform.origin = (
		_origin + Vector3(cell.x * CELL, _height(cell) + CHEST, cell.y * CELL)
	)
	_open[cell] = _space.intersect_shape(query, 1).is_empty()

	return _open[cell]
