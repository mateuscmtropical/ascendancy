extends Node
## Sonda óptica antes do import; esta entrada usa as rotas reais APÓS passar o preflight.
## Adicionar o MESMO arquivo aos lados A e B, sem alterar o jogo nem scripts dos roteiros.
## godot --path JOGO --resolution 1920x1080 --disable-vsync --audio-driver Dummy \
##   res://tools_src/gpu_profile/route_profile.tscn -- --family=world --only=cidade,campo,chuva
## --family=places --routes=praca_das_armas,sala_do_trono,luta_do_trono; --family=magic
## ASC_STAGE contém dados de cada quadro, fora do intervalo medido. Sem --fixed-fps ou --write-movie.

class Recorder:
	extends RefCounted

	static func sample(node: Node, player: Node3D, stage: String, seconds: float, turn: Callable) -> void:
		var view := node.get_viewport()
		var clock := RenderClock.new(view.get_viewport_rid())
		var frames := PackedInt64Array()
		var gpu := PackedFloat64Array()
		var cpu := PackedFloat64Array()
		var vram := PackedInt64Array()
		var start_pos := player.global_position
		var start_camera := view.get_camera_3d().global_transform
		var first_tick := Engine.get_physics_frames()
		# Ignorar preenchimento inicial dos contadores de GPU e o tempo desde o carregamento.
		for frame in 4:
			clock.tick()
			await RenderingServer.frame_post_draw
		var first := Time.get_ticks_usec()
		var previous := first
		var next_memory := first
		var elapsed := 0.0
		while elapsed < seconds:
			if turn.is_valid():
				turn.call(elapsed / seconds)
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			frames.append(now - previous)
			previous = now
			elapsed = float(now - first) / 1000000.0
			gpu.append(clock.gpu_ms)
			cpu.append(clock.cpu_ms)
			clock.tick()
			if now >= next_memory:
				vram.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
				next_memory = now + 250000
		var data := {
			"v": 1, "stage": stage, "seed": 7,
			"adapter": RenderingServer.get_video_adapter_name(),
			"vendor": RenderingServer.get_video_adapter_vendor(),
			"method": RenderingServer.get_current_rendering_method(),
			"driver": RenderingServer.get_current_rendering_driver_name(),
			"size": [view.size.x, view.size.y],
			"scale_3d": view.scaling_3d_scale, "msaa_3d": view.msaa_3d,
			"ssaa": view.screen_space_aa, "taa": view.use_taa,
			"start_pos": [start_pos.x, start_pos.y, start_pos.z],
			"stop_pos": [player.global_position.x, player.global_position.y, player.global_position.z],
			"start_camera": str(start_camera), "stop_camera": str(view.get_camera_3d().global_transform),
			"ticks": Engine.get_physics_frames() - first_tick,
			"wall_us": frames, "gpu_ms": gpu, "draw_cpu_ms": cpu,
			"engine_vram_bytes": vram,
			"end_draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"end_primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"end_node_count": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		}
		print("ASC_STAGE " + JSON.stringify(data))


class World:
	extends "res://tests/shots/scene_bench.gd"

	func _record(step: String, seconds: float, turn: Callable = Callable()) -> void:
		await Recorder.sample(self, _player, step, seconds, turn)


class Places:
	extends "res://tests/shots/place_bench.gd"

	func _record(step: String, seconds: float, turn: Callable = Callable()) -> void:
		await Recorder.sample(self, _player, step, seconds, turn)


class Magic:
	extends "res://tests/shots/standard_bench.gd"

	func _record(step: String, seconds: float, turn: Callable = Callable()) -> void:
		await Recorder.sample(self, _player, step, seconds, turn)


func _ready() -> void:
	call_deferred(&"_begin")


func _begin() -> void:
	var root := get_tree().root
	var cmd := OS.get_cmdline_args()
	var args := OS.get_cmdline_user_args()
	var family := ""
	for index in args:
		if index.begins_with("--family="):
			family = index.trim_prefix("--family=")
		elif not index.begins_with("--only=") and not index.begins_with("--routes="):
			push_error("Parâmetro não permitido no ensaio pareado: " + index)
			get_tree().quit(2)
			return
	if cmd.has("--fixed-fps") or cmd.has("--write-movie") or cmd.has("--headless"):
		push_error("Gravação e passo de tempo fixo não medem FPS real.")
		get_tree().quit(2)
		return
	var adapter := RenderingServer.get_video_adapter_name()
	var vendor := RenderingServer.get_video_adapter_vendor()
	if (
		RenderingServer.get_current_rendering_method() != "forward_plus"
		or RenderingServer.get_current_rendering_driver_name() != "vulkan"
		or not (adapter + vendor).to_upper().contains("NVIDIA")
		or not adapter.contains("T4") or root.size != Vector2i(1920, 1080)
	):
		push_error("Dispositivo, Forward+, Vulkan e resolução precisam coincidir com a prova.")
		get_tree().quit(2)
		return
	var route: Node
	match family:
		"world":
			route = World.new()
		"places":
			route = Places.new()
		"magic":
			route = Magic.new()
		_:
			push_error("Escolha --family=world, places ou magic.")
			get_tree().quit(2)
			return
	seed(7)
	root.add_child(route)
	# A aplicação já inicializou suas opções ao entrar na árvore; só destampar a medição.
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
