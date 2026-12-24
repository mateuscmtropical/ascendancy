extends SceneTree
## O que o pintor do mapa do andar (tools_src/paint_world_map.py) precisa saber do mundo, tirado
## direto do gerador: altura, mata, serra e água em grade, e as estradas, os lugares do plano, as
## paradas e os Arcos Longos. Não precisa de GPU.
## Uso: godot --headless --path . -s tools_src/world_map_data.gd -- --out=<pasta>

const HALF: float = 5000.0
## Metros por célula do relevo e da água (o rio é fino).
const CELL: float = 10.0
const WATER_CELL: float = 5.0

var _terrain: WildsTerrain
var _heights: PackedFloat32Array = PackedFloat32Array()
var _shares: PackedByteArray = PackedByteArray()
var _water: PackedByteArray = PackedByteArray()


func _initialize() -> void:
	var out: String = "user://"
	var side: int = int(HALF * 2.0 / CELL)
	var water_side: int = int(HALF * 2.0 / WATER_CELL)

	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")

	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	_heights.resize(side * side)
	_shares.resize(side * side * 2)
	_water.resize(water_side * water_side)
	_on_every_row(_read_row.bind(side), side)
	_on_every_row(_wet_row.bind(water_side), water_side)
	_store(out.path_join("height.f32"), _heights.to_byte_array())
	_store(out.path_join("shares.u8"), _shares)
	_store(out.path_join("water.u8"), _water)
	_store(out.path_join("plan.json"), JSON.stringify(_plan(side, water_side)).to_utf8_buffer())
	print("MAP DATA %d %d" % [side, water_side])
	quit()


func _on_every_row(work: Callable, rows: int) -> void:
	WorkerThreadPool.wait_for_group_task_completion(
		WorkerThreadPool.add_group_task(work, rows, -1, true)
	)


func _read_row(row: int, side: int) -> void:
	for column in side:
		var x: float = (column + 0.5) * CELL - HALF
		var z: float = (row + 0.5) * CELL - HALF
		var index: int = row * side + column

		_heights[index] = _terrain.height_at(x, z)
		_shares[index * 2] = int(clampf(_terrain.forest_share(x, z), 0.0, 1.0) * 255.0)
		_shares[index * 2 + 1] = int(clampf(_terrain.mountain_share(x, z), 0.0, 1.0) * 255.0)


func _wet_row(row: int, side: int) -> void:
	for column in side:
		var x: float = (column + 0.5) * WATER_CELL - HALF
		var z: float = (row + 0.5) * WATER_CELL - HALF

		_water[row * side + column] = 255 if _terrain.is_water_at(x, z) else 0


func _plan(side: int, water_side: int) -> Dictionary:
	var trails: WildsTrails = _terrain.clearing.trails
	var roads: Array = []
	var places: Array = []

	for road in trails.roads:
		var points: Array = []

		for point: Vector2 in road["points"]:
			points.append([point.x, point.y])

		roads.append({"name": road["name"], "kind": road["kind"], "points": points})

	for place in _terrain.clearing.pads.places:
		(
			places
			. append(
				{
					"name": place.name,
					"kind": WildsPlace.Kind.keys()[place.kind],
					"x": place.center.x,
					"z": place.center.y,
					"core": place.core_half,
				}
			)
		)

	return {
		"half": HALF,
		"side": side,
		"water_side": water_side,
		"roads": roads,
		"halts": trails.halts,
		"places": places,
	}


func _store(path: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)

	file.store_buffer(bytes)
