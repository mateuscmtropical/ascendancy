class_name CavePlaceCase
extends GutTest
## O que os testes dos lugares de chefe dividem: o lugar montado, o corpo do jogador andando de
## verdade nele, e a luta com o caderno de chefes guardado à parte.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const LEDGER: String = "user://test_place_progress.cfg"
const SPEED: float = 4.0
const GRAVITY: float = 22.0
const STEP_SECONDS: float = 1.0 / 60.0
const ARRIVE: float = 0.5
const STALL_STEPS: int = 90
const PUSH_SECONDS: float = 3.0
const FALL_SECONDS: float = 1.6

var _cave: CaveDungeon
var _hero: PlayerController


## O lugar do chefe, com o zero da planta no zero do mundo.
func build_place(boss_id: StringName) -> void:
	_cave = Dungeon.make(_place_of(boss_id)) as CaveDungeon
	_cave.position = Vector3.ZERO
	add_child(_cave)


func add_hero(spot: Vector2) -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	put(spot)
	await wait_physics_frames(2)


## Todo baú e todo guarda está sobre a rocha.
func check_standing() -> void:
	for chest: DungeonChest in _cave.find_children("*", "DungeonChest", true, false):
		var spot: Vector3 = chest.position

		assert_almost_eq(spot.y, _cave.cave_floor.height_at(spot.x, spot.z), 0.35, str(spot))

	for pen in _cave.guard_pens():
		var middle: Vector2 = pen.area.get_center()

		assert_false(is_nan(pen.floor_at(middle.x, middle.y)), "%s: the band is born" % pen.area)

		for spot in pen.spots:
			var height: float = pen.floor_at(spot.x, spot.y)

			assert_false(is_nan(height), "%s has a floor" % spot)

			# No terreiro o chão é o do mundo.
			if spot.y * _cave.arena_center().z > 0.0 and not is_nan(ground_under(spot)):
				assert_almost_eq(height, ground_under(spot), 0.3, str(spot))


## Empurrado da rampa para a beira da rocha, o herói não cai numa fenda: de lá ainda vai a way_on.
func check_no_crack(ramp: Vector2, edge: Vector2, way_on: Vector2) -> void:
	put(ramp)

	for step in int(PUSH_SECONDS / STEP_SECONDS):
		var away: Vector2 = edge - Vector2(_hero.global_position.x, _hero.global_position.z)

		_step(Vector3(away.x, 0.0, away.y).normalized() if away.length() > 0.1 else Vector3.ZERO)

	assert_eq(walk([way_on]), "")


## Todo bando do lugar nasce pelo CreatureRings do jogo, inteiro: os da porta, com o meio do posto
## fora do chão da caverna, nunca nasciam.
func check_bands() -> void:
	var rings: CreatureRings = CreatureRings.new()
	var sites: Array[CreatureRings.Site] = []

	rings.ground = func(_x: float, _z: float) -> float: return 0.0
	rings.prey = _hero
	add_child_autofree(rings)
	rings.set_process(false)

	for pen in _cave.guard_pens():
		sites.append(rings._site_of_pen(pen))

	rings.use_sites(sites)
	rings._check_sites()

	for site in sites:
		while site.unborn > 0:
			rings._hatch_one(site)

		assert_eq(site.members.size(), site.pen.spots.size(), "band at %s" % site.pen.area)

		for member in site.members:
			assert_true(member.position.is_finite(), "band at %s" % site.pen.area)


## Os pilares ou pilhas do lugar quebram a postura do chefe, e voltam na luta nova.
func check_falling_load() -> void:
	var fight: BossFight = station()
	var pile: FallingLoad = _cave.find_children("*", "FallingLoad", true, false)[0]
	var before: float

	put(_to_arena(8.0))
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
	# O branco do golpe apaga antes de o corpo ser trocado (o renderizador sem tela reclama).
	await wait_seconds(BlowMark.SECONDS + 0.2)
	fight.restore()
	assert_true(pile.is_standing(), "a new fight finds it standing again")
	await leave(fight)


## O chefe espera quieto no meio da arena e acorda com o herói dentro dela.
func check_waking() -> void:
	var fight: BossFight = station()
	var middle: Vector3 = _cave.arena_center()

	await wait_physics_frames(3)
	assert_almost_eq(fight.boss.global_position.y, ground_under(Vector2(middle.x, middle.z)), 0.2)
	assert_false(fight.is_fighting())
	put(_to_arena(10.0))
	await wait_physics_frames(3)
	assert_true(fight.is_fighting())
	await leave(fight)


## A alavanca é do lado de dentro; puxada, o caminho curto abre. from: onde fica o herói lá dentro.
func open_gate() -> void:
	var gate: DungeonGate = _cave.gate

	_hero.global_position = gate.lever.global_position + Vector3(0.6, 0.3, 0.3)
	await wait_physics_frames(3)
	assert_true(gate.lever.is_in_reach(), "the lever is on the inside")
	gate.lever.use()
	await wait_seconds(DungeonGate.LEVER_SWING + DungeonGate.RISE_SECONDS + 0.3)


## Um ponto a away metros do meio da arena, do lado da porta de névoa.
func _to_arena(away: float) -> Vector2:
	var middle: Vector3 = _cave.arena_center()
	var door: Vector3 = _cave.get_node("ArenaFogDoor").global_position
	var way: Vector3 = ((door - middle) * Vector3(1, 0, 1)).normalized()

	return Vector2(middle.x + way.x * away, middle.z + way.z * away)


func station() -> BossFight:
	BossLedger.path = LEDGER
	DirAccess.remove_absolute(LEDGER)

	return _cave.station_boss(_hero)


func leave(fight: BossFight) -> void:
	await wait_seconds(0.3)
	fight.free()
	DirAccess.remove_absolute(LEDGER)
	BossLedger.path = "user://progress.cfg"


func put(spot: Vector2) -> void:
	_hero.velocity = Vector3.ZERO
	_hero.global_position = Vector3(spot.x, ground_under(spot) + 0.15, spot.y)


## O chão de verdade (a colisão), da altura do teto mais baixo para baixo.
func ground_under(spot: Vector2) -> float:
	var height: float = _cave.cave_floor.height_at(spot.x, spot.y)
	var from: Vector3 = Vector3(spot.x, height + 1.5, spot.y)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 4.0, Destruction.WORLD_LAYER
	)
	var hit: Dictionary = _cave.get_world_3d().direct_space_state.intersect_ray(ray)

	return hit["position"].y if not hit.is_empty() else NAN


## Anda de ponto em ponto; devolve "" se chegou a todos ou onde parou.
func walk(route: Array[Vector2]) -> String:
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
			var floor_height: float = _cave.cave_floor.height_at(spot.x, spot.y)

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


func _place_of(boss_id: StringName) -> WildsPlace:
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))

	return places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == boss_id)]
