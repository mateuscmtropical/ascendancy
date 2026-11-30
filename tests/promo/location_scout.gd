extends Node
## Reconhecimento de lugares para vídeo: varre o terreno do mundo gerado em volta da vila, escolhe
## os melhores pontos de cada tipo (campo aberto, borda de mata, colina com vista, chão plano,
## beira d'água) e tira um print de cada, na altura dos olhos e de cima. Imprime "SPOT <tipo> x z
## altura". Rodar com tools_src/shot.sh res://tests/promo/location_scout.tscn <prefixo.png> ""
## (sai <prefixo>_<tipo>_<n>_<vista>.png).

const OFFSCREEN_POSITION: Vector2i = Vector2i(-20000, -20000)
const OUTPUT_ARGUMENT: String = "--shot-out="
const SEARCH_RADIUS: float = 420.0
const GRID_STEP: float = 12.0
const TOWN_KEEP_OUT: float = 115.0
const SPOTS_PER_KIND: int = 3
const SPOT_SPACING: float = 90.0
const STREAM_SECONDS: float = 3.5
const KINDS: Array[String] = [
	"meadow", "forest_edge", "hilltop", "arena", "waterside", "overlook", "stargaze"
]

@export var hub: Hub

var _terrain: WildsTerrain
var _camera: Camera3D = Camera3D.new()
var _prefix: String = "user://scout.png"


func _ready() -> void:
	DisplayServer.window_set_position(OFFSCREEN_POSITION)

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(OUTPUT_ARGUMENT):
			_prefix = argument.trim_prefix(OUTPUT_ARGUMENT)

	hub.show_scenery()
	hub.set_time_of_day(0.38)
	_camera.fov = 55.0
	hub.add_child(_camera)
	_camera.make_current()
	_terrain = (hub.get_node("WildsStreamer") as WildsStreamer).terrain
	await _shoot_all(_pick_spots())
	get_tree().quit()


func _pick_spots() -> Array[Dictionary]:
	var scored: Dictionary[String, Array] = {}
	var cells: int = int(SEARCH_RADIUS * 2.0 / GRID_STEP)

	for kind in KINDS:
		scored[kind] = []

	for cell in cells * cells:
		var point: Vector2 = Vector2(
			-SEARCH_RADIUS + (cell % cells) * GRID_STEP, -SEARCH_RADIUS + (cell / cells) * GRID_STEP
		)

		if point.length() < TOWN_KEEP_OUT or _terrain.is_water_at(point.x, point.y):
			continue

		_score_point(point, scored)

	return _best_spots(scored)


func _score_point(point: Vector2, scored: Dictionary[String, Array]) -> void:
	var height: float = _terrain.height_at(point.x, point.y)
	var slope: float = 1.0 - _terrain.normal_at(point.x, point.y).y
	var forest: float = _terrain.forest_share(point.x, point.y)
	var rise: float = height - _ring_height(point, 40.0)
	var water_near: float = float(_water_within(point, 25.0))
	var flat: float = (
		1.0 - clampf(slope * 8.0, 0.0, 1.0) - _terrain.mountain_share(point.x, point.y)
	)
	var scores: Dictionary[String, float] = {
		"meadow": flat * 1.5 - absf(forest - 0.15) * 3.0 + rise * 0.05,
		"forest_edge": 1.0 - absf(forest - 0.45) * 3.0 + flat * 0.5,
		"hilltop": rise * 0.15 + flat * 0.5 - forest,
		"arena": flat * 2.0 - forest * 3.0,
		"waterside": water_near * 2.0 + flat - forest,
		"overlook": rise * 0.2 + flat - forest * 3.0 - _forest_ring(point, 70.0) * 4.0,
		"stargaze": rise * 0.1 + flat - forest * 4.0 - _forest_ring(point, 30.0) * 4.0,
	}

	for kind in KINDS:
		scored[kind].append([scores[kind], point, height])


func _best_spots(scored: Dictionary[String, Array]) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []

	for kind in KINDS:
		var ranked: Array = scored[kind]

		ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		spots.append_array(_spread(kind, ranked))

	return spots


## Os melhores de um tipo, longe uns dos outros.
func _spread(kind: String, ranked: Array) -> Array[Dictionary]:
	var chosen: Array[Dictionary] = []

	for entry in ranked:
		var point: Vector2 = entry[1]
		var is_far: bool = chosen.all(
			func(spot: Dictionary) -> bool:
				return (spot.point as Vector2).distance_to(point) > SPOT_SPACING
		)

		if is_far and chosen.size() < SPOTS_PER_KIND:
			chosen.append(
				{"kind": kind, "point": point, "height": entry[2], "index": chosen.size()}
			)

	return chosen


func _ring_height(point: Vector2, radius: float) -> float:
	var total: float = 0.0

	for step in 8:
		var around: Vector2 = point + Vector2.from_angle(step * TAU / 8.0) * radius

		total += _terrain.height_at(around.x, around.y)

	return total / 8.0


## Mata média num anel em volta (o que entraria no quadro atrás ou na frente dela).
func _forest_ring(point: Vector2, radius: float) -> float:
	var total: float = 0.0

	for step in 8:
		var around: Vector2 = point + Vector2.from_angle(step * TAU / 8.0) * radius

		total += _terrain.forest_share(around.x, around.y)

	return total / 8.0


func _water_within(point: Vector2, radius: float) -> bool:
	for step in 8:
		var around: Vector2 = point + Vector2.from_angle(step * TAU / 8.0) * radius

		if _terrain.is_water_at(around.x, around.y):
			return true

	return false


func _shoot_all(spots: Array[Dictionary]) -> void:
	for spot in spots:
		var point: Vector2 = spot.point
		var ground: Vector3 = Vector3(point.x, spot.height, point.y)
		var away: Vector3 = Vector3(point.x, 0.0, point.y).normalized()

		print("SPOT %s %.0f %.0f %.1f" % [spot.kind, point.x, point.y, spot.height])
		await _shoot(
			spot, "eye", ground + Vector3.UP * 1.7, ground + away * 30.0 + Vector3.UP * 1.0
		)
		await _shoot(spot, "high", ground - away * 30.0 + Vector3.UP * 22.0, ground)


func _shoot(spot: Dictionary, view: String, eye: Vector3, target: Vector3) -> void:
	var path: String = (
		"%s_%s_%d_%s.png" % [_prefix.trim_suffix(".png"), spot.kind, spot.index, view]
	)

	_camera.global_position = eye
	_camera.look_at(target)
	await get_tree().create_timer(STREAM_SECONDS).timeout

	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png(path)
