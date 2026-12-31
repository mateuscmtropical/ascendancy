extends RefCounted

static func sample(node: Node, player: Node3D, stage: String, seconds: float, turn: Callable) -> void:
	var view := node.get_viewport()
	var clock := RenderClock.new(view.get_viewport_rid())
	var frames := PackedInt64Array()
	var gpu := PackedFloat64Array()
	var cpu := PackedFloat64Array()
	var vram := PackedInt64Array()
	# Ignorar preenchimento inicial dos contadores de GPU e o tempo desde o carregamento.
	for frame in 4:
		clock.tick()
		await RenderingServer.frame_post_draw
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
		"max_fps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode(),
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
