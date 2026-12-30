extends GutTest
## A masmorra das armaduras vivas (ArmorVaultPlan) montada: o corpo do jogador de verdade anda do
## portão ao trono do chefe por um caminho só, sem pular; a queda da torre não tem volta; todo baú
## se alcança; a grade do corredor do poço só abre por dentro; a lava mata; e nenhuma armadura nasce
## dentro de parede nem de cara para ela. As classes respeitam o pedido do dono (21/12).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOSS: StringName = &"boss_2"
const SPEED: float = 4.0
const GRAVITY: float = 22.0
const STEP_SECONDS: float = 1.0 / 60.0
const ARRIVE: float = 0.3
const STALL_STEPS: int = 90
const HEIGHT_SLACK: float = 0.45
const DROP: float = 3.2
const GATE_FOOT: Vector3 = Vector3(0, 0, -44)
const LOW: float = ArmorVaultPlan.LOW
const MIDDLE: float = ArmorVaultPlan.MIDDLE
const HIGH: float = ArmorVaultPlan.HIGH
const THROUGH_THE_CASTLE: Array[Vector3] = [
	Vector3(0, 0, -30),
	Vector3(-8.6, 0, -26.6),
	Vector3(-14.5, 0, -27.4),
	Vector3(-18.6, 0, -25),
	Vector3(-18.8, 0, -9),
	Vector3(-20, 0, -8),
	Vector3(-20, LOW, -0.6),
	Vector3(-8, LOW, 2.2),
	Vector3(0, LOW, 10),
	Vector3(0, LOW, 30),
]
const UP_TO_THE_CRATER: Array[Vector3] = [
	Vector3(6, LOW, 33),
	Vector3(6, LOW, 42),
	Vector3(0, LOW, 44.4),
	Vector3(0, LOW, 49),
	Vector3(0, MIDDLE, 60),
	Vector3(0, HIGH, 72.4),
	Vector3(0, HIGH, 78),
]
const TO_THE_TOWER: Array[Vector3] = [
	Vector3(10, HIGH, 77.4),
	Vector3(28, HIGH, 76.4),
	Vector3(34, HIGH, 77),
	Vector3(34, HIGH, 104),
	Vector3(35.6, HIGH, 126),
	Vector3(36, HIGH, 135),
	Vector3(31.6, HIGH, 136),
]
const OFF_THE_TOWER: Vector3 = Vector3(28, MIDDLE, 136)
const OVER_THE_BRIDGE: Array[Vector3] = [
	Vector3(14, MIDDLE, 134.6),
	Vector3(0, MIDDLE, 134.6),
	Vector3(0, MIDDLE, 128),
	Vector3(0, MIDDLE, 96),
	Vector3(0, MIDDLE, 90),
]
const DOWN_TO_THE_SHORE: Array[Vector3] = [
	Vector3(-14, MIDDLE, 90),
	Vector3(-14, MIDDLE, 93.4),
	Vector3(-14, LOW, 101),
	Vector3(-14, LOW, 123.6),
]
const TO_THE_THRONE: Array[Vector3] = [
	Vector3(-6, LOW, 123.8),
	Vector3(6, LOW, 123.8),
	Vector3(12, LOW, 126),
	Vector3(17, LOW, 126),
	Vector3(26, 0, 126),
	Vector3(42, 0, 126),
	Vector3(57.2, 0, 126),
	Vector3(63.2, 0, 126),
]
## Cada baú a mais (na ordem de EXTRA_CHESTS): de onde se sai do caminho e os passos até ele.
const TO_EACH_CHEST: Array[Array] = [
	[
		Vector3(0, HIGH, 78),
		Vector3(-5, HIGH, 76),
		Vector3(-9, HIGH, 77.4),
		Vector3(-14.8, HIGH, 78)
	],
	[
		Vector3(2, MIDDLE, 135),
		Vector3(1, MIDDLE, 139.4),
		Vector3(-4, MIDDLE, 139.4),
		Vector3(-7, MIDDLE, 137),
		Vector3(-11.3, MIDDLE, 134.3),
	],
	[
		Vector3(0, MIDDLE, 88),
		Vector3(4, MIDDLE, 84),
		Vector3(8, MIDDLE, 84),
		Vector3(14, MIDDLE, 88)
	],
	[Vector3(6, LOW, 123.8), Vector3(9.6, LOW, 126.6)],
	[Vector3(6, LOW, 123.8), Vector3(14.4, LOW, 126.6)],
]
const OUTSIDE_THE_GRATE: Vector3 = Vector3(40, 0, 134)
const INSIDE_THE_GRATE: Vector3 = Vector3(40, 0, 126)

var _dungeon: Dungeon
var _ground: StaticBody3D = StaticBody3D.new()
var _hero: PlayerController


func before_all() -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))
	var place: WildsPlace = places[places.find_custom(
		func(one: WildsPlace) -> bool: return one.boss_id == BOSS
	)]

	shape.shape = WorldBoundaryShape3D.new()
	_ground.add_child(shape)
	add_child(_ground)
	_dungeon = Dungeon.make(place, ArmorVaultPlan)
	_dungeon.position = Vector3.UP * Dungeon.LIFT
	add_child(_dungeon)


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	await _put(GATE_FOOT)


func after_all() -> void:
	_dungeon.free()
	_ground.free()


func test_one_way_leads_from_the_gate_to_the_throne() -> void:
	assert_eq(_walk(THROUGH_THE_CASTLE + UP_TO_THE_CRATER), "", "castle and stair")
	assert_eq(_walk(TO_THE_TOWER), "", "upper terrace")
	assert_eq(_walk_to(OFF_THE_TOWER + Vector3.UP * Dungeon.LIFT, DROP + 1.0), "", "the drop")
	_fall()
	assert_eq(_walk(OVER_THE_BRIDGE), "", "forge and bridge")
	assert_eq(_walk(DOWN_TO_THE_SHORE), "", "gallery and lower terrace")
	assert_eq(_walk(TO_THE_THRONE), "", "to the boss")


func test_the_drop_has_no_way_back() -> void:
	await _put(OFF_THE_TOWER)

	assert_ne(_walk([Vector3(32, HIGH, 136)] as Array[Vector3]), "", "no climbing back")


func test_every_chest_can_be_reached_and_opened() -> void:
	var chests: Array = _dungeon.get_children().filter(
		func(child: Node) -> bool: return child is DungeonChest and child != _dungeon.chest
	)
	var bag: Inventory = _hero.get_node(^"Inventory")

	assert_eq(chests.size(), TO_EACH_CHEST.size())

	for index in chests.size():
		var steps: Array[Vector3] = []
		var before: int = bag.count_of(&"health_potion")

		steps.assign(TO_EACH_CHEST[index])
		await _put(steps[0])
		assert_eq(_walk(steps), "", "way to chest %d" % index)
		await wait_physics_frames(3)
		assert_true(chests[index].switch.is_in_reach(), "chest %d within reach" % index)
		chests[index].switch.use()
		assert_gt(bag.count_of(&"health_potion"), before)


func test_the_pit_grate_opens_only_from_inside() -> void:
	var grates: Array = _dungeon.get_children().filter(
		func(child: Node) -> bool: return child is DungeonGate and child != _dungeon.gate
	)
	var grate: DungeonGate = grates[0]
	var way_in: Array[Vector3] = [INSIDE_THE_GRATE]

	await _put(OUTSIDE_THE_GRATE)
	assert_ne(_walk(way_in), "", "shut to who comes from the field")
	await wait_physics_frames(3)
	assert_false(grate.lever.is_in_reach(), "and the lever is out of reach")

	await _put(grate.lever.global_position + Vector3(0.0, 0.0, -1.0))
	assert_true(grate.lever.is_in_reach())
	grate.lever.use()
	await wait_seconds(DungeonGate.LEVER_SWING + DungeonGate.RISE_SECONDS + 0.3)

	await _put(OUTSIDE_THE_GRATE)
	assert_eq(_walk(way_in), "", "the short way is open now")
	Destruction.restore_world(get_tree())


func test_lava_kills_who_falls_in() -> void:
	var combat: PlayerCombat = _hero.get_node(^"PlayerCombat")

	await _put(Vector3(8, 0, 112))
	await wait_seconds(DungeonLava.TICK_SECONDS * 4.0 + 0.4)

	assert_true(combat.vitals.is_dead())


func test_the_throne_faces_the_arena_door() -> void:
	var throne: Array = ArmorVaultPlan.WALLS.back()
	var facing: Vector3 = Basis(Vector3.UP, deg_to_rad(throne[2])) * Vector3.BACK

	assert_eq(throne[0], "throne")
	assert_gt(facing.dot((ArmorVaultPlan.FOG_DOOR_SPOT - throne[1]).normalized()), 0.95)


func test_every_room_has_a_floor_under_every_square() -> void:
	var holes: Array = []

	for room: Dictionary in ArmorVaultPlan.ROOMS.filter(_has_floor):
		holes.append_array(DungeonRooms.cells_of(room).filter(_is_hole))

	assert_eq(holes, [])


## Medida à altura do peito: livre a meio corpo em volta e, para a frente, dois passos sem parede.
func test_no_armor_stands_in_a_wall_or_faces_one() -> void:
	var stuck: Array = _armors().filter(
		func(armor: Dictionary) -> bool:
			var chest: Vector3 = armor["foot"] + Vector3.UP * 1.1
			var ahead: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(armor["facing"]))

			return _is_blocked(chest) or _hits(chest, chest + ahead * 2.0)
	)

	assert_eq(stuck, [])


func test_the_statues_stand_clear_too() -> void:
	var bodies: Array[Node] = _dungeon.find_children("StatueBody*", "StaticBody3D", true, false)
	var own: Array[RID] = []

	own.assign(bodies.map(func(body: StaticBody3D) -> RID: return body.get_rid()))

	var stuck: Array = ArmorVaultPlan.STATUES.filter(
		func(statue: Array) -> bool:
			return _is_blocked(statue[0] + Vector3.UP * (Dungeon.LIFT + 1.1), own)
	)

	assert_eq(stuck, [])


func test_a_statue_is_solid_to_who_walks_and_to_the_camera() -> void:
	for statue: Array in ArmorVaultPlan.STATUES:
		assert_true(_is_blocked(statue[0] + Vector3.UP * (Dungeon.LIFT + 1.1)), str(statue))


func test_the_armors_are_posted_as_the_owner_asked() -> void:
	var pens: Array[CreaturePen] = _dungeon.guard_pens()
	var roles: Array = _armors().map(func(armor: Dictionary) -> String: return armor["role"])

	assert_eq(roles.size(), 26)
	assert_eq(roles.count(ArmorVaultDwellers.WARRIOR), 13)
	assert_eq(roles.count(ArmorVaultDwellers.ASSASSIN), 5)
	assert_eq(roles.count(ArmorVaultDwellers.ARCHER), 4)
	assert_eq(roles.count(ArmorVaultDwellers.MAGE), 4)

	for pen in pens:
		assert_lte(pen.spots.size(), 4, "never more than four awake together")
		assert_lte(Array(pen.roles).count(ArmorVaultDwellers.MAGE), 1, "one mage at most")
		assert_eq(pen.spots.size(), pen.facings.size())
		assert_eq(pen.spots.size(), pen.roles.size())
		assert_true(
			Array(pen.spots).all(func(spot: Vector2) -> bool: return pen.area.has_point(spot)),
			"each one is born inside its post"
		)


func test_each_new_class_is_met_alone_first() -> void:
	var met: Array = []

	for post: Dictionary in ArmorVaultDwellers.GUARDS:
		var is_alone: bool = post["roles"].size() == 1
		var strangers: Array = post["roles"].filter(
			func(role: String) -> bool:
				return role != ArmorVaultDwellers.WARRIOR and role not in met
		)

		assert_true(strangers.is_empty() or is_alone, "%s" % [strangers])
		met.append_array(strangers)

	assert_eq(met.size(), 3)


func _has_floor(room: Dictionary) -> bool:
	return room.has("floor")


func _is_hole(cell: Vector3i) -> bool:
	var foot: Vector3 = Vector3(
		ArmorVaultPlan.CRATER.x + cell.x * DungeonRooms.TILE + 1.2,
		cell.y * DungeonRooms.LEVEL,
		ArmorVaultPlan.CRATER.y + cell.z * DungeonRooms.TILE + 1.2
	)

	return not _hits(foot + Vector3.UP * 1.0, foot + Vector3.DOWN * 0.3)


## Cada armadura: pé, giro e classe.
func _armors() -> Array:
	var found: Array = []

	for post: Dictionary in ArmorVaultDwellers.GUARDS:
		found.append_array(range(post["spots"].size()).map(_armor_of.bind(post)))

	return found


func _armor_of(index: int, post: Dictionary) -> Dictionary:
	var spot: Vector2 = post["spots"][index]

	return {
		"foot": Vector3(spot.x, post["floor"] + Dungeon.LIFT, spot.y),
		"facing": post["facings"][index],
		"role": post["roles"][index],
	}


func _is_blocked(chest: Vector3, ignored: Array[RID] = []) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var ball: SphereShape3D = SphereShape3D.new()

	ball.radius = CreatureStats.BODY_BY_SPECIES[Creature.Species.LIVING_ARMOR].x
	query.shape = ball
	query.transform.origin = chest
	query.collision_mask = 1
	query.exclude = ignored

	return not _dungeon.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _hits(from: Vector3, to: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)

	return not _dungeon.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _put(foot: Vector3) -> void:
	_hero.velocity = Vector3.ZERO
	_hero.global_position = foot + Vector3.UP * (Dungeon.LIFT + 0.2)
	await wait_physics_frames(3)


func _fall() -> void:
	for tick in 90:
		_step(Vector3.ZERO)


## Anda de ponto em ponto; devolve "" se chegou a todos ou onde parou.
func _walk(route: Array[Vector3]) -> String:
	for target in route:
		var failure: String = _walk_to(target + Vector3.UP * Dungeon.LIFT)

		if not failure.is_empty():
			return failure

	return ""


func _walk_to(target: Vector3, slack: float = HEIGHT_SLACK) -> String:
	var best: float = INF
	var stalled: int = 0

	while stalled < STALL_STEPS:
		var away: Vector3 = (target - _hero.global_position) * Vector3(1.0, 0.0, 1.0)

		if away.length() < ARRIVE:
			var error: float = _hero.global_position.y - target.y

			return "" if absf(error) < slack else "%s: height off by %.2f" % [target, error]

		stalled = 0 if away.length() < best - 0.02 else stalled + 1
		best = minf(best, away.length())
		_step(away.normalized())

	return "stuck at %s on the way to %s" % [_hero.global_position, target]


func _step(direction: Vector3) -> void:
	var fall: float = 0.0 if _hero.is_on_floor() else _hero.velocity.y - GRAVITY * STEP_SECONDS

	_hero.climb_step(direction * SPEED * STEP_SECONDS)
	_hero.velocity = direction * SPEED + Vector3.UP * fall
	_hero.move_and_slide()
