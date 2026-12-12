extends Node3D
## Mede o engasgo do primeiro sumiço de um bicho (CreatureVanish): mata bichos em fila e imprime o
## pior tempo de quadro de cada morte (linhas MEASURE). A lista vem de --kills=a,b,c (nomes das
## espécies em minúsculas) e --warm liga o aquecimento (CreatureVanish.warm) antes da primeira
## morte, como o jogo faz na carga. Janela fora da tela e sem vsync: tempo de quadro honesto.
##
## bash tools_src/shot.sh res://tests/shots/vanish_hitch.tscn out.png "" --kills=boar,boar,wolf

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const KILLS_ARGUMENT: String = "--kills="
const WARM_ARGUMENT: String = "--warm"
## Espera antes da primeira morte (o jogo leva bem mais que isto da carga até o primeiro bicho).
const SETTLE_SECONDS: float = 8.0
const BEFORE_KILL_FRAMES: int = 20
const AFTER_KILL_FRAMES: int = 100
const GAP_FRAMES: int = 30
const SPAWN_SPOT: Vector3 = Vector3(0.0, 0.0, -4.0)
const SLOW_MS: float = 25.0

var _kills: Array[Creature.Species] = []
var _times_ms: Array[float] = []
var _last_usec: int = 0
var _frame: int = 0
var _seconds: float = 0.0
var _kill_index: int = 0
var _creature: Creature
var _kill_frame: int = -1
var _prey: Node3D = Node3D.new()
var _is_warm: bool = false
var _spawned_frame: int = 0


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_read_arguments()
	_build_stage()
	_prey.position = Vector3(0.0, 0.0, 80.0)
	add_child(_prey)

	if _is_warm:
		CreatureVanish.warm(self)

	_last_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var frame_ms: float = (now - _last_usec) / 1000.0

	_last_usec = now
	_frame += 1

	if _seconds < SETTLE_SECONDS:
		_seconds += frame_ms / 1000.0

		return

	if _kill_frame >= 0:
		_times_ms.append(frame_ms)

		if _frame - _kill_frame >= AFTER_KILL_FRAMES:
			_report()
			_next_kill()

		return

	if _creature == null:
		_spawn()
	elif _frame - _spawned_frame >= BEFORE_KILL_FRAMES:
		_kill()


func _read_arguments() -> void:
	var names: Dictionary[String, Creature.Species] = {}

	for species in Creature.Species:
		names[species.to_lower()] = Creature.Species[species]

	for argument in OS.get_cmdline_user_args():
		_read_argument(argument, names)

	if _kills.is_empty():
		_kills.assign([Creature.Species.BOAR, Creature.Species.BOAR])


func _read_argument(argument: String, names: Dictionary[String, Creature.Species]) -> void:
	if argument == WARM_ARGUMENT:
		_is_warm = true

	if argument.begins_with(KILLS_ARGUMENT):
		for kill_name in argument.trim_prefix(KILLS_ARGUMENT).split(","):
			_kills.append(names[kill_name])


func _spawn() -> void:
	_creature = Creature.new()
	_creature.species = _kills[_kill_index]
	_creature.prey = _prey
	_creature.ground = func(_x: float, _z: float) -> float: return 0.0
	_creature.position = SPAWN_SPOT
	add_child(_creature)
	_spawned_frame = _frame


func _kill() -> void:
	_times_ms.clear()
	_kill_frame = _frame
	_creature.vitals.take_damage(1.0e6)


func _report() -> void:
	var slow: int = _times_ms.filter(func(ms: float) -> bool: return ms > SLOW_MS).size()
	var species: String = Creature.Species.find_key(_kills[_kill_index])

	print(
		(
			"MEASURE kill %d %s: worst %.1f ms, median %.1f ms, frames over %.0f ms: %d"
			% [_kill_index + 1, species, _times_ms.max(), _median(), SLOW_MS, slow]
		)
	)


func _median() -> float:
	var sorted: Array[float] = _times_ms.duplicate()

	sorted.sort()

	return sorted[sorted.size() / 2]


func _next_kill() -> void:
	_kill_index += 1
	_kill_frame = -1
	_creature = null
	_spawned_frame = _frame + GAP_FRAMES

	if _kill_index >= _kills.size():
		print("FRAME done")
		get_tree().quit()


func _build_stage() -> void:
	var environment: Environment = Environment.new()
	var world: WorldEnvironment = WorldEnvironment.new()
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	var camera: Camera3D = Camera3D.new()

	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.5, 0.65, 0.85)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.7, 0.75, 0.8)
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.glow_enabled = true
	environment.ssao_enabled = true
	world.environment = environment
	add_child(world)
	sun.rotation = Vector3(-0.7, 0.6, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	plane.size = Vector2(80.0, 80.0)
	ground.mesh = plane
	add_child(ground)
	camera.position = Vector3(0.0, 1.6, 2.0)
	camera.look_at_from_position(camera.position, SPAWN_SPOT + Vector3.UP * 0.8)
	add_child(camera)
	camera.make_current()
