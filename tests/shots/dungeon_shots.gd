extends Node3D
## Prints de uma masmorra de chefe no mundo de verdade, várias vistas numa rodada só.
## Argumentos (depois de --): --shot-out=<png> (vira <nome>_<vista>.png), [--boss=boss_2],
## [--time-of-day=0.4], [--wake-from=x,y,z: o herói, invisível, ali acorda os guardas],
## --views=nome:x,y,z,giro,inclinação;... com os pés em metros da planta do lugar (o olho fica
## EYE_HEIGHT acima) e os ângulos em graus. Imprime desenhos e triângulos de cada vista.

const EYE_HEIGHT: float = 1.6
const SETTLE_SECONDS: float = 1.0
## O mundo que não assenta neste tempo é fotografado como está: a placa é dividida com outros.
const MOST_WAIT_SECONDS: float = 240.0

var _arguments: Dictionary[String, String] = {}

@onready var _wilds: Wilds = $Wilds
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_wilds.show_scenery()
	_camera.far = OpenWorld.CAMERA_FAR
	_camera.make_current()
	_wilds.streamer.focus = _camera
	_wilds.set_time_of_day(_arguments.get("--time-of-day", "0.4").to_float())
	_run.call_deferred()


## Os bichos acordam em volta do herói, não da câmera.
func _wake_guards(spot: PackedFloat64Array) -> void:
	var hero: Node3D = _wilds.open_world().player

	hero.visible = false
	hero.global_position = _dungeon().to_global(Vector3(spot[0], spot[1], spot[2]))


func _run() -> void:
	if _arguments.has("--wake-from"):
		_wake_guards(_arguments["--wake-from"].split_floats(","))

	for view in _arguments["--views"].split(";", false):
		await _shoot(view.get_slice(":", 0), view.get_slice(":", 1).split_floats(","))

	get_tree().quit()


func _shoot(view: String, eye: PackedFloat64Array) -> void:
	var path: String = _arguments["--shot-out"].get_basename() + "_" + view + ".png"

	var feet: Vector3 = _dungeon().to_global(Vector3(eye[0], eye[1], eye[2]))

	# Fora do castelo o chão é o do mundo: o olho nunca fica enterrado num morro (na caverna, sim).
	var cave: CaveDungeon = _dungeon() as CaveDungeon

	if cave == null or is_nan(cave.cave_floor.height_at(eye[0], eye[2])):
		feet.y = maxf(feet.y, _wilds.streamer.terrain.height_at(feet.x, feet.z))
	_camera.global_position = feet + Vector3.UP * EYE_HEIGHT
	_camera.rotation_degrees = Vector3(eye[4], eye[3], 0.0)

	var world: OpenWorld = _wilds.open_world()
	var started: int = Time.get_ticks_msec()

	while not _wilds.is_settled():
		await get_tree().process_frame

		if Time.get_ticks_msec() - started > MOST_WAIT_SECONDS * 1000.0:
			print(
				(
					"SHOT %s unsettled: chunks=%s horizon=%s trees=%s"
					% [
						view,
						world.streamer.is_settled(),
						world.horizon.is_settled(),
						world.far_trees.is_settled()
					]
				)
			)

			break

	await get_tree().create_timer(SETTLE_SECONDS).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print(
		(
			"SHOT %s calls=%d tris_m=%.2f"
			% [
				view,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0,
			]
		)
	)


func _dungeon() -> Dungeon:
	var boss_id: StringName = _arguments.get("--boss", "boss_2")
	var dungeons: Array[Dungeon] = _wilds.open_world().dungeons

	return dungeons[dungeons.find_custom(func(one: Dungeon) -> bool: return one.boss_id == boss_id)]
