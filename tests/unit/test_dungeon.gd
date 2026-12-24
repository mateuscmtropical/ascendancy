extends GutTest
## O castelo em ruínas do chefe boss_2, montado: o corpo do jogador de verdade anda do portão à
## arena pelos dois caminhos, a grade do atalho só abre por dentro, e ninguém cai do mundo. O trono
## olha para a porta do salão, e o "Restore world" fecha o baú cheio de novo.

const ARMORY_PIECES: Array[String] = [
	"anvil", "forge_hearth", "ore_pile", "niche_wall", "bridge_span", "bridge_pier"
]
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOSS: StringName = &"boss_2"
const SPEED: float = 4.0
const GRAVITY: float = 22.0
const STEP_SECONDS: float = 1.0 / 60.0
const ARRIVE: float = 0.3
const STALL_STEPS: int = 90
const HEIGHT_SLACK: float = 0.45
const GATE_FOOT: Vector3 = Vector3(0, 0, -44)
const INTO_THE_ARENA: Array[Vector3] = [Vector3(0, 3.2, 10), Vector3(0, 3.2, 30)]
## Caminho A: capela e a escada do fundo dela.
const CHAPEL_PATH: Array[Vector3] = [
	Vector3(0, 0, -30),
	Vector3(-8.6, 0, -26.6),
	Vector3(-14.5, 0, -27.4),
	Vector3(-18.6, 0, -25),
	Vector3(-18.8, 0, -9),
	Vector3(-20, 0, -8),
	Vector3(-20, 3.2, -0.6),
	Vector3(-8, 3.2, 2.2),
]
## Caminho B: escadas do leste, muralha e ponte.
const WALL_PATH: Array[Vector3] = [
	Vector3(0, 0, -31),
	Vector3(20, 0, -31.2),
	Vector3(23.6, 0, -29),
	Vector3(23.6, 3.2, -21.6),
	Vector3(23.6, 6.4, -14.4),
	Vector3(25.8, 6.4, -13.6),
	Vector3(26, 6.4, -10),
	Vector3(26, 6.4, -4),
]
const DOWN_TO_THE_WARD: Array[Vector3] = [
	Vector3(23.6, 6.4, -0.9),
	Vector3(23.6, 3.2, 6.2),
	Vector3(20, 3.2, 7.4),
	Vector3(0, 3.2, 7.4),
]
const TO_THE_CHEST: Array[Vector3] = [Vector3(26, 6.4, 6), Vector3(26, 6.4, 12.4)]
const BY_THE_CHEST: Vector3 = Vector3(26, 6.4, 12.4)
## O que é pátio de cima e salão: ali o chão nunca fica abaixo dele.
const RAISED: Array[Rect2] = [Rect2(-24, -1, 48, 13), Rect2(-15, 12, 30, 33)]
const UP_THE_GREAT_STAIR: Array[Vector3] = [
	Vector3(0, 0, -30), Vector3(0, 0, -8), Vector3(0, 3.2, 2)
]

var _dungeon: Dungeon
var _ground: StaticBody3D = StaticBody3D.new()
var _hero: PlayerController


func before_all() -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()

	shape.shape = WorldBoundaryShape3D.new()
	_ground.add_child(shape)
	add_child(_ground)
	_dungeon = Dungeon.make(_place(), CastleRuinsPlan)
	_dungeon.position = Vector3.UP * Dungeon.LIFT
	add_child(_dungeon)


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.global_position = GATE_FOOT + Vector3.UP * 0.2
	await wait_physics_frames(2)


func after_all() -> void:
	_dungeon.free()
	_ground.free()


func test_the_chapel_path_reaches_the_arena() -> void:
	assert_eq(_walk(CHAPEL_PATH + INTO_THE_ARENA), "")


func test_the_wall_walk_path_reaches_the_arena() -> void:
	assert_eq(_walk(WALL_PATH + DOWN_TO_THE_WARD + INTO_THE_ARENA), "")


func test_the_chest_waits_off_the_path_and_opens_once() -> void:
	watch_signals(_dungeon.chest)

	assert_eq(_walk(WALL_PATH + TO_THE_CHEST), "")
	await wait_physics_frames(3)
	assert_true(_dungeon.chest.switch.is_in_reach(), "the hero reaches the chest")

	_dungeon.chest.switch.use()
	_dungeon.chest.switch.use()

	assert_signal_emit_count(_dungeon.chest, "opened", 1)
	assert_gt((_hero.get_node(^"Inventory") as Inventory).count_of(&"health_potion"), 0)


## Pedido do dono (P42): o "Restore world" volta o baú fechado e cheio; o já pego fica na bolsa.
func test_restoring_the_world_closes_the_chest_full_again() -> void:
	var bag: Inventory = _hero.get_node(^"Inventory")
	var first: int

	Destruction.restore_world(get_tree())
	_hero.global_position = BY_THE_CHEST + Vector3.UP * (Dungeon.LIFT + 0.2)
	await wait_physics_frames(3)
	_dungeon.chest.switch.use()
	first = bag.count_of(&"health_potion")
	assert_true(_dungeon.chest.is_open())

	Destruction.restore_world(get_tree())

	assert_false(_dungeon.chest.is_open(), "closed again")
	assert_almost_eq(_lid_of(_dungeon.chest).rotation_degrees.x, 0.0, 0.01, "the lid is down")
	assert_true(_dungeon.chest.switch.is_in_reach(), "and it can be opened again")
	assert_eq(bag.count_of(&"health_potion"), first, "what the hero took stays in the bag")

	_dungeon.chest.switch.use()
	assert_gt(bag.count_of(&"health_potion"), first, "full again")

	Destruction.restore_world(get_tree())


## O trono estava de costas para a porta (relatório do dono, 21/12): a peça olha para +Z dela.
func test_the_throne_faces_the_hall_door() -> void:
	var throne: Array = CastleRuinsPlan.pieces()[CastleRuinsPlan.pieces().find_custom(
		func(piece: Array) -> bool: return piece[0] == "throne"
	)]
	var facing: Vector3 = Basis(Vector3.UP, deg_to_rad(throne[2])) * Vector3.BACK
	var to_door: Vector3 = (CastleRuinsPlan.FOG_DOOR_SPOT - throne[1]).normalized()

	assert_gt(facing.dot(to_door), 0.95)


func test_the_shortcut_opens_only_from_inside() -> void:
	var lever: Vector3 = _dungeon.gate.lever.global_position

	assert_ne(_walk(UP_THE_GREAT_STAIR), "", "the portcullis stops who comes from the gate")
	await wait_physics_frames(3)
	assert_false(_dungeon.gate.lever.is_in_reach(), "the lever is out of reach from outside")

	_hero.global_position = lever + Vector3(0.0, 0.3, 1.0)
	await wait_physics_frames(3)
	assert_true(_dungeon.gate.lever.is_in_reach(), "and within reach from the upper ward")

	_dungeon.gate.lever.use()
	await wait_seconds(DungeonGate.LEVER_SWING + DungeonGate.RISE_SECONDS + 0.3)
	assert_almost_eq(_dungeon.gate.lift(), CastleRuinsPlan.GATE_RISE, 0.05)

	_hero.global_position = GATE_FOOT + Vector3.UP * 0.2
	assert_eq(_walk(UP_THE_GREAT_STAIR + INTO_THE_ARENA), "", "the short way is open now")

	# "Restore world" fecha a grade e rearma a alavanca (achado da revisão, 21/12).
	Destruction.restore_world(get_tree())
	assert_false(_dungeon.gate.is_open())
	await wait_physics_frames(3)
	assert_almost_eq(_dungeon.gate.lift(), 0.0, 0.01, "the bars are down")
	_hero.global_position = GATE_FOOT + Vector3.UP * 0.2
	assert_ne(_walk(UP_THE_GREAT_STAIR), "", "closed again")

	_hero.global_position = lever + Vector3(0.0, 0.3, 1.0)
	await wait_physics_frames(3)
	assert_true(_dungeon.gate.lever.is_in_reach(), "and the lever can be pulled again")


func test_the_arena_tells_when_the_hero_comes_in() -> void:
	watch_signals(_dungeon)
	assert_eq(_dungeon.boss_id, BOSS)
	assert_almost_eq(
		_dungeon.arena_center(),
		CastleRuinsPlan.ARENA_CENTER + Vector3.UP * Dungeon.LIFT,
		Vector3.ONE * 0.01
	)

	assert_eq(
		(_dungeon.get_node(^"ArenaCenter") as Marker3D).global_position, _dungeon.arena_center()
	)
	assert_lt((_dungeon.get_node(^"ArenaFogDoor") as Marker3D).position.z, 17.0)

	_hero.global_position = _dungeon.arena_center() + Vector3.UP * 0.2
	await wait_physics_frames(3)
	assert_signal_emitted(_dungeon, "arena_entered")


func test_the_boss_waits_on_the_arena_floor_and_wakes_to_the_hero() -> void:
	var usual_ledger: String = BossLedger.path
	var fight: BossFight

	BossLedger.path = "user://test_dungeon_progress.cfg"
	DirAccess.remove_absolute(BossLedger.path)
	fight = _dungeon.station_boss(_hero)
	await wait_physics_frames(3)

	assert_almost_eq(fight.boss.global_position, _dungeon.arena_center(), Vector3.ONE * 0.1)
	assert_false(fight.is_fighting(), "he waits while the hero is at the gate")

	_hero.global_position = _dungeon.arena_center() + Vector3(0.0, 0.2, -8.0)
	await wait_physics_frames(3)
	assert_true(fight.is_fighting())

	fight.free()
	BossLedger.path = usual_ledger


# O caminho do mundo (castelo, DungeonCatalog) paga como a arena: o dono venceu ali em 21/12.
func test_the_knight_beaten_in_the_castle_pays_into_the_bag() -> void:
	var usual_ledger: String = BossLedger.path
	var bag: Inventory = _hero.get_node(^"Inventory")
	var fight: BossFight

	BossLedger.path = "user://test_dungeon_progress.cfg"
	DirAccess.remove_absolute(BossLedger.path)
	fight = _dungeon.station_boss(_hero)
	_hero.global_position = _dungeon.arena_center() + Vector3(0.0, 0.2, -8.0)
	await wait_physics_frames(3)

	for blow in 60:
		fight.boss.vitals.take_damage(99999.0)

		if fight.boss.state() == Boss.State.VOW:
			BossVow.finish(fight.boss)

	for item in BossCatalog.rewards_of(&"boss_2"):
		assert_eq(bag.count_of(item), 1, item)

	fight.free()
	DirAccess.remove_absolute(BossLedger.path)
	BossLedger.path = usual_ledger


func test_there_is_a_floor_under_every_step() -> void:
	var space: PhysicsDirectSpaceState3D = _dungeon.get_world_3d().direct_space_state
	var outline: Rect2 = CastleRuinsPlan.OUTLINE
	var holes: Array = range(int(outline.size.x * outline.size.y)).filter(
		func(index: int) -> bool:
			var x: float = outline.position.x + index % int(outline.size.x) + 0.5
			@warning_ignore("integer_division")
			var z: float = outline.position.y + index / int(outline.size.x) + 0.5
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				Vector3(x, 60.0, z), Vector3(x, -5.0, z), 1
			)
			var hit: Dictionary = space.intersect_ray(ray)

			var is_raised: bool = RAISED.any(
				func(rect: Rect2) -> bool: return rect.has_point(Vector2(x, z))
			)
			var lowest: float = (CastleRuinsPlan.UPPER if is_raised else 0.0) - 0.05

			return hit.is_empty() or hit["position"].y < lowest
	)

	assert_eq(holes, [])


func test_the_guards_stand_on_the_castle_floors() -> void:
	var pens: Array[CreaturePen] = _dungeon.guard_pens()
	var strays: Array = pens.filter(
		func(pen: CreaturePen) -> bool:
			return Array(pen.spots).any(
				func(spot: Vector2) -> bool: return not pen.area.has_point(spot)
			)
	)

	assert_gt(pens.size(), 2)
	assert_eq(strays, [], "every guard is born inside his post")


func test_every_surface_of_the_kit_has_a_game_material() -> void:
	var scene: Node = autofree((load(CastleRuinsPlan.KIT) as PackedScene).instantiate())
	var slots: Array = scene.find_children("*", "MeshInstance3D", true, false).map(
		func(piece: MeshInstance3D) -> Array:
			return range(piece.mesh.get_surface_count()).map(
				func(surface: int) -> bool:
					var look: Material = piece.mesh.surface_get_material(surface)

					return look is ShaderMaterial or look.albedo_color != Color.MAGENTA
			)
	)

	assert_gt(slots.size(), 40)
	assert_false(slots.any(func(known: Array) -> bool: return false in known))


func _lid_of(chest: DungeonChest) -> MeshInstance3D:
	return chest.get_child(1) as MeshInstance3D


## Anda de ponto em ponto; devolve "" se chegou a todos ou onde parou.
func _walk(route: Array[Vector3]) -> String:
	for target in route:
		var failure: String = _walk_to(target + Vector3.UP * Dungeon.LIFT)

		if not failure.is_empty():
			return failure

	return ""


func _walk_to(target: Vector3) -> String:
	var best: float = INF
	var stalled: int = 0

	while stalled < STALL_STEPS:
		var away: Vector3 = (target - _hero.global_position) * Vector3(1.0, 0.0, 1.0)

		if away.length() < ARRIVE:
			var error: float = _hero.global_position.y - target.y

			return "" if absf(error) < HEIGHT_SLACK else "%s: height off by %.2f" % [target, error]

		stalled = 0 if away.length() < best - 0.02 else stalled + 1
		best = minf(best, away.length())
		_step(away.normalized())

	return "stuck at %s on the way to %s" % [_hero.global_position, target]


func _step(direction: Vector3) -> void:
	var fall: float = 0.0 if _hero.is_on_floor() else _hero.velocity.y - GRAVITY * STEP_SECONDS

	_hero.climb_step(direction * SPEED * STEP_SECONDS)
	_hero.velocity = direction * SPEED + Vector3.UP * fall
	_hero.move_and_slide()


func _place() -> WildsPlace:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))

	return places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == BOSS)]


func test_the_armory_kit_brings_every_new_piece_with_its_collision() -> void:
	var kit: DungeonKit = DungeonKit.of("res://art/dungeons/armory_kit.glb")

	for piece: String in ARMORY_PIECES:
		assert_true(kit.has_piece(piece), piece)
		assert_gt(kit.shapes_of(piece).size() if kit.has_piece(piece) else 0, 0, piece)
