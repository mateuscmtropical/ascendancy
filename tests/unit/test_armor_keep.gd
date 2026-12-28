extends GutTest
## A masmorra das armaduras vivas (armor_keep.json, o mapa do dono) montada inteira: o corpo do
## jogador de verdade anda do portão ao trono e até cada cômodo sem pular; nenhuma divisa fechada e
## nenhum piso deixa passar para fora; baús e armaduras nascem em lugar livre; e o trono olha para a
## porta. A planta em si é do test_keep_plan.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## Os cômodos a que só o elevador ou uma queda leva: o primeiro de cada ilha, na ordem da planta.
const PARTED: Array = [
	"Lift foot",
	"Lift ring",
	"Tower top",
	"Lift ledge",
	"Drop tower",
	"Drop tower foot",
	"Viaduct foot",
]
const SPEED: float = 6.0
const GRAVITY: float = 22.0
const STEP_SECONDS: float = 1.0 / 60.0
const ARRIVE: float = 0.4
const STALL_STEPS: int = 90
const HEIGHT_SLACK: float = 0.6
const CHEST_HEIGHT: float = 1.2
const OPEN_RUN: float = 18.0
## Nos pátios de luta grande e no salão do elevador a reta pode ser um pouco mais longa.
const WIDE_RUN: float = 28.0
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
	_keep = DungeonKeep.make()
	add_child(_keep)
	_walk = KeepWalk.new(_keep.plan)
	await wait_physics_frames(2)
	_walk.is_clear = _is_way_clear


func after_all() -> void:
	_keep.free()
	_ground.free()


## O caminho principal, com toda grade ainda fechada, num fôlego só.
func test_the_hero_walks_from_the_gate_to_the_throne_with_every_gate_shut() -> void:
	var hero: PlayerController = await _hero_at(_start())
	var arena: Dictionary = _keep.plan.room_named("Arena")
	var route: Array[Vector3i] = _walk.way(_start(), _goal_in(arena, _start()))

	assert_gt(route.size(), 100, "a long way")
	assert_eq(_follow(hero, route), "")
	assert_lt(hero.global_position.y, 0.5, "down on the floor of the arena")


## Os muros do cofre furavam o viaduto por cima deles e prendiam o herói (robô, 27/12).
func test_nothing_from_below_pokes_through_the_floor_of_the_way() -> void:
	var arena: Dictionary = _keep.plan.room_named("Arena")
	var route: Array[Vector3i] = _walk.way(_start(), _goal_in(arena, _start()))
	var lumps: Array = []

	for index in route.size() - 1:
		if not (_is_on_stairs(route[index]) or _is_on_stairs(route[index + 1])):
			lumps.append_array(_lumps_between(_walk.foot_of(route[index]), route[index + 1]))

	assert_eq(lumps, [])


func _lumps_between(from: Vector3, next: Vector3i) -> Array:
	var spots: Array = range(8).map(
		func(step: int) -> Vector3: return from.lerp(_walk.foot_of(next), step / 8.0)
	)

	return spots.filter(_is_lumpy)


func _is_lumpy(spot: Vector3) -> bool:
	return _hits(spot + Vector3.UP * 0.6, spot + Vector3.UP * 0.08)


## Depois de puxadas as alavancas: todo cômodo a pé, e só o elevador e as quedas pedem outro jeito.
func test_every_room_is_walked_and_only_the_lift_and_the_drops_part_them() -> void:
	var hero: PlayerController = await _hero_at(_start())
	var failures: Array = []
	var parted: Array = []
	var at: Vector3i = _start()

	_open_every_gate()
	await wait_physics_frames(2)

	for room in _keep.plan.rooms.filter(_is_entered):
		var goal: Vector3i = _goal_in(room, at)
		var route: Array[Vector3i] = _walk.way(at, goal)
		var failure: String = "" if route.is_empty() else _follow(hero, route)

		if route.is_empty() and goal != at:
			parted.append(room["name"])

		if not failure.is_empty():
			failures.append("%s: %s" % [room["name"], failure])

		hero.global_position = _walk.foot_of(goal) + Vector3.UP * 0.05
		at = goal

	_shut_every_gate()
	assert_true(failures.is_empty(), "\n".join(failures))
	assert_eq(parted, PARTED, "nothing else is cut off")


func test_the_lift_carries_the_hero_to_every_stop() -> void:
	var lift: DungeonLift = _keep.lift
	var hero: PlayerController = await _hero_at(_start())
	var stops: Array = _keep.plan.data["lift"]["stops"]

	hero.global_position = lift.global_position + Vector3(2.0, lift.height() + 0.1, 2.0)
	Engine.time_scale = 4.0

	for index in stops.size() * 2 - 2:
		lift.ride_lever.use()
		assert_true(lift.is_moving())
		assert_true(lift.call_levers[0].is_used, "no lever answers on the way")
		await _ride(hero, lift)
		assert_almost_eq(
			hero.global_position.y, lift.stops[lift.at_stop], 0.25, stops[lift.at_stop]
		)

	assert_eq(lift.at_stop, 1, "up to the top, down to the foot and back")
	lift.call_levers[4].use()
	await _ride(hero, lift)
	assert_eq(lift.at_stop, 4, "called from the top")
	Engine.time_scale = 1.0
	lift.restore()
	await wait_physics_frames(3)
	assert_almost_eq(lift.height(), lift.stops[1], 0.01)


## Alavanca puxada de fora e o herói entra no poço: o estrado não o esmaga nem o enterra.
func test_the_lift_stops_over_a_hero_at_the_foot_of_the_shaft() -> void:
	var lift: DungeonLift = _keep.lift
	var hero: PlayerController = await _hero_at(_start())

	lift.restore()
	hero.global_position = lift.global_position + Vector3(1.0, lift.stops[0] + 0.05, 1.0)
	lift.go_to(0)
	await _ride(hero, lift)
	assert_eq(lift.at_stop, 1, "back where it came from")
	assert_almost_eq(lift.height(), lift.stops[1], 0.01)
	assert_almost_eq(hero.global_position.y, lift.stops[0], 0.2, "still on his feet below")

	hero.global_position = _walk.foot_of(_start())
	await wait_physics_frames(2)
	lift.go_to(0)
	await _ride(hero, lift)
	assert_eq(lift.at_stop, 0, "and with nobody there it comes down")
	lift.restore()


func _ride(hero: PlayerController, lift: DungeonLift) -> void:
	while lift.is_moving():
		await get_tree().physics_frame
		_step(hero, Vector3.ZERO)

	for tick in 20:
		_step(hero, Vector3.ZERO)


## À altura do peito, do meio do quadrado para fora: divisa fechada sempre para o corpo.
func test_no_shut_edge_lets_the_hero_out() -> void:
	var leaks: Array = []

	for cell: Vector3i in _firm_squares():
		leaks.append_array(_leaks(cell))

	assert_true(leaks.is_empty(), str(leaks))


## Pedido do dono: nenhum pátio vazio. Reta livre máxima, em metros, do meio de cada quadrado.
func test_no_yard_has_a_long_empty_run() -> void:
	for called: String in ["Long yard", "Muster square", "Hollow yard", "Lift hall"]:
		var run: float = OPEN_RUN if called == "Long yard" else WIDE_RUN
		var long: Array = _keep.plan.room_named(called)["cells"].filter(_is_standable).map(
			func(cell: Vector3i) -> Array:
				return [cell, KeepPlan.SIDES.filter(_is_empty_run.bind(cell, run))]
		)

		long = long.filter(func(found: Array) -> bool: return not found[1].is_empty())
		assert_true(long.is_empty(), "%s: %s" % [called, long])


func _is_empty_run(side: Vector2i, cell: Vector3i, run: float) -> bool:
	var from: Vector3 = KeepPlan.spot_of(cell) + Vector3.UP * 0.6
	var away: Vector2i = side * roundi(run / KeepPlan.TILE)

	# A reta que sai pela porta não conta: ali se quer ver longe.
	if _keep.plan.room_at(KeepPlan.beside(cell, away)) != _keep.plan.room_at(cell):
		return false

	return not _hits(from, from + Vector3(side.x, 0, side.y) * run)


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
	# Os 20 da planta e o do túmulo que nunca foi usado (OathVow).
	assert_eq(_keep.chests.size(), 21)


## Os 20 davam a mesma coisa (revisão de 22/12).
func test_the_chests_hold_different_things_and_the_deep_ones_better() -> void:
	var loots: Dictionary = {}
	var worth: Dictionary[String, int] = {}

	for index in _keep.plan.data["chests"].size():
		var chest: DungeonChest = _keep.chests[index]

		loots[str(chest.loot, chest.coins)] = true
		assert_false(chest.loot.is_empty())
		worth[_keep.plan.data["chests"][index][0]] = _worth(chest)

	assert_eq(loots.size(), 20)
	assert_gt(worth["Hidden tower"], worth["Gate wall"] * 5)
	assert_gt(worth["Champion hall"], worth["Muster square"])


## O preço de tudo o que o baú dá; o item tem de existir.
func _worth(chest: DungeonChest) -> int:
	var total: int = chest.coins

	for item in chest.loot:
		var info: Dictionary = GearRoll.info_of(item)

		assert_false(info.is_empty(), item)
		total += int(info["value"]) * chest.loot[item]

	return total


## A estátua era menor que a viva, e as armas dela flutuavam de longe (revisão de 22/12).
func test_a_statue_is_as_tall_as_the_living_and_fades_whole() -> void:
	var statues: Array = _keep.find_children("*", "LivingArmorModel", true, false)
	var living: Creature = Creature.new()
	var model: LivingArmorModel

	living.species = Creature.Species.LIVING_ARMOR
	add_child_autofree(living)
	model = living.find_children("*", "LivingArmorModel", true, false)[0]
	statues = statues.filter(func(one: LivingArmorModel) -> bool: return one.is_statue)
	assert_gt(statues.size(), 40)

	var sizes: Array = statues.map(
		func(one: LivingArmorModel) -> float: return one.global_basis.get_scale().y
	)

	assert_almost_eq(sizes.min(), model.global_basis.get_scale().y, 0.12)

	for statue: LivingArmorModel in statues:
		var endless: Array = statue.find_children("*", "GeometryInstance3D", true, false).filter(
			func(shown: GeometryInstance3D) -> bool: return shown.visibility_range_end <= 0.0
		)

		assert_eq(endless, [])


func test_floors_trifles_and_lights_are_not_drawn_from_afar() -> void:
	for light: Light3D in _keep.find_children("*", "Light3D", true, false):
		assert_true(light.distance_fade_enabled, str(light.get_path()))

	for region: Node3D in _keep.regions.values():
		var floors: Node = region.get_node_or_null(^"KeepFloorA")

		if floors != null:
			assert_gt((floors as GeometryInstance3D).visibility_range_end, 0.0)


func test_the_throne_faces_the_arena_door() -> void:
	var throne: Node3D = _keep.regions["H"].get_node(^"Throne")
	var door: Vector3 = _walk.foot_of(_walk.inside(_keep.plan.room_named("Short hall")))
	var arena: Vector3 = _walk.foot_of(_walk.inside(_keep.plan.room_named("Arena")))

	assert_gt(throne.basis.z.normalized().dot((door - throne.position).normalized()), 0.95)
	assert_lt(arena.y, 0.1, "the arena is on the ground")


## Na foto as tochas perto da câmera ficavam só na brasa: a labareda do FireLook some a 6 m dela.
func test_the_flames_stay_lit_beside_the_hero() -> void:
	var flames: DungeonFlames = _keep.regions["A"].get_node(^"Flames")
	var look: ShaderMaterial = flames.multimesh.mesh.surface_get_material(0)
	var usual: ShaderMaterial = FireLook.for_cell_size(1.0).flame_mesh.material

	assert_lte(look.get_shader_parameter(&"near_fade_to"), 1.0)
	assert_gt(
		usual.get_shader_parameter(&"near_fade_to"), 1.0, "the fire of the spells still fades"
	)


func _start() -> Vector3i:
	return KeepPlan.to_cell(_keep.plan.data["start"], _keep.plan.room_named("Gate wall")["level"])


func _hero_at(cell: Vector3i) -> PlayerController:
	var hero: PlayerController = PLAYER_SCENE.instantiate()

	add_child_autofree(hero)
	hero.set_physics_process(false)
	hero.global_position = _walk.foot_of(cell) + Vector3.UP * 0.2
	await wait_physics_frames(2)

	return hero


func _is_entered(room: Dictionary) -> bool:
	return not room.has("sealed") and not KeepPlan.is_lift(room)


func _open_every_gate() -> void:
	_keep.gates.map(func(gate: DungeonGate) -> void: gate._bars.position.y = DungeonKeep.GATE_RISE)
	_keep.plan.gates.keys().map(func(edge: Vector3i) -> void: _walk.unlocked[edge] = true)


func _shut_every_gate() -> void:
	_keep.gates.map(func(gate: DungeonGate) -> void: gate.restore())
	_walk.unlocked.clear()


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
		func(level: int) -> bool:
			var here: Vector3i = Vector3i(cell.x, level, cell.z)

			# A beira de uma queda também é aberta, sem cômodo do outro lado.
			return (
				_walk._is_open(side, here)
				or _keep.plan.open_edges.has(KeepPlan.edge_of(here, side))
			)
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
