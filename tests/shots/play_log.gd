extends Node
## O jogo de verdade (a vila e o mundo), jogado por uma pessoa, com cada quadro anotado: para achar
## o que pesa num lugar que só quem jogou sabe qual é. Argumento (depois de --):
## --log=<arquivo.csv>.

const COLUMNS: PackedStringArray = [
	"ms",
	"frame_ms",
	"gpu_ms",
	"render_cpu_ms",
	"process_ms",
	"physics_ms",
	"physics_steps",
	"active_bodies",
	"pairs",
	"draws",
	"triangles",
	"nodes",
	"video_mb",
	"charge",
	"x",
	"y",
	"z",
	"yaw",
	"pitch",
	"target_x",
	"target_y",
	"target_z",
]
const FLUSH_SECONDS: float = 1.0
const BYTES_PER_MEGABYTE: float = 1048576.0

var _file: FileAccess
var _since_flush: float = 0.0
var _physics_frames: int = 0
var _player: PlayerController
var _spell: ExplosionSpell
var _camera: PlayerCamera

@onready var _hub: Node = $Hub


func _ready() -> void:
	var viewport_rid: RID = get_viewport().get_viewport_rid()
	var path: String = "user://play_log.csv"

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--log="):
			path = argument.trim_prefix("--log=")

	GameSettings.use_saved()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	_player = _hub.get_node("Player")
	_spell = _player.get_node("ExplosionSpell")
	_camera = (_player.get_node("SpellCaster") as SpellCaster).camera
	_file = FileAccess.open(path, FileAccess.WRITE)
	_file.store_line("# %s %s" % [RenderingServer.get_video_adapter_name(), get_window().size])
	_file.store_csv_line(COLUMNS)
	_spell.blasted.connect(func(_impact: Impact) -> void: _file.store_line("# blast"))


func _process(delta: float) -> void:
	_file.store_csv_line(_row(delta))
	_since_flush += delta

	if _since_flush > FLUSH_SECONDS:
		_since_flush = 0.0
		_file.flush()


func _row(delta: float) -> PackedStringArray:
	var viewport_rid: RID = get_viewport().get_viewport_rid()
	var steps: int = Engine.get_physics_frames() - _physics_frames
	var spot: Vector3 = _player.global_position
	var target: Vector3 = _spell.locked_target if _spell.locked_target.is_finite() else Vector3.ZERO
	var values: Array = [
		Time.get_ticks_msec(),
		delta * 1000.0,
		RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid),
		(
			RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)
			+ RenderingServer.get_frame_setup_time_cpu()
		),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		steps,
		Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / BYTES_PER_MEGABYTE,
		_spell.charge_seconds if _spell.is_charging else 0.0,
		spot.x,
		spot.y,
		spot.z,
		_camera.global_rotation.y,
		_camera.get_look_basis().get_euler().x,
		target.x,
		target.y,
		target.z,
	]

	_physics_frames = Engine.get_physics_frames()

	return PackedStringArray(
		values.map(func(value: float) -> String: return str(snappedf(value, 0.01)))
	)
