extends Node3D
## Voo de conferência do andar inteiro dentro do jogo de verdade (vila, relevo, bichos e gente):
## para em cada ponto pedido, espera o mundo carregar e grava um print. Argumentos (depois de --):
## --shot-out=<png> --stops=<nome:x,z,altura,alvo x,alvo z,altura do alvo;...> (metros do mundo,
## alturas acima do chão; com --heights=world, do mundo) [--time=<0 a 1>] [--day=<dia do jogo>]
## [--wait=<segundos em cada parada>] [--rain=<0 a 1>] [--fire=<x,z>, acende o
## chão ali na primeira parada]. O herói fica escondido
## embaixo da câmera: é por ele que bicho e gente acordam. Sai <png>_<nome>.png de cada uma.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const DEFAULT_WAIT: float = 3.0
## Milissegundos: a cena nunca espera para sempre por um pedaço que não chega.
const SETTLE_LIMIT: int = 120000
const DEFAULT_TIME: float = 0.2

@onready var _hub: Hub = $Hub
@onready var _camera: Camera3D = $Camera
@onready var _day_night: DayNightCycle = $Hub/DayNight
@onready var _fire: String = _argument("--fire=", "")


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	_hub.show_scenery()
	_hub.set_time_of_day(float(_argument("--time=", str(DEFAULT_TIME))))
	# O relógio parado: o voo inteiro sai na mesma luz.
	_day_night.time_scale = 0.0
	_day_night.game_seconds += float(_argument("--day=", "0")) * _day_night.cycle_seconds()

	for layer in _hub.get_node("Player").find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()

	_camera.far = OpenWorld.CAMERA_FAR
	_camera.make_current()
	_run.call_deferred()


func _run() -> void:
	var output: String = _argument("--shot-out=", "user://tour.png").trim_suffix(".png")

	var rain: float = float(_argument("--rain=", "0"))

	if rain > 0.0:
		_hub._world.storm.gather(rain)

	for stop in _argument("--stops=", "").split(";", false):
		var parts: PackedStringArray = stop.split(":")

		await _visit(parts[1].split_floats(","), output + "_%s.png" % parts[0])

	get_tree().quit()


func _visit(numbers: PackedFloat64Array, path: String) -> void:
	var eye: Vector3 = _above_ground(numbers[0], numbers[1], numbers[2])
	var player: PlayerController = _hub.get_node("Player")
	var wait: float = float(_argument("--wait=", str(DEFAULT_WAIT)))

	_camera.look_at_from_position(eye, _above_ground(numbers[3], numbers[4], numbers[5]))
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.hide()
	player.global_position = _above_ground(numbers[0], numbers[1], 0.2)

	if _argument("--heights=", "ground") == "world":
		player.global_position = eye + Vector3.DOWN * 1.8

	await get_tree().process_frame

	var deadline: int = Time.get_ticks_msec() + SETTLE_LIMIT

	while not _hub.is_settled() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame

	if not _hub.is_settled():
		print("NOT SETTLED %s %s" % [path.get_file(), _who_is_late()])

	if not _fire.is_empty():
		_light(_fire.split_floats(","))
		_fire = ""

	await get_tree().create_timer(wait).timeout

	print(
		(
			"SHOT %s draws=%d triangles=%d"
			% [
				path.get_file(),
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
				),
				RenderingServer.get_rendering_info(
					RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
				)
			]
		)
	)

	if DisplayServer.get_name() == "headless":
		return

	await RenderingServer.frame_post_draw

	get_viewport().get_texture().get_image().save_png(path)


## Como uma bola de fogo que cai ali (WildsSpellMarks).
func _light(spot: PackedFloat64Array) -> void:
	var scars: WildsScars = _hub.find_children("*", "WildsScars", true, false)[0]
	var at: Vector3 = _above_ground(spot[0], spot[1], 0.0)

	scars.prepare_blast(at, 1.6)
	scars.scorch(at, 1.0, Fireball.SCORCH_AMOUNT)
	scars.ignite(at, 1.8)


func _above_ground(x: float, z: float, height: float) -> Vector3:
	var terrain: WildsTerrain = (_hub.get_node("WildsStreamer") as WildsStreamer).terrain

	if _argument("--heights=", "ground") == "world":
		return Vector3(x, height, z)

	return Vector3(x, terrain.height_at(x, z) + height, z)


func _argument(prefix: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)

	return fallback


func _who_is_late() -> Array[bool]:
	var world: OpenWorld = _hub._world

	return [world.streamer.is_settled(), world.horizon.is_settled(), world.far_trees.is_settled()]
