extends RefCounted


class MemoryClock:
	extends RefCounted

	var bytes: int = 0

	func request() -> void:
		RenderingServer.call_on_render_thread(_read)

	func _read() -> void:
		bytes = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)


static func state_at(node: Node) -> Dictionary:
	var population: Dictionary = {}
	for creature in node.get_tree().get_nodes_in_group(Destruction.WORLD_IMPACT_GROUP):
		if creature is Creature:
			var species := str(creature.species)
			population[species] = population.get(species, 0) + 1
	var hub := node.get("_hub") as Hub
	var result := {"population_by_species": population}
	if is_instance_valid(hub) and is_instance_valid(hub._day_night):
		result["hour"] = hub._day_night.time_of_day()
		result["storm"] = hub._day_night.storm_amount
	if is_instance_valid(hub) and is_instance_valid(hub._streamer):
		result["loaded_chunks"] = hub._streamer.loaded_chunk_count()
	return result


## Só a captura reproduzível usa passo fixo. Nunca imprime ASC_STAGE ou valores de FPS.
static func capture(node: Node, stage: String, seconds: float, turn: Callable) -> void:
	var folder := String(node.get("_arguments").get("--visual-dir", ""))
	if folder.is_empty() or DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("Pasta da captura inválida")
		node.get_tree().quit(2)
		return
	var count := maxi(roundi(seconds * 60.0), 1)
	var shots: Array[int] = [floori(float(count) * 0.5)]
	# A primeira janela da explosão começa assim que a magia é solta no roteiro
	# padrão. Não perder o FX inicial, o meio e os rastros/terreno pós-impacto.
	if stage in ["corte", "bola_de_fogo", "explosao_carga", "explosao_estouro", "explosao_depois"]:
		for offset in [0, 14, 59, 119]:
			if offset < count and not offset in shots:
				shots.append(offset)
	for i in count:
		if turn.is_valid():
			turn.call(float(i) / count)
		await RenderingServer.frame_post_draw
		if absf(node.get_process_delta_time() - 1.0 / 60.0) > 0.0001:
			push_error("Captura rejeitada: delta não corresponde a passo fixo de 60.")
			node.get_tree().quit(2)
			return
		if i in shots:
			var view := node.get_viewport()
			var image := view.get_texture().get_image()
			var suffix := "%s_f%04d.png" % [stage, i + 1]
			if image == null or image.get_size() != Vector2i(1920, 1080) or image.save_png(folder.path_join(suffix)) != OK:
				push_error("Captura não produzida na resolução original: " + suffix)
				node.get_tree().quit(2)
				return
			print("ASC_VISUAL " + JSON.stringify({"stage": stage, "state": state_at(node), "frame": i + 1,
				"camera": str(view.get_camera_3d().global_transform), "delta": node.get_process_delta_time()}))

static func sample(node: Node, player: Node3D, stage: String, seconds: float, turn: Callable) -> void:
	var view := node.get_viewport()
	var clock := RenderClock.new(view.get_viewport_rid())
	var memory := MemoryClock.new()
	memory.request()
	var frames := PackedInt64Array()
	var gpu := PackedFloat64Array()
	var simulation_us := PackedFloat64Array()
	var cpu := PackedFloat64Array()
	var vram := PackedInt64Array()
	# Ignorar preenchimento inicial dos contadores de GPU e o tempo desde o carregamento.
	for frame in 4:
		clock.tick()
		await RenderingServer.frame_post_draw
	var state_start := state_at(node)
	var start_pos := player.global_position
	var start_camera := view.get_camera_3d().global_transform
	var first_tick := Engine.get_physics_frames()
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
		simulation_us.append(node.get_process_delta_time() * 1000000.0)
		previous = now
		elapsed = float(now - first) / 1000000.0
		gpu.append(clock.gpu_ms)
		cpu.append(clock.cpu_ms)
		clock.tick()
		if now >= next_memory:
			vram.append(memory.bytes)
			memory.request()
			next_memory = now + 250000
	var data := {
		"v": 1, "stage": stage, "seed": 7,
		"adapter": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"method": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"size": [view.size.x, view.size.y],
		"scale_3d": view.scaling_3d_scale, "msaa_3d": view.msaa_3d,
		"max_fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
		"ssaa": view.screen_space_aa, "taa": view.use_taa,
		"start_pos": [start_pos.x, start_pos.y, start_pos.z],
		"stop_pos": [player.global_position.x, player.global_position.y, player.global_position.z],
		"start_camera": str(start_camera), "stop_camera": str(view.get_camera_3d().global_transform),
		"ticks": Engine.get_physics_frames() - first_tick,
		"state_start": state_start, "state_stop": state_at(node),
		"wall_us": frames, "simulation_us": simulation_us, "gpu_ms": gpu, "draw_cpu_ms": cpu,
		"engine_vram_bytes": vram,
		"end_draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"end_primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		"end_node_count": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
	}
	print("ASC_STAGE " + JSON.stringify(data))
