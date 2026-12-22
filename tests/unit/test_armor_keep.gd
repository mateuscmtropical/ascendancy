extends GutTest
## A masmorra das armaduras vivas (armor_keep.json, o mapa do dono) montada nos trechos A, B e H: o
## corpo do jogador de verdade anda até cada cômodo sem pular; nenhuma divisa fechada e nenhum piso
## deixa passar para fora; baús e armaduras nascem em lugar livre; e o trono olha para a porta. Na
## planta inteira, chega-se a toda alavanca com a grade dela ainda fechada.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BUILT: String = "ABH"
const SPEED: float = 6.0
const GRAVITY: float = 22.0
const STEP_SECONDS: float = 1.0 / 60.0
const ARRIVE: float = 0.4
const STALL_STEPS: int = 90
const HEIGHT_SLACK: float = 0.6
const CHEST_HEIGHT: float = 1.2
const OPEN_RUN: float = 18.0
const REACH: float = 2.6

var _keep: DungeonKeep
var _walk: KeepWalk
var _ground: StaticBody3D = StaticBody3D.new()


func before_all() -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = WorldBoundaryShape3D.new()
	_ground.add_child(shape)
	_ground.position.y = -0.1
	add_child(_ground)
	_keep = DungeonKeep.make(BUILT)
	add_child(_keep)
	_walk = KeepWalk.new(_keep.plan)
	await wait_physics_frames(2)
	_walk.is_clear = _is_way_clear


func after_all() -> void:
	_keep.free()
	_ground.free()


func test_every_room_from_the_gate_to_the_square_is_walked() -> void:
	var start: Vector3i = KeepPlan.to_cell(
		_keep.plan.data["start"], _keep.plan.room_named("Gate wall")["level"]
	)

	var failures: Array = await _walk_through("AB", start)

	assert_true(failures.is_empty(), "\n".join(failures))


func test_every_room_from_the_viaduct_to_the_throne_is_walked() -> void:
	var failures: Array = await _walk_through(
		"H", _walk.inside(_keep.plan.room_named("Viaduct foot"))
	)

	assert_true(failures.is_empty(), "\n".join(failures))


## À altura do peito, do meio do quadrado para fora: divisa fechada sempre para o corpo.
func test_no_shut_edge_lets_the_hero_out() -> void:
	var leaks: Array = []

	for cell: Vector3i in _firm_squares():
		leaks.append_array(_leaks(cell))

	assert_true(leaks.is_empty(), str(leaks))


## Pedido do dono: nenhum pátio vazio. Reta livre máxima, em metros, do meio de cada quadrado.
func test_the_first_yard_has_no_long_empty_run() -> void:
	var yard: Dictionary = _keep.plan.room_named("Long yard")
	var long: Array = []

	for cell: Vector3i in yard["cells"].filter(_is_standable):
		for side in KeepPlan.SIDES:
			var from: Vector3 = KeepPlan.spot_of(cell) + Vector3.UP * 0.6

			if not _hits(from, from + Vector3(side.x, 0, side.y) * OPEN_RUN):
				long.append([cell, side])

	assert_true(long.is_empty(), str(long))


func test_every_square_has_its_floor() -> void:
	var gaps: Array = _firm_squares().filter(_has_no_floor)

	assert_true(gaps.is_empty(), str(gaps))


func test_chests_and_armors_have_room_to_stand() -> void:
	var plan: KeepPlan = _keep.plan
	var stuck: Array = []

	for post: Dictionary in plan.data["posts"]:
		var room: Dictionary = plan.room_named(post["room"])

		if not room.is_empty():
			stuck.append_array(
				(
					post["who"]
					. map(func(who: Array) -> Vector3i: return _cell_in(room, who[0]))
					. filter(_is_crowded)
				)
			)

	assert_true(stuck.is_empty(), str(stuck))
	assert_eq(_keep.chests.size(), 8, "the chests of A, B and H")


func test_the_throne_faces_the_arena_door() -> void:
	var throne: Node3D = _keep.regions["H"].get_node(^"Throne")
	var door: Vector3 = _walk.foot_of(_walk.inside(_keep.plan.room_named("Short hall")))
	var arena: Vector3 = _walk.foot_of(_walk.inside(_keep.plan.room_named("Arena")))

	assert_gt(throne.basis.z.normalized().dot((door - throne.position).normalized()), 0.95)
	assert_lt(arena.y, 0.1, "the arena is on the ground")


## Só com o que abre por dentro: cada volta alcança mais alavancas, até não sobrar grade nem cômodo.
func test_every_lever_is_reached_with_its_own_gate_still_shut() -> void:
	var walk: KeepWalk = KeepWalk.new(KeepPlan.read())
	var reached: Dictionary[String, bool] = {}

	assert_eq(walk.plan.gates.size(), 3)

	for gate in walk.plan.gates:
		walk.plan.gates.keys().map(func(one: Vector3i) -> void: walk.unlocked[one] = true)
		walk.unlocked.erase(gate)
		reached = _rooms_reached(walk)
		assert_true(reached.has(walk.plan.gates[gate]), "lever of %s" % walk.plan.gates[gate])

	walk.unlocked.clear()

	for gate in walk.plan.gates:
		reached = _rooms_reached(walk)
		(
			walk
			. plan
			. gates
			. keys()
			. filter(func(one: Vector3i) -> bool: return reached.has(walk.plan.gates[one]))
			. map(func(one: Vector3i) -> void: walk.unlocked[one] = true)
		)

	assert_eq(walk.unlocked.size(), 3, "every gate opens in the end")
	reached = _rooms_reached(walk)

	var missed: Array = walk.plan.rooms.filter(
		func(room: Dictionary) -> bool:
			return not room.has("sealed") and not reached.has(room["name"])
	)

	assert_true(missed.is_empty(), str(missed))


## Na foto as tochas perto da câmera ficavam só na brasa: a labareda do FireLook some a 6 m da lente.
func test_the_flames_stay_lit_beside_the_hero() -> void:
	var flames: DungeonFlames = _keep.regions["A"].get_node(^"Flames")
	var look: ShaderMaterial = flames.multimesh.mesh.surface_get_material(0)
	var usual: ShaderMaterial = FireLook.for_cell_size(1.0).flame_mesh.material

	assert_lte(look.get_shader_parameter(&"near_fade_to"), 1.0)
	assert_gt(
		usual.get_shader_parameter(&"near_fade_to"), 1.0, "the fire of the spells still fades"
	)


## Eram 181 luzes na masmorra inteira: fogo ao lado de fogo aceso queima sem luz própria.
func test_fires_side_by_side_share_one_light() -> void:
	var fires: Dictionary[String, Array] = {
		"torch": [Vector3.ZERO, 0.4, 11.0], "brazier": [Vector3.ZERO, 1.3, 18.0]
	}
	var burning: Array = [
		["torch", Vector3(5, 0, 0), 0.0],
		["brazier", Vector3.ZERO, 0.0],
		["torch", Vector3(5, 6, 0), 0.0],
		["torch", Vector3(30, 0, 0), 0.0],
	]

	assert_eq(DungeonFlames.lights_of(burning, fires, 13.0).size(), 3, "the brazier, upstairs, far")
	assert_eq(DungeonFlames.lights_of(burning, fires, 0.0).size(), 4, "no gap, every fire")


func test_the_towers_have_their_corners_cut() -> void:
	var plan: KeepPlan = KeepPlan.read()

	for called: String in ["Gate wall", "Lift ring", "Tower top", "Drop tower", "Hidden tower"]:
		assert_gt(
			(
				plan
				. room_named(called)["cells"]
				. filter(func(cell: Vector3i) -> bool: return plan.cuts.has(cell))
				. size()
			),
			1,
			called
		)


func test_the_armors_stay_within_what_the_owner_asked() -> void:
	var plan: KeepPlan = KeepPlan.read()
	var sizes: Array = plan.data["posts"].map(
		func(post: Dictionary) -> int: return post["who"].size()
	)

	assert_between(sizes.reduce(func(sum: int, size: int) -> int: return sum + size, 0), 45, 60)
	assert_lte(sizes.max(), 4, "at most four wake together")
	assert_between(plan.data["chests"].size(), 15, 20)


## Os cômodos a que se chega a pé, por quedas, pelo elevador e pelas subidas ainda sem escada.
func _rooms_reached(walk: KeepWalk) -> Dictionary[String, bool]:
	var reached: Dictionary[String, bool] = {}
	var queue: Array = ["Gate wall"]

	while not queue.is_empty():
		var called: String = queue.pop_front()
		var fresh: Array = _rooms_from(walk, called).filter(
			func(one: String) -> bool: return not reached.has(one)
		)

		for one: String in fresh:
			reached[one] = true

		queue.append_array(fresh)

	return reached


func _rooms_from(walk: KeepWalk, called: String) -> Array:
	var data: Dictionary = walk.plan.data
	var found: Dictionary[String, bool] = {}
	var stops: Array = data["lift"]["stops"]

	for cell in walk.spread(walk.inside(walk.plan.room_named(called))):
		found[walk.plan.rooms[walk.plan.room_at(cell)]["name"]] = true

	return (
		found.keys()
		+ data["drops"].filter(_starts_at.bind(called)).map(_end_of)
		+ data["climbs"].filter(_starts_at.bind(called)).map(_end_of)
		+ (stops if called in stops else [])
	)


func _starts_at(link: Array, called: String) -> bool:
	return link[0] == called


func _end_of(link: Array) -> String:
	return link[1]


## Vai a pé a cada cômodo dos trechos, um depois do outro; devolve o que deu errado.
func _walk_through(letters: String, start: Vector3i) -> Array:
	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var failures: Array = []
	var at: Vector3i = start

	add_child_autofree(hero)
	hero.set_physics_process(false)
	hero.global_position = _walk.foot_of(start) + Vector3.UP * 0.2
	await wait_physics_frames(2)

	for room in _keep.plan.rooms.filter(
		func(one: Dictionary) -> bool: return one["region"] in letters and not one.has("sealed")
	):
		var goal: Vector3i = _goal_in(room, at)
		var route: Array[Vector3i] = _walk.way(at, goal)
		var failure: String = "no way" if route.is_empty() else _follow(hero, route)

		if not failure.is_empty():
			failures.append("%s: %s" % [room["name"], failure])
			hero.global_position = _walk.foot_of(goal) + Vector3.UP * 0.2

		at = goal

	return failures


## Um quadrado do cômodo a que se chega sem esbarrar em enfeite; sem nenhum, o do meio dele.
func _goal_in(room: Dictionary, from: Vector3i) -> Vector3i:
	var came: Dictionary[Vector3i, Vector3i] = _walk.spread(from)
	var near: Array = room["cells"].map(_walk._grounded).filter(
		func(cell: Vector3i) -> bool: return came.has(cell)
	)

	@warning_ignore("integer_division")
	return _walk.inside(room) if near.is_empty() else near[near.size() / 2]


func _follow(hero: PlayerController, route: Array[Vector3i]) -> String:
	for cell in route:
		var failure: String = _walk_to(hero, _walk.foot_of(cell))

		if not failure.is_empty():
			return failure

	return ""


func _walk_to(hero: PlayerController, target: Vector3) -> String:
	var best: float = INF
	var stalled: int = 0

	while stalled < STALL_STEPS:
		var away: Vector3 = (target - hero.global_position) * Vector3(1.0, 0.0, 1.0)

		if away.length() < ARRIVE:
			var error: float = hero.global_position.y - target.y

			return "" if absf(error) < HEIGHT_SLACK else "%s: height off by %.2f" % [target, error]

		stalled = 0 if away.length() < best - 0.02 else stalled + 1
		best = minf(best, away.length())
		_step(hero, away.normalized())

	return "stuck at %s on the way to %s" % [hero.global_position, target]


func _step(hero: PlayerController, direction: Vector3) -> void:
	var fall: float = 0.0 if hero.is_on_floor() else hero.velocity.y - GRAVITY * STEP_SECONDS

	hero.climb_step(direction * SPEED * STEP_SECONDS)
	hero.velocity = direction * SPEED + Vector3.UP * fall
	hero.move_and_slide()


func _firm_squares() -> Array:
	var squares: Dictionary[Vector3i, bool] = {}

	for cell in _keep.plan.room_by_cell:
		squares[_walk._grounded(cell)] = true

	return squares.keys().filter(_walk._is_walkable)


func _leaks(cell: Vector3i) -> Array:
	var sides: Array = KeepPlan.SIDES.filter(_lets_out.bind(cell))

	return sides.map(func(side: Vector2i) -> Array: return [cell, side])


func _lets_out(side: Vector2i, cell: Vector3i) -> bool:
	var from: Vector3 = _walk.foot_of(cell) + Vector3.UP * CHEST_HEIGHT

	return (
		not _is_passage(cell, side) and not _hits(from, from + Vector3(side.x, 0, side.y) * REACH)
	)


## Passagem em qualquer dos andares do quadrado, contando a que dá para o mesmo cômodo.
func _is_passage(cell: Vector3i, side: Vector2i) -> bool:
	var room: Dictionary = _keep.plan.rooms[_keep.plan.room_at(cell)]

	return range(room["low"], room["level"] + 1).any(
		func(level: int) -> bool: return _walk._is_open(side, Vector3i(cell.x, level, cell.z))
	)


## O corpo passa reto de um quadrado ao outro? Escada e desnível não contam.
func _is_way_clear(from: Vector3i, to: Vector3i) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()

	body.radius = 0.45
	body.height = 1.3
	query.shape = body
	query.collision_mask = 1
	query.transform.origin = _walk.foot_of(from) + Vector3.UP * 1.1
	query.motion = _walk.foot_of(to) - _walk.foot_of(from)

	return (
		_is_on_stairs(from)
		or _is_on_stairs(to)
		or _keep.get_world_3d().direct_space_state.cast_motion(query)[0] >= 1.0
	)


func _is_on_stairs(cell: Vector3i) -> bool:
	return KeepPlan.is_stairs(_keep.plan.rooms[_keep.plan.room_at(cell)])


func _has_no_floor(cell: Vector3i) -> bool:
	var foot: Vector3 = _walk.foot_of(cell)

	return not _hits(foot + Vector3.UP, foot + Vector3.DOWN * 0.4)


func _cell_in(room: Dictionary, at: Array) -> Vector3i:
	return KeepPlan.to_cell(at, room["level"])


func _is_crowded(cell: Vector3i) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var ball: SphereShape3D = SphereShape3D.new()

	ball.radius = 0.8
	query.shape = ball
	query.transform.origin = KeepPlan.spot_of(cell) + Vector3.UP * CHEST_HEIGHT
	query.collision_mask = 1

	return (
		_keep.plan.cuts.has(cell)
		or not _keep.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
	)


func _is_standable(cell: Vector3i) -> bool:
	return not _is_crowded(cell)


func _hits(from: Vector3, to: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)

	return not _keep.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
