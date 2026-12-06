extends Node3D
## Prints, vídeo e medida de fps do mundo gerado (features/wilds), sem jogador no controle.
## Argumentos (depois de --): [--seed=N] [--max-quality]
## [--view=spawn|river|source|rapids|lake|forest|highland|horizon|sky|closeup|animals|aerial]
## [--eye=x,z,altura sobre o chão,giro,inclinação (graus)] [--time-of-day=0.25]
## [--shot-out=<png>] tira o print quando o mundo em volta termina de carregar;
## [--pan=segundos] gira devagar na vista e fecha; CUT <quadro> marca onde o mundo assentou
## (o vídeo é cortado ali); [--flight=segundos] voa pelos pontos de interesse e fecha
## (gravar com tools_src/record.sh);
## [--water-demo=hits|debris|crater|blast|none] [--demo-distance=m] [--demo-eye-height=m]
## [--demo-pitch=graus] (WaterDemo);
## [--bench=segundos] faz o mesmo voo em tempo real e imprime fps médio, pior quadro,
## quadros abaixo de 60 fps e a velocidade do voo (m/s); com --stand mede parado na --view;
## [--hide-water] esconde rios e lagos antes da medida (custo da água: rodar com e sem);
## [--far-water-only] toda a água com o material de longe, para comparar com a de perto.

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const HEADLESS_DISPLAY: String = "headless"
const SETTLE_SECONDS: float = 1.5
## Quadro abaixo de 60 fps conta como lento na medida.
const SLOW_FRAME_SECONDS: float = 1.0 / 60.0
const EYE_HEIGHT: float = 1.7
const FLIGHT_HEIGHT: float = 24.0
const FLIGHT_LOOK_AHEAD: float = 30.0
const FLIGHT_PITCH: float = -0.4
const SEARCH_ATTEMPTS: int = 900
const SEARCH_STEP: float = 22.0
const SEARCH_TURN: float = 2.4
const RIVER_REGIONS_SIDE: int = 3
const PAN_TURN: float = 0.3
const AERIAL_HEIGHT: float = 130.0
const AERIAL_BACK: float = 150.0
## Gráficos no máximo (--max-quality), como nas gravações de divulgação.
const MAX_QUALITY: Dictionary[GameSettings.Setting, int] = {
	GameSettings.Setting.MSAA: 3,
	GameSettings.Setting.SCREEN_SPACE_AA: 2,
	GameSettings.Setting.SHADOWS: 3,
	GameSettings.Setting.AMBIENT_OCCLUSION: 1,
	GameSettings.Setting.INDIRECT_LIGHT: 1,
	GameSettings.Setting.GLOW: 1,
}
const HERD_ATTEMPTS: int = 60
const HERD_MIN_SIZE: int = 3

var _arguments: Dictionary[String, String] = {}
var _views: Dictionary[String, Transform3D] = {}
var _route: Curve3D = Curve3D.new()
var _flight_seconds: float = 0.0
var _flown_seconds: float = 0.0
var _frames: int = 0
var _worst_seconds: float = 0.0
var _slow_frames: int = 0
var _cpu_milliseconds: float = 0.0
var _gpu_samples: PackedFloat64Array = PackedFloat64Array()
var _is_flying: bool = false

@onready var _wilds: Wilds = $Wilds
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)
	_read_arguments()
	_wilds.show_scenery()
	_find_views(_wilds.streamer.terrain)
	_camera.far = OpenWorld.CAMERA_FAR
	_camera.global_transform = _views[_arguments.get("--view", "spawn")]
	_print_view()
	_camera.make_current()
	_wilds.streamer.focus = _camera

	if _arguments.has("--eye"):
		_camera.global_transform = _eye_from_argument(_arguments["--eye"])

	if _arguments.has("--time-of-day"):
		_wilds.set_time_of_day(_arguments["--time-of-day"].to_float())

	if _arguments.has("--max-quality"):
		_use_max_quality.call_deferred()

	_run.call_deferred()


func _process(delta: float) -> void:
	var viewport: RID = get_viewport().get_viewport_rid()

	if not _is_flying:
		return

	_flown_seconds += delta
	_frames += 1
	_worst_seconds = maxf(_worst_seconds, delta)
	_slow_frames += int(delta > SLOW_FRAME_SECONDS)
	_cpu_milliseconds += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	_gpu_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))

	if not _arguments.has("--stand"):
		_fly_to(_flown_seconds / _flight_seconds)


func _use_max_quality() -> void:
	for setting in MAX_QUALITY:
		GameSettings.choose(setting, MAX_QUALITY[setting])


func _read_arguments() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.split("=", true, 1)

		_arguments[parts[0]] = parts[1] if parts.size() > 1 else ""


func _run() -> void:
	await _wait_until_settled()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

	print("CUT ", Engine.get_process_frames())

	if _arguments.has("--water-demo"):
		await WaterDemo.run(_arguments["--water-demo"], _wilds.open_world(), _camera, _arguments)

	if _arguments.has("--pan"):
		await _pan(_arguments["--pan"].to_float())

	if _arguments.has("--hide-water"):
		_hide_water()

	if _arguments.has("--far-water-only"):
		_show_far_water_only()

	if _arguments.has("--flight") or _arguments.has("--bench"):
		await _fly(_arguments.get("--flight", _arguments.get("--bench", "30")).to_float())

	if _arguments.has("--bench"):
		_print_bench()

	if _arguments.has("--shot-out"):
		await _save_shot(_arguments["--shot-out"])

	get_tree().quit()


## Onde a vista fica, no formato do play_bench (--start=x,z --heading=graus), para medir ali.
func _print_view() -> void:
	var eye: Transform3D = _camera.global_transform
	var heading: float = rad_to_deg(eye.basis.get_euler().y)

	print("BENCH view --start=%.0f,%.0f --heading=%.0f" % [eye.origin.x, eye.origin.z, heading])


func _show_far_water_only() -> void:
	for water: Node in find_children("Water*", "MeshInstance3D", true, false):
		var is_far: bool = water.name == "WaterFar"

		(water as MeshInstance3D).visible = is_far
		(water as MeshInstance3D).visibility_range_begin = 0.0


func _hide_water() -> void:
	var waters: Array[Node] = find_children("Water*", "MeshInstance3D", true, false)

	for water in waters:
		(water as MeshInstance3D).visible = false

	print("BENCH water hidden: %d meshes" % waters.size())


func _print_bench() -> void:
	var triangles: int = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
	)
	var calls: int = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	)

	_gpu_samples.sort()
	print(
		(
			"BENCH wilds %s fps=%.1f cpu_ms=%.2f gpu_med_ms=%.2f worst_ms=%.1f slow_frames=%d"
			% [
				_arguments.get("--view", "spawn") if _arguments.has("--stand") else "flight",
				_frames / _flown_seconds,
				_cpu_milliseconds / _frames,
				_gpu_samples[_gpu_samples.size() / 2],
				_worst_seconds * 1000.0,
				_slow_frames,
			]
		),
		(
			" speed_ms=%.1f calls=%d tris_m=%.2f chunks=%d"
			% [
				0.0 if _arguments.has("--stand") else _route.get_baked_length() / _flown_seconds,
				calls,
				triangles / 1000000.0,
				_wilds.streamer.loaded_chunk_count(),
			]
		)
	)


func _wait_until_settled() -> void:
	while not _wilds.is_settled():
		await get_tree().process_frame

	await get_tree().create_timer(SETTLE_SECONDS).timeout


func _fly(seconds: float) -> void:
	_flight_seconds = seconds
	_is_flying = true

	await get_tree().create_timer(seconds).timeout

	_is_flying = false


## Gira devagar a câmera parada na vista (cena de vídeo).
func _pan(seconds: float) -> void:
	var turn: Tween = create_tween()

	turn.tween_property(_camera, "rotation:y", _camera.rotation.y + PAN_TURN, seconds)

	await turn.finished


func _fly_to(share: float) -> void:
	var length: float = _route.get_baked_length()
	var at: Vector3 = _route.sample_baked(clampf(share, 0.0, 1.0) * length)
	var ahead: Vector3 = _route.sample_baked(minf(share * length + FLIGHT_LOOK_AHEAD, length))
	var ground: float = _wilds.streamer.height_at(at.x, at.z)

	if is_nan(ground):
		ground = _wilds.streamer.terrain.raw_height(at.x, at.z)

	at.y = maxf(at.y, ground + FLIGHT_HEIGHT * 0.5)
	_camera.global_position = _camera.global_position.lerp(at, 0.2)

	if ahead.distance_squared_to(at) > 1.0:
		_camera.look_at(Vector3(ahead.x, _camera.global_position.y, ahead.z))
		_camera.rotate_object_local(Vector3.RIGHT, FLIGHT_PITCH)


func _save_shot(path: String) -> void:
	var image: Image

	if DisplayServer.get_name() == HEADLESS_DISPLAY:
		print("SHOT skipped (headless)")

		return

	await RenderingServer.frame_post_draw

	image = get_viewport().get_texture().get_image()
	image.save_png(path)
	print("SHOT ", path, " fps=", Engine.get_frames_per_second())


## Acha no relevo os pontos de interesse (antes de qualquer pedaço ser calculado em outra
## thread) e monta a rota do voo por eles.
func _find_views(terrain: WildsTerrain) -> void:
	var spawn: Vector3 = Wilds.find_spawn(terrain)
	var river: PackedVector3Array = _nearest_river(terrain, spawn)
	@warning_ignore("integer_division")
	var bend: Vector3 = river[river.size() / 2]
	var downstream: Vector3 = river[mini(river.size() / 2 + 6, river.size() - 1)]
	var mouth: Vector3 = river[river.size() - 1]
	var forest: Vector3 = _search(terrain, spawn, _is_deep_forest)
	var highland: Vector3 = _search(terrain, spawn, _is_highland)
	var herd: Vector3 = _nearest_herd(terrain, spawn)
	var stops: Array[Vector3] = [spawn, herd, bend, mouth, forest, highland]

	_views["spawn"] = _eye_at(terrain, spawn + Vector3(6.0, 0.0, 6.0), spawn, 2.4)
	_views["river"] = _eye_at(
		terrain, bend + (bend - downstream).normalized() * 12.0, downstream, 3.0
	)
	_views["source"] = _eye_at(terrain, river[4], river[0], 2.6)
	_views["rapids"] = _eye_at(
		terrain, river[_steepest_step(river) + 4], river[_steepest_step(river)], 3.0
	)
	_views["lake"] = _eye_at(terrain, mouth + (bend - mouth).normalized() * 70.0, mouth, 16.0)
	_views["forest"] = _eye_at(terrain, forest, forest + (forest - spawn), EYE_HEIGHT)
	_views["highland"] = _eye_at(terrain, highland, spawn, 14.0)
	_views["horizon"] = _eye_at(terrain, spawn, highland, 40.0)
	_views["sky"] = _sky_view(terrain, spawn)
	_views["closeup"] = _closeup_view(terrain, spawn)
	_views["aerial"] = (
		Transform3D(Basis.IDENTITY, spawn + Vector3(AERIAL_BACK, AERIAL_HEIGHT, AERIAL_BACK))
		. looking_at(spawn)
	)
	_views["animals"] = _eye_at(terrain, herd + Vector3(9.0, 0.0, 7.0), herd, 2.2)

	for stop in stops:
		_route.add_point(Vector3(stop.x, terrain.height_at(stop.x, stop.z) + FLIGHT_HEIGHT, stop.z))


## O nó do rio de onde o leito mais cai até o seguinte (a corredeira).
func _steepest_step(river: PackedVector3Array) -> int:
	var steepest: int = 0

	for step in river.size() - 5:
		if river[step].y - river[step + 1].y > river[steepest].y - river[steepest + 1].y:
			steepest = step

	return steepest


func _eye_at(terrain: WildsTerrain, from: Vector3, towards: Vector3, lift: float) -> Transform3D:
	var eye: Vector3 = Vector3(from.x, terrain.height_at(from.x, from.z) + lift, from.z)
	var target: Vector3 = Vector3(towards.x, eye.y - lift * 0.3, towards.z)

	return Transform3D(Basis.IDENTITY, eye).looking_at(target)


## Vista voltada para o sol e as nuvens, mostrando prado, serras na névoa e o céu em cima.
func _sky_view(terrain: WildsTerrain, spawn: Vector3) -> Transform3D:
	var day_time: float = _arguments.get("--time-of-day", "0.2").to_float()
	var sun_dir: Vector3 = SkyClock.sun_direction(day_time)
	var horizontal: Vector2 = Vector2(sun_dir.x, sun_dir.z)
	var look_xz: Vector2 = (
		horizontal.normalized() if horizontal.length() > 0.01 else Vector2(0.4, 0.9)
	)
	var eye: Vector3 = Vector3(spawn.x, terrain.height_at(spawn.x, spawn.z) + 2.4, spawn.z)
	var target: Vector3 = eye + Vector3(look_xz.x, 0.32, look_xz.y) * 100.0

	return Transform3D(Basis.IDENTITY, eye).looking_at(target)


## Vista de perto (~1,2 m de altura) olhando uma mancha de flores a 3 m de distância.
func _closeup_view(terrain: WildsTerrain, spawn: Vector3) -> Transform3D:
	var grass: WildsGrass = _wilds.open_world().grass
	var patch_spot: Vector3 = _find_flower_patch(terrain, grass, spawn)
	var eye_offset: Vector3 = Vector3(2.1, 0.0, 2.1)
	var eye_x: float = patch_spot.x + eye_offset.x
	var eye_z: float = patch_spot.z + eye_offset.z
	var eye: Vector3 = Vector3(eye_x, terrain.height_at(eye_x, eye_z) + 1.2, eye_z)
	var target: Vector3 = Vector3(
		patch_spot.x, terrain.height_at(patch_spot.x, patch_spot.z) + 0.42, patch_spot.z
	)

	return Transform3D(Basis.IDENTITY, eye).looking_at(target)


func _find_flower_patch(terrain: WildsTerrain, grass: WildsGrass, origin: Vector3) -> Vector3:
	var fallback: Vector3 = origin

	for attempt in SEARCH_ATTEMPTS:
		var step: Vector2 = Vector2.from_angle(attempt * SEARCH_TURN) * sqrt(attempt) * 5.0
		var spot: Vector2 = Vector2(origin.x, origin.z) + step
		var is_flat: bool = terrain.normal_at(spot.x, spot.y).y >= 0.9
		var is_dry: bool = terrain.water_level_at(spot.x, spot.y) == WildsRivers.NO_WATER
		var is_meadow: bool = terrain.biome_at(spot.x, spot.y) == WildsTerrain.Biome.MEADOW
		var is_patch: bool = grass.fields.is_in_flower_patch(spot.x, spot.y)

		if not (is_flat and is_dry and is_meadow and is_patch):
			continue

		fallback = Vector3(spot.x, 0.0, spot.y)

		if grass.fields.field_kind_at(spot.x, spot.y) == WildsFlowerFields.FieldKind.MIXED:
			return fallback

	return fallback


func _eye_from_argument(text: String) -> Transform3D:
	var numbers: PackedFloat64Array = text.split_floats(",")
	var ground: float = _wilds.streamer.terrain.height_at(numbers[0], numbers[1])
	var turn: Basis = Basis.from_euler(Vector3(deg_to_rad(numbers[4]), deg_to_rad(numbers[3]), 0.0))

	return Transform3D(turn, Vector3(numbers[0], ground + numbers[2], numbers[1]))


func _nearest_river(terrain: WildsTerrain, from: Vector3) -> PackedVector3Array:
	var home: Vector2i = terrain.rivers.region_of(Vector2(from.x, from.z))
	var rivers: Array = []
	var nearest: PackedVector3Array = PackedVector3Array([from, from])
	var nearest_distance: float = INF

	for offset in RIVER_REGIONS_SIDE * RIVER_REGIONS_SIDE:
		@warning_ignore("integer_division")
		var step: Vector2i = Vector2i(offset % RIVER_REGIONS_SIDE, offset / RIVER_REGIONS_SIDE)

		rivers.append_array(terrain.rivers.rivers_of_region(home + step - Vector2i.ONE))

	for river: PackedVector3Array in rivers:
		@warning_ignore("integer_division")
		var distance: float = river[river.size() / 2].distance_to(from)

		if distance < nearest_distance:
			nearest = river
			nearest_distance = distance

	return nearest


## Ponto do primeiro rebanho achado nos pedaços em volta do nascimento (em espiral).
func _nearest_herd(terrain: WildsTerrain, from: Vector3) -> Vector3:
	var home: Vector2i = WildsChunk.coords_of(from.x, from.z)
	var herd: Vector3 = from

	for attempt in HERD_ATTEMPTS:
		var step: Vector2 = Vector2.from_angle(attempt * SEARCH_TURN) * sqrt(attempt)
		var chunk: WildsChunk = WildsChunkBuilder.build(terrain, home + Vector2i(step.round()))

		if chunk.animal_spots.size() >= HERD_MIN_SIZE:
			herd = chunk.animal_spots[0]

			break

	return herd


func _search(terrain: WildsTerrain, from: Vector3, is_wanted: Callable) -> Vector3:
	var spot: Vector2 = Vector2(from.x, from.z)

	for attempt in SEARCH_ATTEMPTS:
		spot = (
			Vector2(from.x, from.z)
			+ Vector2.from_angle(attempt * SEARCH_TURN) * sqrt(attempt) * SEARCH_STEP
		)

		if is_wanted.call(terrain, spot):
			break

	return Vector3(spot.x, 0.0, spot.y)


func _is_deep_forest(terrain: WildsTerrain, spot: Vector2) -> bool:
	return (
		terrain.forest_share(spot.x, spot.y) > 0.95
		and terrain.highland_share(spot.x, spot.y) < 0.05
	)


func _is_highland(terrain: WildsTerrain, spot: Vector2) -> bool:
	return terrain.highland_share(spot.x, spot.y) > 0.9
