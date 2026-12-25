class_name RoadBridges
extends RefCounted
## As cinco pontes pequenas das estradas do andar 1. A volta a pé (tests/shots/road_walk.gd) parou
## em cada um destes rios: a estrada descia num rego de três metros de parede e o herói não saía.
## Aqui está onde ficam, o tabuleiro em que se pisa, o aterro nas pontas e a trilha que desce até a
## água, por onde sai quem cair. Cada uma tem o seu modelo (tools_src/bridge_works.py) e entra na
## lista da beira da estrada (WaysidePlan). Conta pura, pronta quando a classe carrega: as threads
## do mundo só leem. Números e desenhos do Claude, o dono não escolheu.

## kind: o tipo no WaysidePlan. middle: o meio; way: para onde corre a estrada (comprimento 1).
## level: a altura das duas pontas; long e half: meio comprimento e meia largura; rise: quanto o
## meio sobe (ou cede). path: da beira da estrada à água, (ao longo, à direita, altura).
const BRIDGES: Array[Dictionary] = [
	{
		"kind": &"bridge_trestle",
		"middle": Vector2(1367.56, -3612.45),
		"way": Vector2(-0.7314, 0.6819),
		"level": 23.8,
		"long": 8.0,
		"half": 2.75,
		"rise": 0.0,
		"path":
		[
			Vector3(-13.0, -3.8, 22.3),
			Vector3(-9.4, -9.2, 21.0),
			Vector3(-5.9, -9.6, 19.7),
			Vector3(-5.0, -5.0, 20.3),
			Vector3(-4.0, 0.0, 20.8),
		],
	},
	{
		"kind": &"bridge_log",
		"middle": Vector2(986.79, -2325.26),
		"way": Vector2(0.8604, 0.5096),
		"level": 0.7,
		"long": 8.0,
		"half": 2.35,
		"rise": 0.0,
		"path":
		[
			Vector3(-13.5, 4.0, 0.3),
			Vector3(-9.8, 10.0, -0.8),
			Vector3(-6.2, 11.0, -2.3),
			Vector3(-5.2, 5.5, -2.4),
			Vector3(-4.8, 3.0, -2.4),
		],
	},
	{
		"kind": &"bridge_hump",
		"middle": Vector2(3459.69, -646.65),
		"way": Vector2(-0.6023, 0.7983),
		"level": 20.4,
		"long": 7.0,
		"half": 2.35,
		"rise": 1.1,
		"path":
		[
			Vector3(-11.5, 4.0, 20.0),
			Vector3(-9.0, 10.0, 19.2),
			Vector3(-4.4, 10.6, 17.4),
			Vector3(-3.6, 5.0, 17.4),
			Vector3(-3.3, 0.0, 17.6),
		],
	},
	{
		"kind": &"bridge_oath",
		"middle": Vector2(-3837.49, 3639.64),
		"way": Vector2(0.2845, -0.9587),
		"level": -0.5,
		"long": 8.0,
		"half": 2.75,
		"rise": 0.0,
		"path":
		[
			Vector3(12.5, -4.2, -0.8),
			Vector3(8.0, -9.6, -1.7),
			Vector3(2.6, -9.2, -3.1),
			Vector3(3.0, -6.0, -2.6),
			Vector3(3.9, -4.4, -2.45),
		],
	},
	{
		"kind": &"bridge_ropes",
		"middle": Vector2(3445.59, 111.77),
		"way": Vector2(-0.7190, -0.6950),
		"level": 37.0,
		"long": 8.0,
		"half": 1.45,
		"rise": -0.5,
		"path":
		[
			Vector3(12.8, -3.2, 37.5),
			Vector3(10.6, -6.6, 37.6),
			Vector3(7.8, -7.0, 37.0),
			Vector3(6.0, -5.2, 36.6),
			Vector3(4.5, -2.6, 35.1),
		],
	},
]
## O aterro das pontas volta ao chão natural nestes metros; para o lado, nestes a partir da pista.
const APPROACH: float = 12.0
const SHOULDER: Vector2 = Vector2(0.7, 5.5)
## Da ponta para dentro o chão mergulha por baixo do tabuleiro.
const ABUTMENT: float = 1.0
const UNDER_DECK: float = 0.45
## Na emenda a tábua fica por cima da terra.
const SEAM: float = 0.05
## A trilha até a água: onde é toda chão batido e onde acaba.
const PATH: Vector2 = Vector2(1.2, 3.0)
## Aqui dentro, medido do meio da ponte, ela muda alguma coisa.
const REACH: float = 24.0
const CELL: float = 64.0
const NONE: Dictionary = {}

static var _by_cell: Dictionary[Vector2i, Dictionary] = _sorted()


## A ponte que muda o chão deste ponto; vazia, se nenhuma.
static func near(x: float, z: float) -> Dictionary:
	return _by_cell.get(Vector2i(floori(x / CELL), floori(z / CELL)), NONE)


static func of_kind(kind: StringName) -> Dictionary:
	for bridge in BRIDGES:
		if bridge["kind"] == kind:
			return bridge

	return NONE


static func has(kind: StringName) -> bool:
	return not of_kind(kind).is_empty()


## O ponto nos eixos da ponte: metros ao longo da estrada e à direita dela.
static func local(bridge: Dictionary, x: float, z: float) -> Vector2:
	var way: Vector2 = bridge["way"]
	var away: Vector2 = Vector2(x, z) - (bridge["middle"] as Vector2)

	return Vector2(away.dot(way), way.cross(away))


## A altura do tabuleiro em (x, z); NAN fora dele.
static func deck_at(x: float, z: float) -> float:
	var bridge: Dictionary = near(x, z)

	if bridge.is_empty():
		return NAN

	var spot: Vector2 = local(bridge, x, z)

	if absf(spot.y) > bridge["half"] or absf(spot.x) > bridge["long"]:
		return NAN

	return _deck(bridge, spot.x)


## Onde pisa quem passa em (x, z): um tabuleiro (destas pontes ou da garganta) ou `ground`.
static func footing(x: float, z: float, ground: Callable) -> float:
	var deck: float = deck_at(x, z)

	return ArchesGround.footing(x, z, ground) if is_nan(deck) else deck


## Entre as pontas: ali o rio corre livre por baixo, sem vau nem terra batida.
static func is_over(x: float, z: float) -> bool:
	var bridge: Dictionary = near(x, z)

	if bridge.is_empty():
		return false

	var spot: Vector2 = local(bridge, x, z)

	return (
		absf(spot.x) < float(bridge["long"]) - ABUTMENT
		and absf(spot.y) < float(bridge["half"]) + SHOULDER.y
	)


## Parte de terra batida da trilha que desce: 1 no meio dela, 0 fora.
static func path_share(x: float, z: float) -> float:
	var bridge: Dictionary = near(x, z)

	if bridge.is_empty():
		return 0.0

	return 1.0 - smoothstep(PATH.x * 0.6, PATH.x + 0.6, _to_path(bridge, local(bridge, x, z)).x)


## Nada cresce na trilha.
static func is_kept(x: float, z: float, margin: float) -> bool:
	var bridge: Dictionary = near(x, z)

	return not bridge.is_empty() and _to_path(bridge, local(bridge, x, z)).x < PATH.x + margin


static func shaped(x: float, z: float, ground: float) -> float:
	var bridge: Dictionary = near(x, z)

	if bridge.is_empty():
		return ground

	var spot: Vector2 = local(bridge, x, z)
	var path: Vector2 = _to_path(bridge, spot)
	var held: float = _by_ends(bridge, spot, ground)

	return lerpf(path.y, held, smoothstep(PATH.x, PATH.y, path.x))


static func _deck(bridge: Dictionary, along: float) -> float:
	var share: float = along / float(bridge["long"])

	return float(bridge["level"]) + float(bridge["rise"]) * (1.0 - share * share)


static func _by_ends(bridge: Dictionary, spot: Vector2, ground: float) -> float:
	var out: float = absf(spot.x) - float(bridge["long"])
	var across: float = absf(spot.y) - float(bridge["half"])

	if out > APPROACH or across > SHOULDER.y:
		return ground

	var side: float = 1.0 - smoothstep(SHOULDER.x, SHOULDER.y, across)

	if out > -ABUTMENT:
		var rise: float = 1.0 - smoothstep(0.0, APPROACH, maxf(out, 0.0))

		return lerpf(ground, float(bridge["level"]) - SEAM, rise * side)

	return minf(ground, lerpf(ground, _deck(bridge, spot.x) - UNDER_DECK, side))


## Metros até a trilha (x) e a altura dela ali (y).
static func _to_path(bridge: Dictionary, spot: Vector2) -> Vector2:
	var path: Array = bridge["path"]
	var best: Vector2 = Vector2(INF, 0.0)

	for index in path.size() - 1:
		var from: Vector3 = path[index]
		var to: Vector3 = path[index + 1]
		var start: Vector2 = Vector2(from.x, from.y)
		var way: Vector2 = Vector2(to.x, to.y) - start
		var share: float = clampf((spot - start).dot(way) / way.length_squared(), 0.0, 1.0)
		var away: float = spot.distance_to(start + way * share)

		if away < best.x:
			best = Vector2(away, lerpf(from.z, to.z, share))

	return best


static func _sorted() -> Dictionary[Vector2i, Dictionary]:
	var cells: Dictionary[Vector2i, Dictionary] = {}

	for bridge in BRIDGES:
		var middle: Vector2 = bridge["middle"]
		var low: Vector2i = Vector2i(((middle - Vector2.ONE * REACH) / CELL).floor())
		var high: Vector2i = Vector2i(((middle + Vector2.ONE * REACH) / CELL).floor())

		for column in range(low.x, high.x + 1):
			for row in range(low.y, high.y + 1):
				cells[Vector2i(column, row)] = bridge

	return cells
