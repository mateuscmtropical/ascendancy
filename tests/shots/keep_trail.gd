class_name KeepTrail
extends CaveTrail
## O caminho do piloto (CaveRun) no castelo do cavaleiro: de quadrado em quadrado pela planta
## (KeepWalk), do portão ao trono, com toda grade ainda fechada.

const PASS_RADIUS: float = 0.45
const PASS_HEIGHT: float = 1.3
const PASS_LIFT: float = 1.1

var _keep: DungeonKeep
var _walk: KeepWalk
var _goal: Vector3i
## Quadrados em que o herói empurrou e não passou.
var _blocked: Dictionary[Vector3i, bool] = {}


func _init(place: Dungeon) -> void:
	super(place)
	_keep = (place as KeepDungeon).keep
	_walk = KeepWalk.new(_keep.plan)
	_walk.is_clear = _is_way_clear


func route(_place: Dungeon, _yard: StaticBody3D) -> Array[Vector3]:
	var plan: KeepPlan = _keep.plan
	var start: Vector3i = KeepPlan.to_cell(
		plan.data["start"], plan.room_named("Gate wall")["level"]
	)
	var came: Dictionary[Vector3i, Vector3i] = _walk.spread(start)
	var near: Array = plan.room_named("Arena")["cells"].map(_walk._grounded).filter(
		func(cell: Vector3i) -> bool: return came.has(cell)
	)

	@warning_ignore("integer_division")
	_goal = near[near.size() / 2]

	return _feet(_walk.way(start, _goal))


func between(from: Vector3, target: Vector3) -> Array[Vector3]:
	return _feet(_walk.way(_cell_at(from), _cell_at(target)))


func shut(spot: Vector3) -> void:
	_blocked[_cell_at(spot)] = true


func _feet(cells: Array[Vector3i]) -> Array[Vector3]:
	var found: Array[Vector3] = []

	found.assign(
		cells.map(func(cell: Vector3i) -> Vector3: return _keep.to_global(_walk.foot_of(cell)))
	)

	return found


## O quadrado que se anda mais perto deste ponto do mundo.
func _cell_at(spot: Vector3) -> Vector3i:
	var here: Vector3 = _keep.to_local(spot)
	var best: Vector3i
	var least: float = INF

	for cell: Vector3i in _keep.plan.room_by_cell:
		var firm: Vector3i = _walk._grounded(cell)
		var away: float = _walk.foot_of(firm).distance_squared_to(here)

		if away < least and _walk._is_walkable(firm):
			best = firm
			least = away

	return best


## O corpo passa reto de um quadrado ao outro? Escada e desnível não contam.
func _is_way_clear(from: Vector3i, to: Vector3i) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	var start: Vector3 = _keep.to_global(_walk.foot_of(from))

	if _blocked.has(to):
		return false

	if _is_on_stairs(from) or _is_on_stairs(to):
		return true

	body.radius = PASS_RADIUS
	body.height = PASS_HEIGHT
	query.shape = body
	query.collision_mask = Destruction.WORLD_LAYER
	query.transform.origin = start + Vector3.UP * PASS_LIFT
	query.motion = _keep.to_global(_walk.foot_of(to)) - start

	return _space.cast_motion(query)[0] >= 1.0


func _is_on_stairs(cell: Vector3i) -> bool:
	return KeepPlan.is_stairs(_keep.plan.rooms[_keep.plan.room_at(cell)])
