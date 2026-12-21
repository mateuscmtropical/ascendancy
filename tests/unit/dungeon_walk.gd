class_name DungeonWalk
extends GutTest
## Base dos testes de masmorra: monta o lugar de um chefe num chão plano e anda com o corpo do
## jogador de verdade, passo a passo, de ponto em ponto (ou parado, levado por algo que se move).

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SPEED: float = 4.0
const GRAVITY: float = 22.0
const STEP_SECONDS: float = 1.0 / 60.0
const ARRIVE: float = 0.3
const STALL_STEPS: int = 90
const HEIGHT_SLACK: float = 0.45

var _ground: StaticBody3D = StaticBody3D.new()
var _dungeon: Dungeon
var _hero: PlayerController


## O lugar do chefe, montado num chão plano na altura zero do lugar.
func build(boss: StringName) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var places: Array[WildsPlace] = WildsPlace.all_of(FloorLayout.of_floor(1))

	shape.shape = WorldBoundaryShape3D.new()
	_ground.add_child(shape)
	add_child(_ground)
	_dungeon = Dungeon.make(
		places[places.find_custom(func(one: WildsPlace) -> bool: return one.boss_id == boss)]
	)
	_dungeon.position = Vector3.UP * Dungeon.LIFT
	add_child(_dungeon)


func tear_down() -> void:
	_dungeon.free()
	_ground.free()


## O herói novo, parado em `feet` (em metros do lugar).
func bring_hero(feet: Vector3) -> void:
	_hero = PLAYER_SCENE.instantiate()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.global_position = feet + Vector3.UP * (Dungeon.LIFT + 0.2)
	await wait_physics_frames(2)


## Anda de ponto em ponto; devolve "" se chegou a todos ou onde parou.
func walk(route: Array[Vector3]) -> String:
	for target in route:
		var failure: String = _walk_to(target + Vector3.UP * Dungeon.LIFT)

		if not failure.is_empty():
			return failure

	return ""


## Fica parado `seconds` segundos de física de verdade (o que o leva, o leva).
func stand(seconds: float) -> void:
	for _frame in int(seconds / STEP_SECONDS):
		await wait_physics_frames(1)
		_step(Vector3.ZERO)


## Todo guarda nasce dentro do posto dele, e há mais de `least` postos.
func check_guards(least: int) -> void:
	var pens: Array[CreaturePen] = _dungeon.guard_pens()
	var strays: Array = pens.filter(
		func(pen: CreaturePen) -> bool:
			return Array(pen.spots).any(
				func(spot: Vector2) -> bool: return not pen.area.has_point(spot)
			)
	)

	assert_gt(pens.size(), least)
	assert_eq(strays, [], "every guard is born inside his post")


## Nenhuma superfície dos arquivos ficou sem material do jogo (o magenta de DungeonSurfaces).
func check_materials(paths: Array) -> void:
	var looks: Array = DungeonKit.of_all(paths).pieces_named("").map(
		func(piece: String) -> Mesh: return DungeonKit.of_all(paths).mesh_of(piece)
	)
	var unknown: Array = looks.filter(
		func(mesh: Mesh) -> bool:
			return range(mesh.get_surface_count()).any(
				func(surface: int) -> bool:
					var look: Material = mesh.surface_get_material(surface)

					return look is BaseMaterial3D and look.albedo_color == Color.MAGENTA
			)
	)

	assert_gt(looks.size(), 20)
	assert_eq(unknown.size(), 0)


## O chefe espera no meio da arena e acorda quando o herói entra.
func check_boss_station() -> void:
	var usual_ledger: String = BossLedger.path
	var fight: BossFight

	BossLedger.path = "user://test_dungeon_progress.cfg"
	DirAccess.remove_absolute(BossLedger.path)
	fight = _dungeon.station_boss(_hero)
	await wait_physics_frames(3)

	assert_almost_eq(fight.boss.global_position, _dungeon.arena_center(), Vector3.ONE * 0.1)
	assert_false(fight.is_fighting(), "he waits while the hero is at the mouth")

	_hero.global_position = _dungeon.arena_center() + Vector3(0.0, 0.2, -6.0)
	await wait_physics_frames(3)
	assert_true(fight.is_fighting())

	fight.free()
	BossLedger.path = usual_ledger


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
