class_name HallsPlan
extends RefCounted
## A planta da masmorra fechada das armaduras vivas (KeepHalls), em metros: x leste, z sul, y para
## cima. Seis salões cobertos de abóbada, de 16, 24 e 32 m de parede a parede, em tramos de BAY,
## ligados por corredores de 8 m em tramos de LOW_BAY (tools_src/build_dungeon_kit_halls.py faz as
## peças). O herói entra de frente para a grade do salão do trono, vê por ela o Aldric sentado e dá
## a volta por quatro salões, um de cada classe, até a porta do outro lado; a grade então se abre e
## a entrada, onde ele acorda se cair, fica a trinta passos do chefe.
##
## Pedido do dono (31/12): masmorra fechada, com o jogador escolhendo entrar, e lugares maiores,
## que a magia pedia. O traçado, as medidas e os nomes são do Claude. Referências: a nave de Durham
## e as salas de Lothric e Leyndell (Dark Souls 3, Elden Ring), o atalho até a fogueira do primeiro
## Dark Souls. O que mora nos salões é do HallsDressing.

const KIT: String = "res://art/dungeons/halls_kit.glb"
const BAY: float = 8.0
const LOW_BAY: float = 4.0
const TILE: float = 4.0
## Mais largo que isto é salão; o resto, corredor.
const PASSAGE: float = 8.0
## Altura em que nasce a abóbada e a flecha dela, por largura.
const SPRING: float = 8.0
const LOW_SPRING: float = 4.2
const RISE_BY_SPAN: Dictionary[int, float] = {8: 3.0, 16: 6.4, 24: 8.0, 32: 9.6}
## O corredor entra isto na parede do salão em cada ponta, e para antes da face de dentro dela.
const BURIED: float = 0.5
const WALL: float = 1.2
## Meia largura do vão das portas.
const DOOR_HALF: float = 2.1
## Os vidros: altura do meio e raio, da janela e da rosácea de cada largura de salão.
const WINDOW: Vector2 = Vector2(8.0, 1.35)
const ROSE_BY_SPAN: Dictionary[int, Vector2] = {
	16: Vector2(9.6, 1.8), 24: Vector2(11.0, 2.7), 32: Vector2(12.2, 3.9)
}
const GLAZED_WALLS: Array[String] = ["window", "upper"]
const GLAZED_ENDS: Array[String] = ["door", "arcade"]
const FLOORS: Array[String] = ["keep_floor_a", "keep_floor_b", "keep_floor_c"]
## O piso polido da galeria.
const PAVING: String = "gallery_floor"
## O lado do cômodo -> para fora dele, em (x, z).
const SIDES: Dictionary[String, Vector2] = {
	"north": Vector2(0.0, -1.0),
	"south": Vector2(0.0, 1.0),
	"west": Vector2(-1.0, 0.0),
	"east": Vector2(1.0, 0.0),
}

## Salão: area (x, z), level (altura do piso) e o que há em cada lado. Num lado comprido, a parede
## de cada tramo, do x ou z menor para o maior ("window", "plain", "upper", "door"); numa ponta, uma
## só: "door", "blind" (porta ao pé de uma escada, com a rosácea cega), "high" (porta um andar
## acima) ou "arcade". Corredor: walls, a parede de cada tramo, a mesma dos dois lados ("arch",
## "lit", e ao pé da escada "stair" e "deep"). floors: os pisos, quando não é um só na altura do
## cômodo, e a laje de cada um, quando não é uma de FLOORS.
const ROOMS: Dictionary[String, Dictionary] = {
	"Threshold":
	{
		"area": Rect2(-8.0, 0.0, 16.0, 16.0),
		"level": 3.2,
		"north": "door",
		"south": "door",
		"west": ["window", "window"],
		"east": ["plain", "door"],
		# A porta de fora não tem corredor atrás: sem este piso, pelo vão dela via-se o céu.
		"floors": [[Rect2(-8.0, 0.0, 16.0, 16.0), 3.2], [Rect2(-4.0, 16.0, 8.0, 4.0), 3.2]],
	},
	"Grate passage":
	{"area": Rect2(-4.0, -4.0, 8.0, 4.0), "level": 3.2, "runs": "z", "walls": ["lit"]},
	"Sworn stair":
	{
		"area": Rect2(8.0, 8.0, 16.0, 8.0),
		"level": 3.2,
		"runs": "x",
		"walls": ["arch", "stair", "stair", "deep"],
		"floors": [[Rect2(8.0, 8.0, 4.0, 8.0), 3.2], [Rect2(12.0, 8.0, 12.0, 8.0), 0.0]],
	},
	"Hall of oaths":
	{
		"area": Rect2(24.0, 0.0, 40.0, 24.0),
		"level": 0.0,
		"west": "blind",
		"east": "arcade",
		"north": ["window", "window", "window", "window", "window"],
		"south": ["plain", "plain", "plain", "plain", "door"],
	},
	"Crypt stair":
	{
		"area": Rect2(56.0, 24.0, 8.0, 16.0),
		"level": 0.0,
		"runs": "z",
		"walls": ["arch", "stair", "stair", "deep"],
		"floors": [[Rect2(56.0, 24.0, 8.0, 4.0), 0.0], [Rect2(56.0, 28.0, 8.0, 12.0), -3.2]],
	},
	"Crypt":
	{
		"area": Rect2(48.0, 40.0, 24.0, 40.0),
		"level": -3.2,
		"north": "blind",
		"south": "arcade",
		"west": ["plain", "plain", "plain", "plain", "plain"],
		"east": ["plain", "plain", "plain", "door", "plain"],
	},
	"Low way":
	{
		"area": Rect2(72.0, 64.0, 8.0, 8.0),
		"level": -3.2,
		"runs": "x",
		"walls": ["arch", "lit"],
	},
	"Long gallery":
	{
		"area": Rect2(80.0, 8.0, 24.0, 64.0),
		"level": -3.2,
		"north": "high",
		"south": "arcade",
		"west": ["upper", "upper", "plain", "plain", "plain", "plain", "plain", "door"],
		"east": ["upper", "upper", "window", "window", "window", "window", "window", "window"],
		"floors":
		[
			[Rect2(80.0, 8.0, 24.0, 12.0), 0.0],
			[Rect2(80.0, 20.0, 24.0, 52.0), -3.2, PAVING],
		],
	},
	"Star stair":
	{
		"area": Rect2(88.0, -4.0, 8.0, 12.0),
		"level": 3.2,
		"runs": "z",
		"walls": ["arch", "stair", "deep"],
		"floors": [[Rect2(88.0, -4.0, 8.0, 4.0), 3.2], [Rect2(88.0, 0.0, 8.0, 8.0), 0.0]],
	},
	"Star chamber":
	{
		"area": Rect2(56.0, -36.0, 40.0, 32.0),
		"level": 3.2,
		"west": "door",
		"east": "arcade",
		"north": ["window", "window", "window", "window", "window"],
		"south": ["window", "window", "window", "window", "door"],
	},
	"King's way":
	{
		"area": Rect2(44.0, -24.0, 12.0, 8.0),
		"level": 3.2,
		"runs": "x",
		"walls": ["lit", "arch", "lit"],
	},
	"Throne hall":
	{
		"area": Rect2(-12.0, -36.0, 56.0, 32.0),
		"level": 3.2,
		"west": "arcade",
		"east": "door",
		"north": ["window", "window", "window", "window", "window", "window", "window"],
		"south": ["window", "door", "window", "window", "window", "window", "window"],
	},
}
## Os cômodos por onde se passa de um a outro: de cada um só se desenham ele e os que se veem dele.
const NEIGHBORS: Dictionary[String, Array] = {
	"Threshold": ["Grate passage", "Sworn stair"],
	"Grate passage": ["Threshold", "Throne hall"],
	"Sworn stair": ["Threshold", "Hall of oaths"],
	"Hall of oaths": ["Sworn stair", "Crypt stair"],
	"Crypt stair": ["Hall of oaths", "Crypt"],
	"Crypt": ["Crypt stair", "Low way"],
	"Low way": ["Crypt", "Long gallery"],
	"Long gallery": ["Low way", "Star stair"],
	"Star stair": ["Long gallery", "Star chamber"],
	"Star chamber": ["Star stair", "King's way"],
	"King's way": ["Star chamber", "Throne hall"],
	"Throne hall": ["King's way", "Grate passage"],
}
## A escada larga do castelo: [cômodo, meio dela no piso de baixo, giro]; desce para a frente (+z)
## da peça, com o topo a 2,8 m do meio.
const STAIRS: Array[Array] = [
	["Sworn stair", Vector3(14.8, 0.0, 12.0), 90.0],
	["Crypt stair", Vector3(60.0, -3.2, 30.8), 0.0],
	["Long gallery", Vector3(92.0, -3.2, 22.8), 0.0],
	["Star stair", Vector3(92.0, 0.0, 2.8), 0.0],
]
const STAIR_PIECE: String = "stairs_wide"
## A tocha das paredes lisas dos corredores: quanto acima do piso do cômodo.
const TORCH: String = "hall_torch"
const TORCH_RISE: float = 2.75
const TORCH_WALLS: Array[String] = ["lit", "stair"]


## As peças de pedra de um cômodo: [peça, lugar dela].
static func pieces_of(title: String) -> Array:
	var room: Dictionary = ROOMS[title]
	var found: Array = _floor_tiles(room)

	found.append_array(_passage(room) if room.has("walls") else _hall(room))

	for stair in STAIRS.filter(func(one: Array) -> bool: return one[0] == title):
		found.append([STAIR_PIECE, placed(stair[1], stair[2])])

	return found.map(NobleHalls.dressed.bind(title))


## O cômodo, os vizinhos dele e os vizinhos deles: até onde se vê pelas portas.
static func seen_from(title: String) -> Array:
	var found: Array = [title] + NEIGHBORS[title]

	for near: String in NEIGHBORS[title]:
		found.append_array(
			NEIGHBORS[near].filter(func(far: String) -> bool: return far not in found)
		)

	return found


## Os vãos de porta de um salão: [ponta, ponta], em (x, z).
static func doors_of(title: String) -> Array:
	var room: Dictionary = ROOMS[title]
	var found: Array = []

	for side in SIDES:
		var aside: Vector2 = SIDES[side].orthogonal() * DOOR_HALF
		var middles: Array = _door_spots(room, side)

		found.append_array(
			middles.map(func(spot: Vector2) -> Array: return [spot - aside, spot + aside])
		)

	return found


static func _door_spots(room: Dictionary, side: String) -> Array:
	var foot: Callable = func(at: Vector3) -> Vector2: return Vector2(at.x, at.z)

	if room[side] is String:
		return [] if room[side] == "arcade" else [foot.call(_end_on(room, side))]

	return (
		range(room[side].size())
		. filter(func(index: int) -> bool: return room[side][index] == "door")
		. map(func(index: int) -> Vector2: return foot.call(_bay_on(room, side, index)))
	)


static func placed(spot: Vector3, turn: float, size: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)) * Basis.from_scale(size), spot)


## Os pisos de um cômodo: [área (x, z), altura].
static func floors_of(title: String) -> Array:
	var room: Dictionary = ROOMS[title]

	return room.get("floors", [[room["area"], room["level"]]])


## Do piso mais baixo ao alto da abóbada, com a grossura das paredes: a caixa inteira do cômodo.
static func box_of(title: String) -> AABB:
	var room: Dictionary = ROOMS[title]
	var ground: Rect2 = (room["area"] as Rect2).grow(WALL)
	var lowest: float = floors_of(title).map(func(one: Array) -> float: return one[1]).min()
	var top: float = room["level"] + ceiling_of(title)

	return AABB(
		Vector3(ground.position.x, lowest - 1.0, ground.position.y),
		Vector3(ground.size.x, top - lowest + 2.0, ground.size.y)
	)


## Do piso do cômodo à chave da abóbada.
static func ceiling_of(title: String) -> float:
	var span: int = span_of(ROOMS[title])

	return (LOW_SPRING if span <= PASSAGE else SPRING) + RISE_BY_SPAN[span]


## O vão da abóbada: a largura de quem o atravessa.
static func span_of(room: Dictionary) -> int:
	var size: Vector2 = (room["area"] as Rect2).size

	return roundi(size.y if runs_along_x(room) else size.x)


static func runs_along_x(room: Dictionary) -> bool:
	return room["runs"] == "x" if room.has("runs") else room["north"] is Array


## Em que cômodo está este ponto da planta (vazio, em nenhum); o salão ganha do corredor.
static func room_at(spot: Vector3) -> String:
	for title in ROOMS:
		if (ROOMS[title]["area"] as Rect2).has_point(Vector2(spot.x, spot.z)):
			return title

	return ""


## Para onde olha, em graus, a peça cuja frente é +z virada para out.
static func turn_to(out: Vector2) -> float:
	return rad_to_deg(atan2(out.x, out.y))


## Os vidros de um salão: [meio do vidro, para dentro do salão, raio dele, se é rosácea].
static func openings_of(title: String) -> Array:
	var room: Dictionary = ROOMS[title]
	var found: Array = []

	for side in SIDES:
		if room.get(side) is Array:
			found.append_array(_windows_on(room, side))
		elif room.get(side, "") in GLAZED_ENDS:
			var rose: Vector2 = ROSE_BY_SPAN[span_of(room)]

			found.append([_end_on(room, side) + Vector3.UP * rose.x, -SIDES[side], rose.y, true])

	return found


## As tochas de um corredor, uma de cada lado em cada tramo de parede lisa: [peça, lugar dela].
static func torches_of(title: String) -> Array:
	var room: Dictionary = ROOMS[title]
	var walls: Array = room.get("walls", [])
	var bays: Array = range(walls.size()).filter(
		func(index: int) -> bool: return walls[index] in TORCH_WALLS
	)
	var found: Array = []

	for side in _long_sides(room):
		found.append_array(bays.map(_torch_at.bind(room, side)))

	return found


static func _torch_at(bay: int, room: Dictionary, side: String) -> Array:
	return [
		TORCH, placed(_step_on(room, side, bay) + Vector3.UP * TORCH_RISE, turn_to(-SIDES[side]))
	]


static func _long_sides(room: Dictionary) -> Array:
	return ["north", "south"] if runs_along_x(room) else ["west", "east"]


static func _windows_on(room: Dictionary, side: String) -> Array:
	var walls: Array = room[side]
	var glazed: Array = range(walls.size()).filter(
		func(index: int) -> bool: return walls[index] in GLAZED_WALLS
	)

	return glazed.map(
		func(index: int) -> Array:
			return [
				_bay_on(room, side, index) + Vector3.UP * WINDOW.x, -SIDES[side], WINDOW.y, false
			]
	)


static func _floor_tiles(room: Dictionary) -> Array:
	var found: Array = []

	for slab: Array in room.get("floors", [[room["area"], room["level"]]]):
		var area: Rect2 = slab[0]
		var count: Vector2i = Vector2i(area.size / TILE)

		for index in count.x * count.y:
			@warning_ignore("integer_division")
			var cell: Vector2i = Vector2i(index % count.x, index / count.x)
			var spot: Vector2 = area.position + (Vector2(cell) + Vector2.ONE * 0.5) * TILE
			# Três desenhos e quatro giros, sem fileira que se repita.
			var draw: int = posmod(hash(Vector2i(spot)), 12)
			var tile: String = slab[2] if slab.size() > 2 else FLOORS[draw % 3]

			@warning_ignore("integer_division")
			found.append([tile, placed(Vector3(spot.x, slab[1], spot.y), draw / 3 * 90.0)])

	return found


static func _hall(room: Dictionary) -> Array:
	var span: int = span_of(room)
	var found: Array = []

	for side in SIDES:
		var turn: float = turn_to(SIDES[side])

		if room[side] is String:
			found.append(
				["halls_end_%s_%d" % [room[side], span], placed(_end_on(room, side), turn)]
			)
			continue

		for index in (room[side] as Array).size():
			found.append(
				[
					"halls_side_%s_%d" % [room[side][index], span],
					placed(_bay_on(room, side, index), turn)
				]
			)

		for index in (room[side] as Array).size() + 1:
			found.append(["halls_pier", placed(_bay_on(room, side, index - 0.5), turn)])

	found.append_array(_vaults(room, "halls_vault_%d" % span, BAY))

	return found


static func _passage(room: Dictionary) -> Array:
	var walls: Array = room["walls"]
	var found: Array = _vaults(room, "halls_vault_8", LOW_BAY)
	var sides: Array = _long_sides(room)
	var piece_by_wall: Dictionary[String, String] = {
		"arch": "halls_low_side",
		"lit": "halls_low_side_lit",
		"deep": "halls_low_side_deep",
		"stair": "halls_low_side_stair",
	}
	var share: float = _share_of(room)

	for index in walls.size() * 2:
		@warning_ignore("integer_division")
		var side: String = sides[index / walls.size()]
		var bay: int = index % walls.size()
		var turn: float = turn_to(SIDES[side])

		found.append(
			[
				piece_by_wall[walls[bay]],
				placed(_step_on(room, side, bay), turn, Vector3(share, 1.0, 1.0))
			]
		)

		if bay > 0:
			var is_low: bool = _is_low(walls[bay]) and _is_low(walls[bay - 1])

			found.append(
				[
					"halls_low_pier_deep" if is_low else "halls_low_pier",
					placed(_step_on(room, side, bay - 0.5), turn)
				]
			)

	return found


static func _is_low(wall: String) -> bool:
	return wall in ["stair", "deep"]


## Quanto cada tramo de um corredor encolhe para as pontas dele pararem dentro das paredes.
static func _share_of(room: Dictionary) -> float:
	var size: Vector2 = (room["area"] as Rect2).size
	var length: float = size.x if runs_along_x(room) else size.y

	return (length - 2.0 * BURIED) / length


static func _vaults(room: Dictionary, piece: String, bay: float) -> Array:
	var area: Rect2 = room["area"]
	var is_along_x: bool = runs_along_x(room)
	var length: float = area.size.x if is_along_x else area.size.y
	var share: float = _share_of(room) if room.has("walls") else 1.0

	return range(roundi(length / bay)).map(
		func(index: int) -> Array:
			var away: float = (index + 0.5) * bay * share - length * share * 0.5
			var middle: Vector2 = (
				area.get_center() + (Vector2(away, 0.0) if is_along_x else Vector2(0.0, away))
			)

			return [
				piece,
				placed(
					Vector3(middle.x, room["level"], middle.y),
					90.0 if is_along_x else 0.0,
					Vector3(1.0, 1.0, share)
				)
			]
	)


## O pé da parede do tramo index (pode ser meio tramo) neste lado comprido do salão.
static func _bay_on(room: Dictionary, side: String, index: float) -> Vector3:
	return _along(room, side, (index + 0.5) * BAY)


static func _step_on(room: Dictionary, side: String, index: float) -> Vector3:
	return _along(room, side, BURIED + (index + 0.5) * LOW_BAY * _share_of(room))


static func _along(room: Dictionary, side: String, away: float) -> Vector3:
	var area: Rect2 = room["area"]
	var out: Vector2 = SIDES[side]
	var edge: Vector2 = area.get_center() + out * area.size * 0.5

	if out.x == 0.0:
		return Vector3(area.position.x + away, room["level"], edge.y)

	return Vector3(edge.x, room["level"], area.position.y + away)


static func _end_on(room: Dictionary, side: String) -> Vector3:
	var area: Rect2 = room["area"]
	var edge: Vector2 = area.get_center() + SIDES[side] * area.size * 0.5

	return Vector3(edge.x, room["level"], edge.y)
