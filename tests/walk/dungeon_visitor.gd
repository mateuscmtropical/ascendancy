extends Node3D
## O herói de verdade diante de uma masmorra de chefe, no mundo de verdade: a base do robô que a
## percorre sozinho (dungeon_walk.gd) e do modo passo a passo (dungeon_step.gd). Argumentos (depois
## de --): --bosses=<ids do catálogo, separados por vírgula>, [--time-of-day=0.4].

## De onde o herói começa: do lado de fora, este tanto antes da porta.
const OUTSIDE: float = 34.0
const SETTLE_LIMIT_SECONDS: float = 300.0
const GROUND_FRAMES: int = 240

var _arguments: Dictionary[String, String] = {}
var _player: PlayerController
var _combat: PlayerCombat
var _trail: CaveTrail

@onready var _wilds: Wilds = $Wilds


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_player = _wilds.open_world().player
	_combat = _player.get_node(^"PlayerCombat")
	BossLedger.path = "user://dungeon_walk_progress.cfg"
	_wilds.set_time_of_day(_arguments.get("--time-of-day", "0.4").to_float())
	_run.call_deferred()


func _run() -> void:
	for dungeon in _chosen():
		await _visit(dungeon)

	get_tree().quit()


func _visit(_dungeon: Dungeon) -> void:
	pass


func _chosen() -> Array[Dungeon]:
	var wanted: PackedStringArray = _arguments.get("--bosses", "").split(",", false)

	return _wilds.open_world().dungeons.filter(
		func(one: Dungeon) -> bool: return wanted.is_empty() or String(one.boss_id) in wanted
	)


## Os pontos da porta até o meio da sala do chefe, em metros do mundo.
func _way_into(dungeon: Dungeon) -> Array[Vector3]:
	var way: Array[Vector3] = []

	await get_tree().physics_frame

	if dungeon is KeepDungeon:
		_trail = KeepTrail.new(dungeon)

		return _trail.route(dungeon, null)

	_trail = CaveTrail.new(dungeon)
	way.append(dungeon.global_position)

	for spot in CaveTrail.tested_way(dungeon.boss_id):
		var height: float = (dungeon as CaveDungeon).cave_floor.height_at(spot.x, spot.y)

		if not is_nan(height):
			way.append(dungeon.to_global(Vector3(spot.x, height, spot.y)))

	return way


## Para que lado fica o lado de fora da porta.
static func _outward(way: Array[Vector3]) -> Vector3:
	return (way[0] - way[1]).slide(Vector3.UP).normalized()


## Põe o herói em pé ali, com o mundo em volta já montado e com colisão.
func _stand_at(spot: Vector3) -> void:
	var started: int = Time.get_ticks_msec()
	var ground: float = _wilds.streamer.terrain.height_at(spot.x, spot.z)
	var feet: Vector3 = spot

	_player.set_physics_process(false)
	_player.velocity = Vector3.ZERO
	_wilds.open_world().start_at(spot)
	_player.global_position = feet + Vector3.UP * 2.0
	await get_tree().create_timer(0.5).timeout

	while not _wilds.is_settled():
		await get_tree().process_frame

		if Time.get_ticks_msec() - started > SETTLE_LIMIT_SECONDS * 1000.0:
			print("VISITA mundo sem assentar em %s" % spot)

			break

	for _frame in GROUND_FRAMES:
		await get_tree().physics_frame

		if _player.test_move(Transform3D(Basis.IDENTITY, feet + Vector3.UP), Vector3.DOWN * 4.0):
			break

	_player.global_position = feet + Vector3.UP * 0.6
	_player.reset_physics_interpolation()
	_player.set_physics_process(true)
	print("VISITA em %s (chão do mundo %.1f)" % [feet.snappedf(0.1), ground])


func _camera() -> PlayerCamera:
	return _player.get_node(^"CameraYaw")


static func _seconds() -> float:
	return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)


static func _tap(action: StringName) -> void:
	for is_pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()

		event.action = action
		event.pressed = is_pressed
		Input.parse_input_event(event)
