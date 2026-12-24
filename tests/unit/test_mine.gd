extends GutTest
## A mina dos goblins (mini_south) montada: o corpo do jogador anda do terreiro ao salão da lasca, o
## atalho só abre por dentro, os baús são alcançáveis, bicho e chefe ficam no chão da caverna, e as
## armas do lugar (barril e pilha de pedra) ferem quem devem.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOSS: StringName = &"mini_south"
const LEDGER: String = "user://test_mine_progress.cfg"
const SPEED: float = 4.0
const GRAVITY: float = 22.0
const STEP_SECONDS: float = 1.0 / 60.0
const ARRIVE: float = 0.5
const STALL_STEPS: int = 90
const FALL_SECONDS: float = 1.6
## (x, z) na planta.
const TO_THE_HALL: Array[Vector2] = [
	Vector2(1.6, -6),
	Vector2(1.6, 2),
	Vector2(1.4, 10),
	Vector2(-1, 20),
	Vector2(-3, 28),
	Vector2(1, 35)
]
const DOWN_THE_RAMP: Array[Vector2] = [
	Vector2(8, 39.6),
	Vector2(13, 42),
	Vector2(17, 50),
	Vector2(15.4, 57),
	Vector2(15.4, 61),
	Vector2(19, 68.5),
	Vector2(20.6, 77),
	Vector2(16.6, 86.4),
	Vector2(9, 91),
	Vector2(0, 93),
]
const TO_THE_ARENA: Array[Vector2] = [Vector2(0, 100), Vector2(0, 108), Vector2(0, 116)]
const TO_THE_BALCONY: Array[Vector2] = [Vector2(-5.6, 39), Vector2(-7.6, 44), Vector2(-7.4, 57)]
const TO_THE_SIDE_CHEST: Array[Vector2] = [
	Vector2(20.6, 76.6), Vector2(29, 79.4), Vector2(36, 82), Vector2(39.8, 84.6)
]
const BACK_UP: Array[Vector2] = [
	Vector2(-14, 80),
	Vector2(-23, 77.6),
	Vector2(-29.6, 73.2),
	Vector2(-34, 62),
	Vector2(-32, 49),
	Vector2(-24, 40.6)
]

var _mine: CaveDungeon
var _hero: PlayerController


func before_all() -> void:
	_mine = Dungeon.make(_place()) as CaveDungeon
	_mine.position = Vector3.ZERO
	add_child(_mine)


func before_each() -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_put(Vector2(0, 4))
	await wait_physics_frames(2)


func after_all() -> void:
	_mine.free()


func test_the_way_goes_from_the_mouth_to_the_hall_of_the_sliver() -> void:
	assert_eq(_walk(TO_THE_HALL.slice(1) + DOWN_THE_RAMP + TO_THE_ARENA), "")


func test_the_balcony_and_the_side_dig_can_be_reached() -> void:
	_put(Vector2(-3, 30))
	assert_eq(_walk(TO_THE_BALCONY), "")
	_put(DOWN_THE_RAMP[6])
	assert_eq(_walk(TO_THE_SIDE_CHEST), "")


func test_the_gallery_comes_back_to_the_weigh_hall_only_from_inside() -> void:
	var gate: DungeonGate = _mine.gate

	_put(Vector2(-10, 37))
	assert_ne(_walk([Vector2(-20, 38.6)]), "", "the bars stop who comes from the hall")
	_put(Vector2(0, 88))
	assert_eq(_walk(BACK_UP), "")
	_hero.global_position = gate.lever.global_position + Vector3(0.6, 0.3, 0.3)
	await wait_physics_frames(3)
	assert_true(gate.lever.is_in_reach(), "the lever is on the inside")
	gate.lever.use()
	await wait_seconds(DungeonGate.LEVER_SWING + DungeonGate.RISE_SECONDS + 0.3)
	_put(Vector2(-22, 39.4))
	assert_eq(_walk([Vector2(-18, 37.4), Vector2(-10, 37)]), "", "the short way is open now")
	gate.restore()


func test_the_chests_stand_on_rock_within_reach() -> void:
	for chest: DungeonChest in _mine.find_children("*", "DungeonChest", true, false):
		var spot: Vector3 = chest.position
		var floor_height: float = _mine.cave_floor.height_at(spot.x, spot.z)

		assert_almost_eq(spot.y, floor_height, 0.35, str(spot))


func test_guards_stay_on_the_cave_floor() -> void:
	for pen in _mine.guard_pens():
		for spot in pen.spots:
			if spot.y > 2.0:
				var height: float = pen.floor_at(spot.x, spot.y)

				assert_false(is_nan(height), "%s has a floor" % spot)
				assert_almost_eq(height, _ground_under(spot), 0.3, str(spot))


func test_the_foreman_waits_digging_and_wakes_to_the_hero() -> void:
	var fight: BossFight = _station()

	await wait_physics_frames(3)
	assert_almost_eq(fight.boss.global_position.y, _ground_under(Vector2(0, 124)), 0.2)
	assert_false(fight.is_fighting())
	_put(Vector2(0, 114))
	await wait_physics_frames(3)
	assert_true(fight.is_fighting())
	_leave(fight)


func test_the_stacked_rocks_break_the_foreman_and_come_back() -> void:
	var fight: BossFight = _station()
	var pile: FallingLoad = _mine.find_children("*", "FallingLoad", true, false)[0]
	var before: float

	_put(Vector2(0, 114))
	await wait_seconds(Boss.RISE_SECONDS + 0.3)
	fight.boss.global_position = pile.global_position + Vector3(1.0, 0.0, 0.0)
	before = fight.boss.vitals.value(Vitals.Pool.HEALTH)
	pile.topple()

	for frame in int(FALL_SECONDS * 60.0):
		if not pile.is_standing() and fight.boss.state() == Boss.State.BROKEN:
			break

		fight.boss.global_position = pile.global_position + Vector3(1.0, 0.0, 0.0)
		await wait_physics_frames(1)

	assert_eq(fight.boss.state(), Boss.State.BROKEN)
	assert_lt(fight.boss.vitals.value(Vitals.Pool.HEALTH), before)
	fight.restore()
	assert_true(pile.is_standing(), "a new fight finds them stacked again")
	_leave(fight)


func test_a_keg_struck_back_bursts_on_the_foreman() -> void:
	var fight: BossFight = _station()
	var keg: PowderKeg = PowderKeg.make(DungeonKit.of(BossHazards.KIT), true)
	var before: float

	_put(Vector2(0, 112))
	await wait_seconds(Boss.RISE_SECONDS + 0.3)
	before = fight.boss.vitals.value(Vitals.Pool.HEALTH)
	_mine.add_child(keg)
	keg.global_position = _hero.global_position + Vector3(0.0, 0.0, 1.0)
	keg.light()
	Destruction.strike(
		Impact.new(keg.global_position + Vector3.UP * 0.6, Vector3.BACK, 1.0, 40.0), _hero
	)
	assert_eq(keg.state, PowderKeg.State.FLYING)
	await wait_seconds(PowderKeg.RETURN_SECONDS + 0.3)
	assert_lt(fight.boss.vitals.value(Vitals.Pool.HEALTH), before)
	_leave(fight)


func test_every_piece_of_the_mine_has_a_game_material() -> void:
	var kit: DungeonKit = DungeonKit.of(BossHazards.KIT)

	for piece: Array in MinePlan.pieces():
		assert_false(is_nan(piece[1].y), "%s has a height" % piece[0])

	for piece: String in ["headframe", "chain_sliver", "keg", "cradle", "falling_rock"]:
		var mesh: Mesh = kit.mesh_of(piece)

		for surface in mesh.get_surface_count():
			var look: Material = mesh.surface_get_material(surface)

			assert_true(look is ShaderMaterial or look.albedo_color != Color.MAGENTA, piece)


func _station() -> BossFight:
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)

	return _mine.station_boss(_hero)


func _leave(fight: BossFight) -> void:
	fight.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = "user://progress.cfg"


func _put(spot: Vector2) -> void:
	_hero.velocity = Vector3.ZERO
	_hero.global_position = Vector3(spot.x, _ground_under(spot) + 0.15, spot.y)


## O chão de verdade (a colisão), da altura do teto mais baixo para baixo.
func _ground_under(spot: Vector2) -> float:
	var height: float = _mine.cave_floor.height_at(spot.x, spot.y)
	var from: Vector3 = Vector3(spot.x, height + 1.5, spot.y)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 4.0, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _mine.get_world_3d().direct_space_state.intersect_ray(ray)

	return hit["position"].y if not hit.is_empty() else NAN


## Anda de ponto em ponto; devolve "" se chegou a todos ou onde parou.
func _walk(route: Array[Vector2]) -> String:
	for target in route:
		var failure: String = _walk_to(target)

		if not failure.is_empty():
			return failure

	return ""


func _walk_to(target: Vector2) -> String:
	var best: float = INF
	var stalled: int = 0

	while stalled < STALL_STEPS:
		var spot: Vector2 = Vector2(_hero.global_position.x, _hero.global_position.z)
		var away: Vector2 = target - spot

		if away.length() < ARRIVE:
			var floor_height: float = _mine.cave_floor.height_at(spot.x, spot.y)

			return (
				"" if absf(_hero.global_position.y - floor_height) < 0.6 else "fell at %s" % target
			)

		stalled = 0 if away.length() < best - 0.02 else stalled + 1
		best = minf(best, away.length())
		_step(Vector3(away.x, 0.0, away.y).normalized())

	return "stuck at %s on the way to %s" % [_hero.global_position, target]


func _step(direction: Vector3) -> void:
	var fall: float = 0.0 if _hero.is_on_floor() else _hero.velocity.y - GRAVITY * STEP_SECONDS

	_hero.climb_step(direction * SPEED * STEP_SECONDS)
	_hero.velocity = direction * SPEED + Vector3.UP * fall
	_hero.move_and_slide()


func _place() -> WildsPlace:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))

	return places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == BOSS)]
