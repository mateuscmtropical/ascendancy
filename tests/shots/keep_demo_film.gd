extends Node3D
## A abertura da demo da masmorra fechada (KeepVisit) no mundo de verdade, para gravar (Movie Maker,
## --fixed-fps 30). Rodar com --keep entre os argumentos do jogo, que é o que põe o herói diante do
## portão. Tomadas ([--takes=nome,...]; sem isso, todas):
##   fachada: a câmera chega ao castelo pela estrada;
##   entrada: o herói anda até o portão, escolhe entrar e aparece ao pé do fogo;
##   saida: sai pela mesma porta e volta ao degrau do portão;
##   foto: uma foto da fachada em --out=<pasta>, de cada ponto de STILLS.
## Cada tomada imprime "CUES nome primeiro_quadro último_quadro".

const NEAR_RINGS: int = 3
const SETTLE_LIMIT_SECONDS: float = 240.0
const EXTRA_SECONDS: float = 3.0
## A chegada, no espaço do portão (a frente é +z): de onde, para onde, olhando de e para, segundos.
const FLIGHT: Array = [
	Vector3(-17.0, 3.0, 58.0),
	Vector3(-1.5, 3.4, 21.0),
	Vector3(-2.0, 11.0, 0.0),
	Vector3(-0.6, 7.6, 0.0),
	8.0
]
## [de onde, para onde], no espaço do portão.
const STILLS: Array[Array] = [
	[Vector3(-1.0, 2.2, 34.0), Vector3(-1.0, 10.0, 0.0)],
	[Vector3(-16.0, 4.0, 52.0), Vector3(2.0, 11.0, 0.0)],
	[Vector3(1.0, 1.9, 15.0), Vector3(0.0, 6.4, 0.0)],
	[Vector3(34.0, 22.0, 60.0), Vector3(0.0, 8.0, 0.0)],
]
const STILL_FRAMES: int = 40
const WALK_LIMIT_SECONDS: float = 14.0
const CHOICE_SECONDS: float = 1.4
const INSIDE_SECONDS: float = 8.0
const OUTSIDE_SECONDS: float = 4.5

var _arguments: Dictionary[String, String] = {}
var _lens: Camera3D = Camera3D.new()
var _player: PlayerController
var _door: KeepDoor

@onready var _wilds: Wilds = $Wilds


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_player = _wilds.open_world().player
	_door = KeepVisit.castle_of(_wilds.open_world()).door
	_lens.fov = 62.0
	_lens.far = OpenWorld.CAMERA_FAR
	add_child(_lens)
	_run.call_deferred()


func _run() -> void:
	var chosen: PackedStringArray = _arguments.get("--takes", "fachada,entrada,saida").split(
		",", false
	)
	var began: int = Time.get_ticks_msec()

	while not (_wilds.is_settled() or _wilds.streamer.complete_rings() >= NEAR_RINGS):
		await get_tree().process_frame

		if Time.get_ticks_msec() - began > SETTLE_LIMIT_SECONDS * 1000.0:
			break

	print("DEMO mundo em %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	await get_tree().create_timer(EXTRA_SECONDS).timeout

	for take in chosen:
		await call(&"_film_" + take)

	get_tree().quit()


func _film_foto() -> void:
	_show_words(false)
	_lens.make_current()

	for index in STILLS.size():
		_aim(STILLS[index][0], STILLS[index][1])

		for _frame in STILL_FRAMES:
			await get_tree().process_frame

		get_viewport().get_texture().get_image().save_jpg(
			"%s/fachada_%d.jpg" % [_arguments["--out"], index], 0.92
		)
		print("FOTO fachada_%d" % index)


func _film_fachada() -> void:
	var first: int
	var gone: float = 0.0

	_show_words(false)
	_player.hide()
	_lens.make_current()
	_aim(FLIGHT[0], FLIGHT[2])
	await get_tree().create_timer(EXTRA_SECONDS).timeout
	first = Engine.get_process_frames()

	while gone < FLIGHT[4]:
		var share: float = smoothstep(0.0, 1.0, gone / float(FLIGHT[4]))

		_aim(FLIGHT[0].lerp(FLIGHT[1], share), FLIGHT[2].lerp(FLIGHT[3], share))
		await get_tree().process_frame
		gone += get_process_delta_time()

	_cut("fachada", first)
	_player.show()
	_show_words(true)


func _film_entrada() -> void:
	var first: int
	var gone: float = 0.0

	_player.make_camera_current()
	await get_tree().create_timer(0.6).timeout
	first = Engine.get_process_frames()
	Input.action_press(&"move_forward")

	while _away() > KeepDoor.DOORSTEP * 1.6 and gone < WALK_LIMIT_SECONDS:
		gone += get_physics_process_delta_time()
		await get_tree().physics_frame

	Input.action_release(&"move_forward")
	print("DEMO chegou a %.1f m em %.1f s, avisa=%s" % [_away(), gone, _door.give.is_in_reach()])
	await get_tree().create_timer(CHOICE_SECONDS).timeout
	_door.give.use()
	await get_tree().create_timer(INSIDE_SECONDS).timeout
	print("DEMO dentro: %s" % [_door.halls.here() if _door.halls != null else "não"])
	_cut("entrada", first)


func _film_saida() -> void:
	var first: int = Engine.get_process_frames()

	if _door.halls == null:
		return

	_door.halls.way_out.use()
	await get_tree().create_timer(OUTSIDE_SECONDS).timeout
	print("DEMO fora, a %.1f m do portão" % _away())
	_cut("saida", first)


func _aim(from: Vector3, to: Vector3) -> void:
	_lens.look_at_from_position(_door.to_global(from), _door.to_global(to))


func _away() -> float:
	return _player.global_position.distance_to(_door.global_position)


func _show_words(is_shown: bool) -> void:
	for layer: CanvasLayer in find_children("*", "CanvasLayer", true, false):
		layer.offset = Vector2.ZERO if is_shown else Vector2.ONE * 9999.0


func _cut(take: String, first: int) -> void:
	print("CUES %s %d %d" % [take, first, Engine.get_process_frames()])
