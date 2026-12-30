extends Node3D
## So nas copias de foto: varias cameras do hub_shots numa carga so. --cams=A@hora,B@hora --tag=

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var cams: String = ""
	var tag: String = ""
	var viewport: RID = get_viewport().get_viewport_rid()
	var sample_count: int = 60
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--cams="):
			cams = argument.trim_prefix("--cams=")
		if argument.begins_with("--samples="):
			sample_count = argument.trim_prefix("--samples=").to_int()
		if argument.begins_with("--tag="):
			tag = argument.trim_prefix("--tag=")
	var shots: Node = (load("res://tests/shots/hub_shots.tscn") as PackedScene).instantiate()
	shots.get_node("ShotCapture").free()
	add_child(shots)
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	for frame in 30:
		await get_tree().process_frame
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()
	var sky: Node = shots.find_child("DayNight", true, false)
	for entry in cams.split(","):
		var parts: PackedStringArray = entry.split("@")
		sky.set_time_of_day(parts[1].to_float())
		sky.time_scale = 0.0
		(shots.get_node(parts[0]) as Camera3D).make_current()
		await get_tree().create_timer(4.0).timeout
		(shots.get_node(parts[0]) as Camera3D).make_current()
		var samples: PackedFloat64Array = []
		for frame in sample_count:
			await get_tree().process_frame
			samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		samples.sort()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [tag, parts[0], parts[1]])
		print("SHOT %s %s gpu_ms=%.2f" % [parts[0], parts[1], samples[sample_count / 2]])
	print("TOURFIM")
	get_tree().quit()
