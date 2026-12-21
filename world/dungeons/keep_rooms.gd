class_name KeepRooms
extends RefCounted
## Ergue os cômodos de um KeepPlan com as peças de art/dungeons/keep_kit.glb: pisos, paredes em
## cada divisa sem passagem, parapeito onde se olha para baixo, o maciço debaixo do que é alto,
## escadas esticadas até o vão e cantos chanfrados. Nada é escrito por cômodo: sai tudo da planta.
## raise_room devolve as peças ([nome, Transform3D]) e as formas ([Shape3D, Transform3D]) de um.

const FLOORS: Dictionary[String, Array] = {
	"stone": ["keep_floor_a", "keep_floor_b", "keep_floor_c"],
	"water": ["keep_floor_a", "keep_floor_b", "keep_floor_c"],
	"wood": ["keep_plank"],
	"roof": ["keep_slate"],
}
const WALLS: Dictionary[String, Array] = {
	"wall": ["keep_wall_a", "keep_wall_a", "keep_wall_b"],
	"timber": ["keep_timber_a", "keep_timber_b"],
	"loft": ["keep_timber_up"],
	"parapet": ["keep_parapet"],
	"hall": ["hall_wall_plain", "hall_wall_b"],
	"footing": ["keep_footing"],
	"back": ["keep_footing"],
}
## Altura e espessura da parede para o corpo do herói. O parapeito passa do pulo dele (1,1 m).
const WALL_SIZES: Dictionary[String, Vector2] = {
	"wall": Vector2(3.4, 0.8),
	"timber": Vector2(3.2, 0.5),
	"loft": Vector2(3.2, 0.5),
	"parapet": Vector2(1.36, 0.6),
	"hall": Vector2(9.0, 1.2),
	"footing": Vector2(3.2, 0.4),
	"back": Vector2(3.2, 0.4),
}
const TILE: float = KeepPlan.TILE
const LEVEL: float = KeepPlan.LEVEL
const SLAB: float = 0.5
const HOLE_HALF: float = 1.5
## O canto chanfrado do kit olha para nordeste.
const CORNER_TURN: float = 135.0
const TORCH_EVERY: int = 6
const BANNER_EVERY: int = 9
const RACK_EVERY: int = 7
const RACK_SIZE: Vector3 = Vector3(1.8, 1.6, 0.5)
## Pátio: o cômodo de pedra com um retângulo deste lado ou mais. Tem muro de dois andares.
const YARD_SIDE: int = 4
const TORCH_HEIGHT: float = 1.9
const BANNER_HEIGHT: float = 2.9
const WALL_FACE: float = 0.4

var _plan: KeepPlan
## Quadrado do chão (coluna, fileira) -> os andares em que começa cada cômodo acima dele.
var _lows_by_column: Dictionary[Vector2i, Array] = {}
var _drawn_edges: Dictionary[Vector3i, bool] = {}
var _shapes: Dictionary[String, Shape3D] = {}
var _pieces: Array = []
var _solids: Array = []


func _init(plan: KeepPlan) -> void:
	_plan = plan

	for index in plan.rooms.size():
		_note_columns(plan.rooms[index])


func raise_room(room: Dictionary) -> Dictionary:
	_pieces = []
	_solids = []

	if KeepPlan.is_stairs(room):
		_raise_stairs(room)
	else:
		room["cells"].map(_lay_floor.bind(room))

		if room["kind"] == "wood":
			_roof_house(room)

	for index in room["cells"].size() * KeepPlan.SIDES.size():
		@warning_ignore("integer_division")
		var cell: Vector3i = room["cells"][index / KeepPlan.SIDES.size()]

		_close_edge(room, cell, KeepPlan.SIDES[index % KeepPlan.SIDES.size()])

	for cell: Vector3i in room["cells"].filter(
		func(one: Vector3i) -> bool: return one.y == room["low"]
	):
		range(_floor_below(cell), cell.y).map(_mass.bind(cell))

	if room.has("inlay"):
		_draw_inlay(room)

	return {"pieces": _pieces, "solids": _solids}


static func turn_to(side: Vector2) -> Basis:
	return Basis(Vector3.UP, atan2(side.x, side.y))


func _note_columns(room: Dictionary) -> void:
	for cell: Vector3i in room["cells"]:
		if cell.y == room["low"]:
			_lows_by_column.get_or_add(Vector2i(cell.x, cell.z), []).append(cell.y)


## Cheio: nenhum cômodo ali, mas há um em cima.
func _is_mass(cell: Vector3i) -> bool:
	return (
		cell.y >= 0
		and _plan.room_at(cell) == KeepPlan.NOBODY
		and _lows_by_column.get(Vector2i(cell.x, cell.z), []).any(
			func(low: int) -> bool: return low > cell.y
		)
	)


func _is_over_a_room(cell: Vector3i) -> bool:
	return _lows_by_column.get(Vector2i(cell.x, cell.z), []).any(
		func(low: int) -> bool: return low < cell.y
	)


## O primeiro andar cheio debaixo do quadrado: logo acima do cômodo de baixo, ou o chão.
func _floor_below(cell: Vector3i) -> int:
	var above_rooms: Array = range(1, cell.y + 1).filter(
		func(level: int) -> bool:
			return _plan.room_at(Vector3i(cell.x, level - 1, cell.z)) != KeepPlan.NOBODY
	)

	return maxi(_plan.ground_at(cell), 0 if above_rooms.is_empty() else above_rooms.back())


func _lay_floor(cell: Vector3i, room: Dictionary) -> void:
	var names: Array = FLOORS[room["kind"]]
	var draw: int = absi(hash(cell))
	@warning_ignore("integer_division")
	var quarter: Basis = Basis(Vector3.UP, (draw / 7) % 4 * PI * 0.5)
	var spot: Vector3 = KeepPlan.spot_of(cell)

	if _plan.cuts.has(cell):
		var corner: Transform3D = Transform3D(_corner_basis(_plan.cuts[cell]), spot)

		_pieces.append(["keep_floor_corner", corner])
		_solids.append([_corner_slab(), corner])
	elif _plan.holes.has(cell):
		_pieces.append(["keep_floor_hole", Transform3D(quarter, spot)])
		KeepPlan.SIDES.map(_lay_rim.bind(spot))
	else:
		# Tábuas e ardósias correm todas para o mesmo lado.
		_pieces.append(
			[
				names[draw % names.size()],
				Transform3D(quarter if names.size() > 1 else Basis(), spot)
			]
		)
		_solids.append(
			[
				_box("floor", Vector3(TILE, SLAB, TILE)),
				Transform3D(Basis(), spot + Vector3.DOWN * SLAB * 0.5)
			]
		)


func _lay_rim(side: Vector2i, spot: Vector3) -> void:
	var wide: float = TILE * 0.5 - HOLE_HALF
	var away: Vector3 = Vector3(side.x, 0.0, side.y) * (HOLE_HALF + wide * 0.5)

	_solids.append(
		[
			_box("rim", Vector3(TILE, SLAB, wide)),
			Transform3D(turn_to(side), spot + away + Vector3.DOWN * SLAB * 0.5)
		]
	)


func _close_edge(room: Dictionary, cell: Vector3i, side: Vector2i) -> void:
	var edge: Vector3i = KeepPlan.edge_of(cell, side)
	var next: int = _plan.room_at(KeepPlan.beside(cell, side))
	var where: Transform3D = _edge_place(cell, side)

	if _drawn_edges.has(edge) or (next != KeepPlan.NOBODY and _plan.rooms[next] == room):
		return

	_drawn_edges[edge] = true

	if _plan.open_edges.has(edge):
		if not _plan.gates.has(edge) and _is_house_door(room, next):
			_pieces.append(["keep_door", where])
		return

	var style: String = _style_of(room, cell, side)

	if style.is_empty():
		return

	if style == "back":
		# Para fora do vão, senão come o último degrau.
		where = where.translated_local(Vector3.BACK * WALL_FACE)

	if not _plan.cuts.has(cell):
		_put_wall(style, edge, where)
		_hang(style, edge, where)
		_heighten(style, room, cell, side)
	elif side.x != 0:
		_put_wall(style, edge, _corner_place(cell, _plan.cuts[cell]))


func _is_house_door(room: Dictionary, next: int) -> bool:
	var kinds: Array = [room["kind"], "" if next == KeepPlan.NOBODY else _plan.rooms[next]["kind"]]

	return "wood" in kinds and "stairs" not in kinds


## Que parede fecha a divisa ("" não precisa de nenhuma).
func _style_of(room: Dictionary, cell: Vector3i, side: Vector2i) -> String:
	var beyond: Vector3i = KeepPlan.beside(cell, side)
	var next: int = _plan.room_at(beyond)
	var other: Dictionary = {} if next == KeepPlan.NOBODY else _plan.rooms[next]

	if KeepPlan.is_stairs(room) and side in [room["down"], -room["down"]]:
		# Por cima do pé da escada não há o que fechar; as costas dela, só se dão para um cômodo.
		if side == room["down"] and cell.y > room["low"] and other.is_empty():
			return ""

		if side != room["down"] and cell.y < room["level"]:
			return "" if other.is_empty() else "back"

	if (
		_is_stairwell(room, cell)
		or (not other.is_empty() and _is_stairwell(other, cell))
		or (other.is_empty() and not _is_mass(beyond) and _looks_down(room, cell, beyond))
	):
		return "parapet"

	if room.has("walls") or other.has("walls"):
		return "hall"

	if "wood" not in [room["kind"], other.get("kind", "")]:
		return "wall"

	return "loft" if _is_over_a_house(cell) else "timber"


func _is_over_a_house(cell: Vector3i) -> bool:
	var below: int = _plan.room_at(cell + Vector3i.DOWN)

	return below != KeepPlan.NOBODY and _plan.rooms[below]["kind"] == "wood"


func _is_stairwell(room: Dictionary, cell: Vector3i) -> bool:
	return KeepPlan.is_stairs(room) and cell.y == room["level"]


## Telhado, passagem estreita e o que dá para um piso mais baixo têm parapeito; casa tem parede.
func _looks_down(room: Dictionary, cell: Vector3i, beyond: Vector3i) -> bool:
	if room["kind"] == "roof":
		return true

	if room["kind"] in ["wood", "stairs"] or room.has("walls"):
		return false

	return _is_over_a_room(beyond) or (room["kind"] == "stone" and _is_narrow(room, cell))


func _is_narrow(room: Dictionary, cell: Vector3i) -> bool:
	var around: Array = room["at"].filter(
		func(rect: Rect2i) -> bool: return rect.has_point(Vector2i(cell.x, cell.z))
	)

	return mini(around[0].size.x, around[0].size.y) == 1


## O maciço sob o quadrado, um andar: a face de fora de cada lado que se vê.
func _mass(level: int, above: Vector3i) -> void:
	var cell: Vector3i = Vector3i(above.x, level, above.z)
	var bare: Array = KeepPlan.SIDES.filter(
		func(side: Vector2i) -> bool:
			var beyond: Vector3i = KeepPlan.beside(cell, side)

			return _plan.room_at(beyond) == KeepPlan.NOBODY and not _is_mass(beyond)
	)
	var corner: Vector2i = _plan.cuts.get(above, Vector2i.ZERO)

	if corner != Vector2i.ZERO and Vector2i(corner.x, 0) in bare and Vector2i(0, corner.y) in bare:
		bare.erase(Vector2i(corner.x, 0))
		bare.erase(Vector2i(0, corner.y))
		_put_wall("footing", cell, _corner_place(cell, corner))

	for side: Vector2i in bare:
		_put_wall("footing", KeepPlan.edge_of(cell, side), _edge_place(cell, side))


func _put_wall(style: String, edge: Vector3i, where: Transform3D) -> void:
	var names: Array = WALLS[style]
	var size: Vector2 = WALL_SIZES[style]
	var width: float = TILE * where.basis.x.length()
	var middle: Transform3D = Transform3D(where.basis.orthonormalized(), where.origin)

	_pieces.append([names[absi(hash(edge)) % names.size()], where])
	_solids.append(
		[
			_box(style + str(width), Vector3(width, size.x, size.y)),
			middle.translated(Vector3.UP * size.x * 0.5)
		]
	)


## Uma tocha ou um estandarte de vez em quando, do lado de dentro.
func _hang(style: String, edge: Vector3i, where: Transform3D) -> void:
	var draw: int = absi(hash(edge * 3))
	var inside: Transform3D = where * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -WALL_FACE))

	if style not in ["wall", "timber", "hall"]:
		return

	if draw % TORCH_EVERY == 0:
		_pieces.append(["torch", inside.translated(Vector3.UP * TORCH_HEIGHT)])
	elif draw % BANNER_EVERY == 0 and style != "timber":
		_pieces.append(["banner_short", inside.translated(Vector3.UP * BANNER_HEIGHT)])
	elif draw % RACK_EVERY == 0:
		_stand("weapon_rack", RACK_SIZE, inside.translated_local(Vector3.BACK * RACK_SIZE.z))


## O muro do pátio sobe mais um andar onde não há nada em cima de nenhum dos lados.
func _heighten(style: String, room: Dictionary, cell: Vector3i, side: Vector2i) -> void:
	var above: Vector3i = cell + Vector3i.UP

	if (
		style == "wall"
		and _is_yard(room)
		and _plan.room_at(above) == KeepPlan.NOBODY
		and _plan.room_at(KeepPlan.beside(above, side)) == KeepPlan.NOBODY
	):
		_put_wall(style, KeepPlan.edge_of(above, side), _edge_place(above, side))


static func _is_yard(room: Dictionary) -> bool:
	return (
		room["kind"] == "stone"
		and not (room.has("walls") or room.has("cut"))
		and room["at"].any(
			func(rect: Rect2i) -> bool: return mini(rect.size.x, rect.size.y) >= YARD_SIDE
		)
	)


## Telhado de duas águas em cada retângulo da casa em que ninguém pisa em cima, com a cumeeira ao
## longo do lado maior: meia água por quadrado de comprimento, esticada até a meia largura.
func _roof_house(room: Dictionary) -> void:
	room["at"].filter(_is_open_above.bind(room["level"] + 1)).map(_roof_rect.bind(room["level"]))


func _is_open_above(rect: Rect2i, level: int) -> bool:
	return KeepPlan.squares_of(rect).all(
		func(at: Vector2i) -> bool:
			return _plan.room_at(Vector3i(at.x, level, at.y)) == KeepPlan.NOBODY
	)


func _roof_rect(rect: Rect2i, level: int) -> void:
	var is_long: bool = rect.size.y >= rect.size.x
	var wide: float = minf(rect.size.x, rect.size.y) * 0.5
	var length: int = maxi(rect.size.x, rect.size.y)
	var middle: Vector2 = (Vector2(rect.position) + Vector2(rect.size) * 0.5) * TILE
	var ridge: Transform3D = Transform3D(
		Basis(Vector3.UP, 0.0 if is_long else PI * 0.5),
		Vector3(middle.x, (level + 1) * LEVEL, middle.y)
	)
	var slope: Basis = Basis.from_scale(Vector3(wide, wide, 1.0))

	for index in length * 2:
		@warning_ignore("integer_division")
		var along: float = (index / 2 - (length - 1) * 0.5) * TILE
		var side: Basis = Basis(Vector3.UP, PI * (index % 2))

		_pieces.append(
			[
				"keep_gable",
				ridge * Transform3D(side * slope, Vector3(0, 0, along) + side.x * wide * TILE * 0.5)
			]
		)

	for index in 4:
		@warning_ignore("integer_division")
		var end: Vector3 = Vector3(0, 0, (index / 2 - 0.5) * length * TILE)
		var side: Basis = Basis(Vector3.UP, PI * (index % 2))

		_pieces.append(
			["keep_gable_end", ridge * Transform3D(side * slope, end + side.x * wide * TILE * 0.5)]
		)


func _stand(piece: String, size: Vector3, where: Transform3D) -> void:
	_pieces.append([piece, where])
	_solids.append([_box(piece, size), where.translated(Vector3.UP * size.y * 0.5)])


## A escada: um lance por andar, esticado até o vão, e uma rampa só para os pés.
func _raise_stairs(room: Dictionary) -> void:
	var rect: Rect2i = room["at"][0]
	var down: Vector3 = Vector3(room["down"].x, 0.0, room["down"].y)
	var length: float = absf(down.dot(Vector3(rect.size.x, 0, rect.size.y))) * TILE
	var width: int = roundi(rect.get_area() * TILE / length)
	var flights: int = room["level"] - room["low"]
	var middle: Vector2 = Vector2(rect.position) + Vector2(rect.size) * 0.5
	var foot: Vector3 = (
		Vector3(middle.x * TILE, room["low"] * LEVEL, middle.y * TILE) + down * length * 0.5
	)
	var turn: Basis = turn_to(room["down"])

	for index in flights * width:
		@warning_ignore("integer_division")
		var flight: int = index / width
		var aside: float = (index % width - (width - 1) * 0.5) * TILE
		var run: float = length / flights
		var spot: Vector3 = foot - down * run * (flight + 0.5) + turn.x * aside

		_pieces.append(
			[
				"keep_stair",
				Transform3D(
					turn * Basis.from_scale(Vector3(1.0, 1.0, run / TILE)),
					spot + Vector3.UP * flight * LEVEL
				)
			]
		)

	_solids.append([_ramp(width * TILE, length, flights * LEVEL), Transform3D(turn, foot)])


## A rampa sobe do pé (a origem) para -z.
static func _ramp(width: float, length: float, rise: float) -> ConvexPolygonShape3D:
	var ramp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	var half: float = width * 0.5

	ramp.points = PackedVector3Array(
		[
			Vector3(-half, 0, 0),
			Vector3(half, 0, 0),
			Vector3(-half, -SLAB, 0),
			Vector3(half, -SLAB, 0),
			Vector3(-half, rise, -length),
			Vector3(half, rise, -length),
			Vector3(-half, -SLAB, -length),
			Vector3(half, -SLAB, -length),
		]
	)

	return ramp


func _draw_inlay(room: Dictionary) -> void:
	var at: Array = room["inlay"]
	var middle: Vector3 = Vector3(at[0] + at[2] * 0.5, 0.0, at[1] + at[3] * 0.5) * TILE

	_pieces.append(
		["keep_inlay", Transform3D(Basis(), middle + Vector3.UP * room["level"] * LEVEL)]
	)


func _edge_place(cell: Vector3i, side: Vector2i) -> Transform3D:
	return Transform3D(
		turn_to(side), KeepPlan.spot_of(cell) + Vector3(side.x, 0, side.y) * TILE * 0.5
	)


## A parede do canto chanfrado corta o quadrado pelo meio, na diagonal.
func _corner_place(cell: Vector3i, corner: Vector2i) -> Transform3D:
	return Transform3D(
		turn_to(corner) * Basis.from_scale(Vector3(sqrt(2.0), 1.0, 1.0)), KeepPlan.spot_of(cell)
	)


static func _corner_basis(corner: Vector2i) -> Basis:
	return Basis(Vector3.UP, atan2(corner.x, corner.y) - deg_to_rad(CORNER_TURN))


func _corner_slab() -> Shape3D:
	if not _shapes.has("corner"):
		var slab: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		var half: float = TILE * 0.5
		var flat: Array[Vector3] = [
			Vector3(-half, 0, half), Vector3(half, 0, half), Vector3(-half, 0, -half)
		]

		slab.points = PackedVector3Array(
			flat + flat.map(func(point: Vector3) -> Vector3: return point + Vector3.DOWN * SLAB)
		)
		_shapes["corner"] = slab

	return _shapes["corner"]


func _box(called: String, size: Vector3) -> Shape3D:
	if not _shapes.has(called):
		var box: BoxShape3D = BoxShape3D.new()

		box.size = size
		_shapes[called] = box

	return _shapes[called]
