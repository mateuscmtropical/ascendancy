extends Node3D
## Os golpes de um chefe em poses paradas, lado a lado, para conferir o corpo dele sem filmar.
## Argumentos (depois de --): --shot-out=<png> (vira <nome>_<clipe>.png), --boss=mini_south,
## --clips=<clipe>:<segundo>,<segundo>...;<clipe>:..., [--turn=60: de que lado se vê],
## [--phase=2: aceso].

const GAP: float = 3.6

var _arguments: Dictionary[String, String] = {}

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_run.call_deferred()


func _run() -> void:
	for clip in _arguments["--clips"].split(";", false):
		await _shoot(clip.get_slice(":", 0), clip.get_slice(":", 1).split_floats(","))

	get_tree().quit()


func _shoot(clip: StringName, seconds: PackedFloat64Array) -> void:
	var bosses: Array[Boss] = []
	var gap: float = _arguments.get("--gap", str(GAP)).to_float()
	var wide: float = gap * seconds.size()

	for index in seconds.size():
		var boss: Boss = Boss.new(StringName(_arguments["--boss"]))

		boss.position.x = (index - (seconds.size() - 1) * 0.5) * gap
		boss.rotation_degrees.y = _arguments.get("--turn", "60").to_float()
		add_child(boss)
		boss.set_physics_process(false)
		bosses.append(boss)

		if _arguments.has("--phase"):
			boss._boss_body().kindle()

	_camera.look_at_from_position(Vector3(0.0, 2.2, wide * 0.72), Vector3(0.0, 1.1, 0.0))
	await get_tree().process_frame

	for index in seconds.size():
		var player: AnimationPlayer = bosses[index]._boss_body()._animation_player

		player.play(clip)
		player.seek(seconds[index], true)
		player.pause()

	for frame in 12:
		await get_tree().process_frame

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(
		"%s_%s.png" % [_arguments["--shot-out"].get_basename(), clip]
	)
	print("SHOT ", clip)

	for boss in bosses:
		boss.free()
