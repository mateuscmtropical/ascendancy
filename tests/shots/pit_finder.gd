class_name PitFinder
extends RefCounted
## Acha as fendas de onde o herói não sai: anda com o corpo dele por toda casa a que se chega da
## porta, a pé, pulando ou caindo; as casas que parecem sem volta são tentadas de verdade, com o
## corpo do jogador correndo e pulando para todo lado, e só as que o seguram contam.

const CELL: float = 0.5
## O corpo do jogador (player.tscn), com um fio de folga.
const RADIUS: float = 0.34
const TALL: float = 1.8
## O degrau de uma casa à outra e o que o pulo alcança (JUMP_VELOCITY e RISE_GRAVITY).
const STEP: float = 0.5
const JUMP: float = 1.05
const DROP: float = 40.0
const NEAR: float = 0.25
## Mais em pé que isto (floor_max_angle) o herói escorrega e não pula.
const FLOOR_Y: float = 0.7
## Alturas mais perto que isto são o mesmo lugar.
const LAYER: float = 0.4
const MOST: int = 160000
## Casas presas a menos disto são a mesma fenda.
const SAME_PIT: float = 1.6
## A tentativa de sair: correr e pular reto, em TRIES rumos.
const TRIES: int = 16
## Mais fundo que isto sob a casa mais baixa ele está atrás da pele da rocha, onde ninguém chega.
const BEHIND: float = 2.0
const TRY_SECONDS: float = 2.5
const FRAME: float = 1.0 / 60.0
const RUN: float = 5.0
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

var spots: PackedVector3Array = PackedVector3Array()

var _space: PhysicsDirectSpaceState3D
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _by_cell: Dictionary[Vector2i, PackedInt32Array] = {}
var _free: PackedByteArray
var _lowest: float = 0.0
var _firm: PackedByteArray = PackedByteArray()
var _back: Array[PackedInt32Array] = []


func _init(space: PhysicsDirectSpaceState3D) -> void:
	var body: CapsuleShape3D = CapsuleShape3D.new()

	body.radius = RADIUS
	body.height = TALL
	_space = space
	_query.shape = body
	_query.collision_mask = Destruction.WORLD_LAYER


## O fundo das fendas que seguram hero, para quem entra em from; inside diz se um ponto ainda é do
## lugar.
func pits(from: Vector3, inside: Callable, hero: CharacterBody3D) -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()

	for pit: PackedVector3Array in _grouped(_trapped(from, inside)):
		var bottom: Vector3 = pit[0]

		for spot in pit:
			if spot.y < bottom.y:
				bottom = spot

		if not range(TRIES).any(func(way: int) -> bool: return _gets_out(hero, bottom, way)):
			found.append(bottom)

	return found


func _trapped(from: Vector3, inside: Callable) -> PackedVector3Array:
	var found: PackedVector3Array = PackedVector3Array()
	var head: int = 0

	_land(Vector2i((Vector2(from.x, from.z) / CELL).round()), from.y + 0.3)

	while head < spots.size() and head < MOST:
		_leave(head, inside)
		head += 1

	_free = _way_out()
	_lowest = Array(spots).reduce(
		func(least: float, spot: Vector3) -> float: return minf(least, spot.y), INF
	)

	for index in spots.size():
		if _free[index] == 0:
			found.append(spots[index])

	return found


func _grouped(trapped: PackedVector3Array) -> Array[PackedVector3Array]:
	var found: Array[PackedVector3Array] = []

	for spot in trapped:
		var home: int = found.find_custom(
			func(pit: PackedVector3Array) -> bool:
				return Array(pit).any(
					func(other: Vector3) -> bool: return other.distance_to(spot) < SAME_PIT
				)
		)

		if home < 0:
			found.append(PackedVector3Array([spot]))
		else:
			found[home].append(spot)

	return found


## Correndo e pulando no rumo way a partir de bottom, chega a uma casa que tem volta.
func _gets_out(hero: CharacterBody3D, bottom: Vector3, way: int) -> bool:
	var pace: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * way / TRIES) * RUN
	var fall: float = 0.0

	hero.global_position = bottom + Vector3.UP * 0.05
	hero.force_update_transform()

	for step in int(TRY_SECONDS / FRAME):
		fall -= (
			(HeroMotion.TUNING.rise_gravity if fall > 0.0 else HeroMotion.TUNING.fall_gravity)
			* FRAME
		)

		if hero.is_on_floor():
			if step > 0 and _is_free(hero.global_position):
				return true

			fall = PlayerController.JUMP_VELOCITY

		if hero.global_position.y < _lowest - BEHIND:
			return true

		hero.velocity = pace + Vector3.UP * fall
		hero.move_and_slide()
		fall = hero.velocity.y

	return false


func _is_free(spot: Vector3) -> bool:
	return Array(_by_cell.get(_cell_of(spot), PackedInt32Array())).any(
		func(index: int) -> bool: return _free[index] == 1 and absf(spots[index].y - spot.y) < LAYER
	)


func _leave(index: int, inside: Callable) -> void:
	var spot: Vector3 = spots[index]
	var cell: Vector2i = _cell_of(spot)
	var lifts: PackedFloat32Array = (
		PackedFloat32Array([0.03, STEP, JUMP]) if _firm[index] == 1 else PackedFloat32Array([0.03])
	)

	for way in WAYS:
		if not inside.call((cell.x + way.x) * CELL, (cell.y + way.y) * CELL):
			continue

		for lift in lifts:
			var there: int = _go(index, cell + way, lift)

			# Uma faixa em pé demais no meio do caminho: ele a passa num pulo mais comprido.
			if there >= 0 and _firm[there] == 0 and _firm[index] == 1:
				_go(index, cell + way * 2, JUMP)

			if there >= 0:
				break


func _go(index: int, next: Vector2i, lift: float) -> int:
	var spot: Vector3 = spots[index]
	var there: int = _land(next, spot.y + lift) if _passes(spot, next, lift) else -1

	if there >= 0:
		_back[there].append(index)

	return there


## Erguido lift, o corpo vai de spot a next sem atravessar a pele da rocha, que não tem espessura.
func _passes(spot: Vector3, next: Vector2i, lift: float) -> bool:
	var raised: Vector3 = spot + Vector3.UP * lift
	var way: Vector3 = Vector3(next.x * CELL - spot.x, 0.0, next.y * CELL - spot.z)

	# O cast_motion ignora a pele em que o corpo já toca.
	return _fits(raised) and _share(raised, way) >= 1.0


## Onde o corpo pousa solto em cell na altura height; -1 se não cabe ali.
func _land(cell: Vector2i, height: float) -> int:
	var spot: Vector3 = Vector3(cell.x * CELL, height, cell.y * CELL)
	var share: float

	if not _fits(spot):
		return -1

	share = _share(spot, Vector3.DOWN * DROP)

	if share >= 1.0:
		return -1

	# A busca do cast_motion acerta até 1/256 do caminho: a segunda, curta, encosta o corpo; parte de
	# mais alto porque ele ignora o chão em que o corpo já toca.
	spot.y += minf(NEAR, DROP * share) - DROP * share
	spot.y -= _share(spot, Vector3.DOWN * NEAR * 2.0) * NEAR * 2.0

	for index: int in _by_cell.get(cell, PackedInt32Array()):
		if absf(spots[index].y - spot.y) < LAYER:
			return index

	_query.transform.origin = spot + Vector3.UP * (TALL * 0.5 - 0.02)
	_query.motion = Vector3.ZERO
	spots.append(spot)
	_firm.append(1 if _space.get_rest_info(_query).get("normal", Vector3.UP).y > FLOOR_Y else 0)
	_back.append(PackedInt32Array())
	_by_cell[cell] = _by_cell.get(cell, PackedInt32Array()) + PackedInt32Array([spots.size() - 1])

	return spots.size() - 1


func _fits(foot: Vector3) -> bool:
	_query.transform.origin = foot + Vector3.UP * TALL * 0.5
	_query.motion = Vector3.ZERO

	return _space.intersect_shape(_query, 1).is_empty()


func _share(foot: Vector3, motion: Vector3) -> float:
	_query.transform.origin = foot + Vector3.UP * TALL * 0.5
	_query.motion = motion

	return _space.cast_motion(_query)[0]


## De trás para a frente a partir da porta: quem consegue voltar a ela.
func _way_out() -> PackedByteArray:
	var free: PackedByteArray = PackedByteArray()
	var queue: PackedInt32Array = PackedInt32Array([0])
	var head: int = 0

	free.resize(spots.size())
	free[0] = 1

	while head < queue.size():
		for index in _back[queue[head]]:
			if free[index] == 0:
				free[index] = 1
				queue.append(index)

		head += 1

	return free


func _cell_of(spot: Vector3) -> Vector2i:
	return Vector2i((Vector2(spot.x, spot.z) / CELL).round())
