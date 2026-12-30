class_name WildsTrails
extends WildsRoadMap
## As estradas que ligam os lugares do andar, medidas numa grade de 5 m do mundo inteiro. Sai pronta
## do disco: o traçado é world/floors/floorN_roads.json (tools_src/plan_roads.py, ou a mão) e
## tools_src/bake_trails.gd mede as duas imagens. Uma imagem é do shader e do que nasce no chão:
## R = metros do meio da pista para o lado, G = metros até a borda, B = meia largura. A outra é o
## nível da estrada, que o WildsTerrain usa para aplainar o chão debaixo dela.
##
## A pista da Old Barrow (meia largura de BARROW_HALF para cima) são duas faixas de terra socada
## pelas patas com relva no meio; as outras são uma pista só, com sulcos de roda.

const TRAIL_CELL: float = 5.0
const SIDE_STEP: float = 0.2
const SIDE_ZERO: float = 127.5
const EDGE_STEP: float = 0.12
const EDGE_LOW: float = -9.0
const HALF_STEP: float = 0.1
## Daqui para fora não há estrada (a grade guarda até EDGE_LOW + 255 * EDGE_STEP).
const EDGE_FAR: float = 20.0
const NOTHING_NEAR: int = 255
## Perto da pista a borda sai do lado, que é reto; a guardada tem quina no meio da estrada. Ela
## erra no máximo meia casa, e segura o risco falso onde duas estradas se encontram.
const EDGE_ERROR: float = TRAIL_CELL * 0.5
const NEAR_EDGE: float = 4.0
const BARROW_HALF: float = 6.0
## Meia largura da relva que sobra entre as duas faixas da pista da Old Barrow.
const BARROW_MEDIAN: float = 2.6
## O casco dela passa do leito: árvore só nasce esta folga além da margem das outras estradas.
const BARROW_HEADROOM: float = 7.0
const TALL_MARGIN: float = 3.0
## O que o shader e a relva recebem no lugar dos metros desde a boca (WildsRoadMap): depois das
## lajes; a trilha estreita ainda ganha o fio de capim do meio.
const ALONG_BARROW: float = 30.0
const ALONG_ROAD: float = 100.0
const LEVEL_LOW: float = -64.0
const LEVEL_STEP: float = 1.0 / 128.0
## O chão tem o nível da estrada até SHOULDER metros da borda e volta ao natural em BLEND.
const SHOULDER: float = 1.0
const BLEND: float = 11.0
const TRAIL_MAP_GLOBAL: StringName = &"trail_map"
const TRAIL_RECT_GLOBAL: StringName = &"trail_rect"
const PATH: String = "res://world/floors/floor%d_%s"

static var _by_floor: Dictionary[int, WildsTrails] = {}

## A semente do relevo em que o nível foi medido: noutro mundo as estradas não valem.
var world_seed: int = 0
## Os caminhos traçados: {name, kind, half, points: PackedVector2Array}.
var roads: Array[Dictionary] = []
## As paradas da Old Barrow no laço dela: {name, x, z}, a de casa primeiro.
var halts: Array = []

var _cells: PackedByteArray
var _levels: PackedByteArray
var _side: int = 0


## As estradas do andar, ou null onde elas ainda não foram traçadas (ou a semente é outra).
static func of_floor(floor_number: int, seed_of_world: int) -> WildsTrails:
	if not _by_floor.has(floor_number):
		_by_floor[floor_number] = _load(floor_number)

	var found: WildsTrails = _by_floor[floor_number]

	return found if found != null and found.world_seed == seed_of_world else null


static func show_on_floor(trails: WildsTrails) -> void:
	var rect: Vector4 = Vector4.ZERO

	if trails != null:
		rect = Vector4(trails.area.position.x, trails.area.position.y, TRAIL_CELL, trails._side)

	RenderingServer.global_shader_parameter_set(
		TRAIL_MAP_GLOBAL, null if trails == null else trails.ground_texture()
	)
	RenderingServer.global_shader_parameter_set(TRAIL_RECT_GLOBAL, rect)


## x = metros até a borda do que é terra (negativo dentro), y = metros do meio para o lado, z = o
## tipo de pista (ALONG_...).
func spot_at(x: float, z: float) -> Vector3:
	var cell: Vector3 = _blended(x, z)
	var is_barrow: bool = cell.z >= BARROW_HALF
	var edge: float = cell.x

	if is_barrow:
		edge = maxf(edge, BARROW_MEDIAN - absf(cell.y))

	return Vector3(edge, cell.y, ALONG_BARROW if is_barrow else ALONG_ROAD)


## Metros até a borda de fora da pista (negativo dentro; a relva do meio conta como pista).
func edge_at(x: float, z: float) -> float:
	return _blended(x, z).x


func is_on_trail(x: float, z: float, extra_margin: float = 0.0) -> bool:
	var cell: Vector3 = _blended(x, z)
	var is_tall: bool = extra_margin >= TALL_MARGIN and cell.z >= BARROW_HALF

	return cell.x <= extra_margin + (BARROW_HEADROOM if is_tall else 0.0)


## O chão natural puxado para o nível da estrada que passa ali.
func graded(x: float, z: float, natural: float) -> float:
	var edge: float = edge_at(x, z)

	if edge >= BLEND:
		return natural

	return lerpf(level_at(x, z), natural, smoothstep(SHOULDER, BLEND, edge))


## O nível da estrada mais perto (só vale até BLEND metros da borda).
func level_at(x: float, z: float) -> float:
	var grid: Vector2 = _grid(x, z)
	var cell: Vector2i = Vector2i(grid.floor())
	var share: Vector2 = grid - Vector2(cell)

	return lerpf(
		lerpf(_level(cell), _level(cell + Vector2i.RIGHT), share.x),
		lerpf(_level(cell + Vector2i.DOWN), _level(cell + Vector2i.ONE), share.x),
		share.y
	)


## O caminho chamado road_name, ou vazio.
func points_of(road_name: String) -> PackedVector2Array:
	for road in roads:
		if road["name"] == road_name:
			return road["points"]

	return PackedVector2Array()


static func edge_from(stored_edge: float, side: float, half: float) -> float:
	if stored_edge >= NEAR_EDGE:
		return stored_edge

	return maxf(absf(side) - half, stored_edge - EDGE_ERROR)


## x = borda, y = lado, z = meia largura, entre as quatro casas em volta do ponto.
func _blended(x: float, z: float) -> Vector3:
	var grid: Vector2 = _grid(x, z)
	var cell: Vector2i = Vector2i(grid.floor())
	var share: Vector2 = grid - Vector2(cell)
	var mixed: Vector3

	if cell.x < 0 or cell.y < 0 or cell.x >= _side - 1 or cell.y >= _side - 1:
		return Vector3(EDGE_FAR, 0.0, 0.0)

	# Quase todo o mundo está longe de estrada: sem misturar as quatro casas.
	if _cells[(cell.y * _side + cell.x) * 3 + 1] == NOTHING_NEAR:
		return Vector3(EDGE_FAR, 0.0, 0.0)

	mixed = _raw(cell).lerp(_raw(cell + Vector2i.RIGHT), share.x).lerp(
		_raw(cell + Vector2i.DOWN).lerp(_raw(cell + Vector2i.ONE), share.x), share.y
	)

	return Vector3(edge_from(mixed.y, mixed.x, mixed.z), mixed.x, mixed.z)


func _grid(x: float, z: float) -> Vector2:
	return (Vector2(x, z) - area.position) / TRAIL_CELL


## x = lado, y = borda, z = meia largura guardados na casa.
func _raw(cell: Vector2i) -> Vector3:
	var at: int = (cell.y * _side + cell.x) * 3

	return Vector3(
		(_cells[at] - SIDE_ZERO) * SIDE_STEP,
		_cells[at + 1] * EDGE_STEP + EDGE_LOW,
		_cells[at + 2] * HALF_STEP
	)


func _level(cell: Vector2i) -> float:
	var at: int = (cell.y * _side + cell.x) * 2

	return (_levels[at] * 256 + _levels[at + 1]) * LEVEL_STEP + LEVEL_LOW


static func _load(floor_number: int) -> WildsTrails:
	var plan_path: String = PATH % [floor_number, "roads.json"]
	var trails: WildsTrails = WildsTrails.new()
	var plan: Dictionary

	if (
		not FileAccess.file_exists(plan_path)
		or not ResourceLoader.exists(_image_path(floor_number))
	):
		return null

	plan = JSON.parse_string(FileAccess.get_file_as_string(plan_path))
	trails.read_plan(plan)
	trails.use_images(load(_image_path(floor_number)), load(PATH % [floor_number, "levels.png"]))

	return trails


static func _image_path(floor_number: int) -> String:
	return PATH % [floor_number, "trails.png"]


func read_plan(plan: Dictionary) -> void:
	world_seed = int(plan["seed"])
	halts = plan.get("halts", [])

	for entry: Dictionary in plan["roads"]:
		var points: PackedVector2Array = PackedVector2Array()

		for point: Array in entry["points"]:
			points.append(ArchesGround.straightened(Vector2(point[0], point[1])))

		roads.append(
			{
				"name": entry["name"],
				"kind": entry["kind"],
				"half": float(plan["half_by_kind"][entry["kind"]]),
				"points": points
			}
		)


func use_images(trail_image: Image, level_image: Image) -> void:
	# O PNG só guarda duas cores acompanhadas da terceira.
	var levels: Image = level_image.duplicate()

	levels.convert(Image.FORMAT_RG8)
	image = trail_image
	_side = image.get_width()
	_cells = image.get_data()
	_levels = levels.get_data()
	area = Rect2(
		Vector2.ONE * -WildsTerrain.WORLD_HALF_SIZE, Vector2.ONE * (_side - 1) * TRAIL_CELL
	)
