extends SceneTree
## Mede as estradas do andar (world/floors/floorN_roads.json) nas duas imagens que o WildsTrails lê:
## floorN_trails.png (lado, borda, meia largura) e floorN_levels.png (altura da estrada em 16 bits).
## O nível é o do relevo natural alisado ao longo do caminho, sem ladeira maior que MAX_SLOPE; onde
## um rio cruza, a estrada desce ao vau (WildsTerrain.FORD_DEPTH de água por cima dela), e onde ela
## encontra outra já medida (a ordem é a do json) chega ao nível dela em rampa, sem degrau.
## Uso: godot --headless --path . -s tools_src/bake_trails.gd -- [andar] [pasta de saída]

const STEP: float = 5.0
const REACH: float = 24.0
const SMOOTH_REACH: int = 6
const SMOOTH_PASSES: int = 3
## Ladeira maior (m por metro) das estradas; as trilhas de serra acompanham o morro, alisadas em
## poucos metros, senão a rampa vira trincheira.
const MAX_SLOPE: float = 0.16
const HILL_TRACKS: Array[String] = ["Woods Track"]
const HILL_SLOPE: float = 0.5
const HILL_REACH: int = 2
## Daqui para dentro da borda da outra estrada, o nível é o dela; a diferença some nesta ladeira.
const MEET_ROOM: float = 8.0
const MEET_SLOPE: float = 0.05
const LEVELS_TOP: float = 65535.0

var _side: int = int(WildsTerrain.WORLD_HALF_SIZE * 2.0 / WildsTrails.TRAIL_CELL) + 1
var _nearest: PackedFloat32Array = PackedFloat32Array()
var _sides: PackedFloat32Array = PackedFloat32Array()
var _halves: PackedFloat32Array = PackedFloat32Array()
var _levels: PackedFloat32Array = PackedFloat32Array()


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var number: int = int(arguments[0]) if arguments.size() > 0 else 1
	var folder: String = arguments[1] if arguments.size() > 1 else "res://world/floors"
	var plan_path: String = WildsTrails.PATH % [number, "roads.json"]
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(plan_path))
	var trails: WildsTrails = WildsTrails.new()
	var terrain: WildsTerrain = WildsTerrain.new(
		int(plan["seed"]), number - 1, WildsClearing.hub_default()
	)

	# O nível sai do relevo sem estrada nenhuma.
	terrain.clearing.trails = null
	trails.read_plan(plan)
	_nearest.resize(_side * _side)
	_nearest.fill(INF)
	_sides.resize(_side * _side)
	_halves.resize(_side * _side)
	_levels.resize(_side * _side)

	for road in trails.roads:
		_lay(road, terrain)

	_save(folder.path_join("floor%d_trails.png" % number), _trail_bytes(), Image.FORMAT_RGB8)
	_save(folder.path_join("floor%d_levels.png" % number), _level_bytes(), Image.FORMAT_RG8)
	quit()


func _lay(road: Dictionary, terrain: WildsTerrain) -> void:
	var points: PackedVector2Array = resampled(road["points"])
	var levels: PackedFloat32Array = _profile(points, terrain, road)
	var steepest: float = 0.0

	for index in points.size() - 1:
		_stamp(points[index], points[index + 1], levels[index], levels[index + 1], road["half"])
		steepest = maxf(steepest, absf(levels[index + 1] - levels[index]) / STEP)

	print("ROAD %s: %.0f m, ladeira maior %.2f" % [road["name"], points.size() * STEP, steepest])


## Pontos a cada STEP metros ao longo do caminho.
static func resampled(points: PackedVector2Array) -> PackedVector2Array:
	var curve: Curve2D = Curve2D.new()
	var found: PackedVector2Array = PackedVector2Array()

	for point in points:
		curve.add_point(point)

	for index in maxi(ceili(curve.get_baked_length() / STEP), 1) + 1:
		found.append(curve.sample_baked(index * STEP))

	return found


func _profile(
	points: PackedVector2Array, terrain: WildsTerrain, road: Dictionary
) -> PackedFloat32Array:
	var slope: float = MAX_SLOPE
	var reach: int = SMOOTH_REACH
	var levels: PackedFloat32Array = PackedFloat32Array()
	var fords: PackedFloat32Array = PackedFloat32Array()

	for point in points:
		var ground: float = terrain.height_at(point.x, point.y)
		var water: float = terrain.water_level_at(point.x, point.y)

		levels.append(ground)
		fords.append(water - WildsTerrain.FORD_DEPTH if water > ground else INF)

	if road["name"] in HILL_TRACKS:
		slope = HILL_SLOPE
		reach = HILL_REACH

	for _pass in SMOOTH_PASSES:
		levels = _smoothed(levels, reach)
		_hold_fords(levels, fords)

	_ease_slopes(levels, 1, slope)
	_ease_slopes(levels, -1, slope)
	_meet_laid_roads(points, levels, road["half"])

	return levels


## Move o perfil até o nível das estradas já na grade onde ele encosta nelas.
func _meet_laid_roads(points: PackedVector2Array, levels: PackedFloat32Array, half: float) -> void:
	var count: int = levels.size()
	var shifts: PackedFloat32Array = PackedFloat32Array()

	for index in count:
		var cell: Vector2i = Vector2i(
			(
				(
					(points[index] + Vector2.ONE * WildsTerrain.WORLD_HALF_SIZE)
					/ WildsTrails.TRAIL_CELL
				)
				. round()
			)
		)
		var at: int = cell.y * _side + cell.x

		shifts.append(_levels[at] - levels[index] if _nearest[at] < half + MEET_ROOM else INF)

	var ahead: PackedFloat32Array = _faded(shifts)

	shifts.reverse()

	var behind: PackedFloat32Array = _faded(shifts)

	for index in count:
		var back: float = behind[count - 1 - index]

		levels[index] += ahead[index] if absf(ahead[index]) > absf(back) else back


## A diferença de cada ponto (INF: nenhuma) levada adiante, sumindo a MEET_SLOPE.
static func _faded(shifts: PackedFloat32Array) -> PackedFloat32Array:
	var faded: PackedFloat32Array = PackedFloat32Array()
	var carried: float = 0.0

	for shift in shifts:
		carried = move_toward(carried, 0.0, MEET_SLOPE * STEP) if shift == INF else shift
		faded.append(carried)

	return faded


static func _smoothed(levels: PackedFloat32Array, most: int) -> PackedFloat32Array:
	var smooth: PackedFloat32Array = levels.duplicate()
	var total: float = 0.0
	var sums: PackedFloat32Array = PackedFloat32Array([0.0])

	for level in levels:
		total += level
		sums.append(total)

	for index in levels.size():
		var reach: int = mini(most, mini(index, levels.size() - 1 - index))

		smooth[index] = (sums[index + reach + 1] - sums[index - reach]) / (reach * 2 + 1)

	return smooth


static func _hold_fords(levels: PackedFloat32Array, fords: PackedFloat32Array) -> void:
	for index in levels.size():
		if fords[index] < INF:
			levels[index] = fords[index]


## Corta o morro que sobe mais que MAX_SLOPE, vindo de um lado (way 1) e do outro (-1).
static func _ease_slopes(levels: PackedFloat32Array, way: int, slope: float) -> void:
	var count: int = levels.size()
	var start: int = 0 if way > 0 else count - 1

	for step in count - 1:
		var here: int = start + step * way

		levels[here + way] = minf(levels[here + way], levels[here] + slope * STEP)


## Um trecho na grade: cada casa fica com a estrada de borda mais perto.
func _stamp(from: Vector2, to: Vector2, level_from: float, level_to: float, half: float) -> void:
	var corner: Vector2 = Vector2.ONE * -WildsTerrain.WORLD_HALF_SIZE
	var box: Rect2 = Rect2(from, Vector2.ZERO).expand(to).grow(REACH)
	var first: Vector2i = Vector2i(((box.position - corner) / WildsTrails.TRAIL_CELL).floor())
	var last: Vector2i = Vector2i(((box.end - corner) / WildsTrails.TRAIL_CELL).ceil())
	var along: Vector2 = to - from
	var span: Vector2i

	first = first.clampi(0, _side - 1)
	last = last.clampi(0, _side - 1)
	span = last - first + Vector2i.ONE

	for index in span.x * span.y:
		@warning_ignore("integer_division")
		var cell: Vector2i = first + Vector2i(index % span.x, index / span.x)
		var point: Vector2 = corner + Vector2(cell) * WildsTrails.TRAIL_CELL
		var share: float = clampf(
			(point - from).dot(along) / maxf(along.length_squared(), 0.001), 0.0, 1.0
		)
		var away: float = point.distance_to(from + along * share)
		var at: int = cell.y * _side + cell.x

		if away <= REACH and away - half < _nearest[at]:
			_nearest[at] = away - half
			_sides[at] = away * signf(along.cross(point - from))
			_halves[at] = half
			_levels[at] = lerpf(level_from, level_to, share)


func _trail_bytes() -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()

	bytes.resize(_nearest.size() * 3)

	for index in _nearest.size():
		var at: int = index * 3

		if _nearest[index] == INF:
			bytes[at] = int(WildsTrails.SIDE_ZERO)
			bytes[at + 1] = WildsTrails.NOTHING_NEAR

			continue

		bytes[at] = clampi(
			roundi(_sides[index] / WildsTrails.SIDE_STEP + WildsTrails.SIDE_ZERO), 0, 255
		)
		bytes[at + 1] = clampi(
			roundi((_nearest[index] - WildsTrails.EDGE_LOW) / WildsTrails.EDGE_STEP), 0, 254
		)
		bytes[at + 2] = roundi(_halves[index] / WildsTrails.HALF_STEP)

	return bytes


func _level_bytes() -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()

	bytes.resize(_levels.size() * 2)

	for index in _levels.size():
		var level: int = roundi(
			clampf(
				(_levels[index] - WildsTrails.LEVEL_LOW) / WildsTrails.LEVEL_STEP, 0.0, LEVELS_TOP
			)
		)

		bytes[index * 2] = level >> 8
		bytes[index * 2 + 1] = level & 255

	return bytes


func _save(path: String, bytes: PackedByteArray, format: Image.Format) -> void:
	var error: Error = Image.create_from_data(_side, _side, false, format, bytes).save_png(path)

	print("SAVED %s %s" % [path, error_string(error)])
