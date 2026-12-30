extends "res://tests/shots/wilds_shots.gd"
## So nas copias de foto: varias vistas do mundo numa carga so. --tour=<json> --tag=<prefixo>.

func _run() -> void:
	var tour: Array = JSON.parse_string(FileAccess.get_file_as_string(_arguments["--tour"]))
	var terrain: WildsTerrain = _wilds.streamer.terrain
	var viewport: RID = get_viewport().get_viewport_rid()

	var sample_count: int = _arguments.get("--samples", "60").to_int()

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	for place: WildsPlace in terrain.clearing.pads.places:
		print("PLACE ", place.name, " ", place.center)
	for shot: Dictionary in tour:
		_wilds.set_time_of_day(shot["tod"])
		_wilds._day_night.time_scale = 0.0
		_arguments["--time-of-day"] = str(shot["tod"])
		if shot.has("look"):
			var at: Array = shot["look"]
			var eye: Vector3 = Vector3(at[0], terrain.height_at(at[0], at[1]) + at[2], at[1])
			var goal: Vector3 = Vector3(at[3], terrain.height_at(at[3], at[4]) + at[5], at[4])
			_camera.look_at_from_position(eye, goal)
		elif shot["view"] == "sky":
			_camera.global_transform = _sky_view(terrain, Wilds.find_spawn(terrain))
		else:
			_camera.global_transform = _views[shot["view"]]
		_camera.fov = shot.get("fov", 70.0)
		for frame in 10:
			await get_tree().process_frame
		var waited: int = Time.get_ticks_msec()
		while not _wilds.is_settled() and Time.get_ticks_msec() - waited < 60000:
			await get_tree().process_frame
		await get_tree().create_timer(3.0).timeout
		var samples: PackedFloat64Array = []
		for frame in sample_count:
			await get_tree().process_frame
			samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		samples.sort()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_arguments["--tag"], shot["name"]])
		print("SHOT %s gpu_ms=%.2f vram_mb=%d eye=%s" % [
			shot["name"], samples[sample_count / 2],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
			_camera.global_position,
		])
	print("TOURFIM")
	get_tree().quit()
