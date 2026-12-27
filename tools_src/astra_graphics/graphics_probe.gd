extends SceneTree
## Independent QA runner; starts the repository's actual capture/benchmark scene unchanged.
## GPU counters are engine allocations, not a substitute for the OS's VRAM residency.
const MAP_POSES := {
	"near": [Vector3(-904, 89, -62), Vector3(-783, 44, -100)],
	"far": [Vector3(-1030, 184, -72), Vector3(-795, 65, -100)],
	"wide": [Vector3(-1030, 184, -72), Vector3(-795, 110, -100)],
}

var _last_sample: int = -1000
var _peak_video: int = 0
var _peak_tex: int = 0
var _peak_buffer: int = 0
var _samples: int = 0
var _shot_path: String = ""
var _pose_at: float = -1.0
var _last_camera: Dictionary = {}
var _map_pose: String = ""


func _initialize() -> void:
	call_deferred("_start")


func _start() -> void:
	var scene_path: String = ""
	seed(20261128)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shot-out="):
			_shot_path = arg.trim_prefix("--shot-out=")
		if arg.begins_with("--qa-pose-at="):
			_pose_at = arg.trim_prefix("--qa-pose-at=").to_float()
		if arg.begins_with("--qa-map-pose="):
			_map_pose = arg.trim_prefix("--qa-map-pose=")
		if arg.begins_with("--qa-scene="):
			scene_path = arg.trim_prefix("--qa-scene=")
	if (
		scene_path
		not in [
			"res://tests/shots/hub_shots.tscn",
			"res://tests/shots/wilds_shots.tscn",
			"res://tests/shots/fps_bench.tscn",
			"res://tests/shots/play_bench.tscn",
			"res://tests/shots/world_lock_shots.tscn"
		]
	):
		push_error("QA: missing or invalid scene")
		quit(2)
		return
	if not _map_pose.is_empty():
		if not MAP_POSES.has(_map_pose) or scene_path != "res://tests/shots/wilds_shots.tscn":
			push_error("QA: invalid fixed lagoon camera or scene")
			quit(2)
			return
		scene_changed.connect(_apply_map_pose, CONNECT_ONE_SHOT)
	var device: String = RenderingServer.get_video_adapter_name()
	print(
		"QA_DEVICE ",
		JSON.stringify(
			{
				"device": device,
				"renderer": RenderingServer.get_current_rendering_method(),
				"driver": RenderingServer.get_current_rendering_driver_name(),
				"display": DisplayServer.get_name()
			}
		)
	)
	if DisplayServer.get_name() == "headless" or RenderingServer.get_rendering_device() == null:
		push_error("QA: no drawable native Forward+ device; no proof generated")
		quit(3)
		return
	RenderingServer.frame_post_draw.connect(_sample)
	var result: Error = change_scene_to_file(scene_path)
	if result != OK:
		push_error("QA: scene load failed: " + error_string(result))
		quit(4)


func _apply_map_pose() -> void:
	var camera := root.get_camera_3d()
	if camera == null or not current_scene.is_ancestor_of(camera):
		push_error("QA: no current Wilds capture camera for the lagoon")
		quit(5)
		return
	camera.global_position = MAP_POSES[_map_pose][0]
	camera.look_at(MAP_POSES[_map_pose][1], Vector3.UP)
	camera.fov = 53.0


func _sample() -> void:
	if (
		current_scene != null
		and _pose_at >= 0.0
		and current_scene.scene_file_path == "res://tests/shots/world_lock_shots.tscn"
		and float(current_scene.get(&"_seconds")) >= _pose_at
	):
		if _shot_path.is_empty() or root.get_texture().get_image().save_png(_shot_path) != OK:
			push_error("QA: could not save actual game frame")
			quit(5)
		_pose_at = -1.0
	var t: int = Time.get_ticks_msec()
	if t - _last_sample < 500:
		return
	var camera: Camera3D = root.get_camera_3d()
	if camera != null:
		_last_camera = {
			"map_pose": _map_pose,
			"position": var_to_str(camera.global_position),
			"rotation_rad": var_to_str(camera.global_rotation),
			"fov": camera.fov,
			"viewport": var_to_str(root.get_visible_rect().size),
			"scale_3d": root.scaling_3d_scale,
			"taa": root.use_taa,
			"msaa": root.msaa_3d,
			"ssaa": root.screen_space_aa,
			"fps_cap": Engine.max_fps
		}
	_last_sample = t
	_samples += 1
	_peak_video = maxi(
		_peak_video,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	)
	_peak_tex = maxi(
		_peak_tex,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	)
	_peak_buffer = maxi(
		_peak_buffer,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)
	)


func _finalize() -> void:
	if not _last_camera.is_empty():
		print("QA_POSE ", JSON.stringify(_last_camera))
	print(
		"QA_MEM ",
		JSON.stringify(
			{
				"samples": _samples,
				"peak_engine_vram_bytes": _peak_video,
				"peak_texture_bytes": _peak_tex,
				"peak_buffer_bytes": _peak_buffer,
				"sample_interval_ms": 500
			}
		)
	)
