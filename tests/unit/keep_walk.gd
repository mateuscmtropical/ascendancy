class_name KeepWalk
extends RefCounted
## O caminho mais curto pela planta da masmorra (KeepPlan), de quadrado em quadrado, para os testes:
## o corpo do jogador anda por ele, e a busca diz a que cômodos se chega com as grades fechadas.
## O quadrado da escada é sempre o do andar de baixo dela.

var plan: KeepPlan
## Grades abertas (divisas).
var unlocked: Dictionary[Vector3i, bool] = {}
## Se há passagem reta entre dois quadrados vizinhos (enfeites no caminho); vazio, sempre há.
var is_clear: Callable


func _init(of_plan: KeepPlan) -> void:
	plan = of_plan


## Os quadrados de um cômodo a outro, com as pontas; vazio se não há caminho.
func way(from: Vector3i, target: Vector3i) -> Array[Vector3i]:
	var came: Dictionary[Vector3i, Vector3i] = spread(from)
	var steps: Array[Vector3i] = []
	var at: Vector3i = target

	if not came.has(target):
		return steps

	while at != from:
		steps.append(at)
		at = came[at]

	steps.append(from)
	steps.reverse()

	return steps


## Todo quadrado a que se chega -> de onde se veio.
func spread(from: Vector3i) -> Dictionary[Vector3i, Vector3i]:
	var came: Dictionary[Vector3i, Vector3i] = {from: from}
	var queue: Array[Vector3i] = [from]

	while not queue.is_empty():
		var cell: Vector3i = queue.pop_front()
		var fresh: Array = next_to(cell).filter(
			func(one: Vector3i) -> bool: return not came.has(one)
		)

		for one: Vector3i in fresh:
			came[one] = cell

		queue.append_array(fresh)

	return came


func next_to(cell: Vector3i) -> Array:
	var room: Dictionary = plan.rooms[plan.room_at(cell)]
	var found: Array = []

	for level in {room["low"]: true, room["level"]: true}:
		var here: Vector3i = Vector3i(cell.x, level, cell.z)

		found.append_array(KeepPlan.SIDES.filter(_is_open.bind(here)).map(_beyond.bind(here)))

	return found.filter(_is_walkable).filter(
		func(one: Vector3i) -> bool: return not is_clear.is_valid() or is_clear.call(cell, one)
	)


## Um quadrado firme do cômodo (nem canto chanfrado, nem buraco).
func inside(room: Dictionary) -> Vector3i:
	var firm: Array = room["cells"].map(_grounded).filter(_is_walkable)

	@warning_ignore("integer_division")
	return firm[firm.size() / 2]


## Os pés no meio do quadrado, também na escada.
func foot_of(cell: Vector3i) -> Vector3:
	var room: Dictionary = plan.rooms[plan.room_at(cell)]
	var spot: Vector3 = KeepPlan.spot_of(cell)

	if not KeepPlan.is_stairs(room):
		return spot

	var rect: Rect2i = room["at"][0]
	var down: Vector2 = room["down"]
	var from_middle: Vector2 = (
		Vector2(cell.x + 0.5, cell.z + 0.5) - Vector2(rect.position) - Vector2(rect.size) * 0.5
	)
	var length: float = absf(down.dot(rect.size))

	spot.y += (
		(0.5 - from_middle.dot(down) / length) * (room["level"] - room["low"]) * KeepPlan.LEVEL
	)

	return spot


func _is_open(side: Vector2i, cell: Vector3i) -> bool:
	var edge: Vector3i = KeepPlan.edge_of(cell, side)
	var beyond: int = plan.room_at(KeepPlan.beside(cell, side))

	if beyond == KeepPlan.NOBODY:
		return false

	return (
		beyond == plan.room_at(cell)
		or (plan.open_edges.has(edge) and (not plan.gates.has(edge) or unlocked.has(edge)))
	)


func _beyond(side: Vector2i, cell: Vector3i) -> Vector3i:
	return _grounded(KeepPlan.beside(cell, side))


func _grounded(cell: Vector3i) -> Vector3i:
	return Vector3i(cell.x, plan.rooms[plan.room_at(cell)]["low"], cell.z)


func _is_walkable(cell: Vector3i) -> bool:
	return (
		not plan.cuts.has(cell)
		and not plan.holes.has(cell)
		and not KeepPlan.is_lift(plan.rooms[plan.room_at(cell)])
	)
