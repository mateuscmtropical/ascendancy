extends RefCounted
## Traça o que acompanha as estradas do andar 1 e escreve world/floors/floor1_roadside.json
## (RoadsidePlan). Cada região tem a sua: a Key Road, que vai à Âncora, é de postes com corrente e
## lampiões; a serra e o norte, de muro de pedra solta; o campo, de cerca de varas com medas de
## feno atrás; a mata quase não tem nada. Os trechos abrem diante dos lugares, das vilas, da água e
## dos cruzamentos.

const FIRST: float = 24.0
const RUN_SPANS: Vector2i = Vector2i(5, 15)
const GAP_SPANS: Vector2i = Vector2i(4, 13)
const FEWEST_SPANS: int = 4
const MOST_STEP: float = 1.1
const MOST_OFF_LEVEL: float = 1.5
const CLEAR_OF_HALTS: float = 46.0
const CLEAR_OF_KEPT: float = 3.0
const CLEAR_OF_PLACES: float = 12.0
const CLEAR_OF_TOWERS: float = 40.0
const HOME: float = 335.0
const CHAINED: Array[String] = ["Key Road", "Watch Road", "Crown Road", "Oathbreaker's Road"]
const LIT: Array[String] = ["Key Road", "Crown Road"]
const LAMP_EVERY: float = 34.0
const LAMP_EVERY_FAR: float = 78.0
const LAMPS_FROM_TOWN: float = 270.0
const TOWNS: Array[WildsPlace.Kind] = [
	WildsPlace.Kind.CITY_BIG, WildsPlace.Kind.CITY_MEDIUM, WildsPlace.Kind.VILLAGE
]
const MILE: float = 500.0
const BANNER_EVERY: float = 260.0
const FLAGS: Array[StringName] = [&"road_banner", &"barrow_pole"]
const POLE_EVERY: float = 88.0
const RICK_EVERY: float = 210.0
## Estrada e quantos arcos.
const ARCHES: Dictionary[String, int] = {
	"Key Road": 2,
	"Crown Road": 1,
	"Skyline Road": 3,
	"Marches Road": 1,
	"Ravine Road": 2,
	"Oathbreaker's Road": 1,
	"Garrison Road": 1,
	"North Road": 1,
}
const ARCH_HALF: float = 4.5

var _terrain: WildsTerrain
var _trails: WildsTrails
var _dice: RandomNumberGenerator = RandomNumberGenerator.new()
var _runs: PackedStringArray = PackedStringArray()
var _singles: PackedStringArray = PackedStringArray()
## Pontos já tomados: (leste, sul, raio).
var _taken: Array[Vector3] = []
var _metres: float = 0.0


func plan() -> void:
	var lines: Array[RoadLine]

	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	_trails = _terrain.clearing.trails
	_dice.seed = 17
	lines = RoadLine.all_of(_trails)

	for line in lines:
		_raise_arches(line)

	for index in lines.size():
		_mark(lines[index])
		_light(lines[index])

	for index in lines.size():
		_run_along(lines[index], index, 1.0)
		_run_along(lines[index], index, -1.0)

	for line in lines:
		_stack_hay(line)

	FileAccess.open(RoadsidePlan.PATH, FileAccess.WRITE).store_string(
		(
			(
				'{"note":"runs: kind, road, side, from (m), spans; singles: kind, x, z, turn. '
				+ 'Written by tools_src/plan_roadside.gd","runs":[\n%s\n],"singles":[\n%s\n]}\n'
			)
			% [",\n".join(_runs), ",\n".join(_singles)]
		)
	)
	print("ROADSIDE %d runs, %d m, %d singles" % [_runs.size(), int(_metres), _singles.size()])


func _run_along(line: RoadLine, road: int, side: float) -> void:
	var travelled: float = FIRST + _dice.randf_range(0.0, 30.0)

	while travelled < line.length - FIRST:
		var here: Vector2 = line.point_at(travelled)
		var kind: String = _kind_at(line, here)
		var wanted: int = _dice.randi_range(RUN_SPANS.x, RUN_SPANS.y)
		var spans: int = 0

		while spans < wanted and _fits(line, travelled + spans * RoadsidePlan.SPAN, side):
			spans += 1

		spans -= 1

		if kind != "" and spans >= FEWEST_SPANS:
			_runs.append('["%s",%d,%d,%.1f,%d]' % [kind, road, int(side), travelled, spans])
			_metres += spans * RoadsidePlan.SPAN

			for foot in RoadsidePlan.feet_of(line, side, travelled, spans):
				_taken.append(Vector3(foot.x, foot.y, RoadsidePlan.SPAN * 0.5))

			travelled += (spans + _gap(kind)) * RoadsidePlan.SPAN
		else:
			travelled += RoadsidePlan.SPAN * 3.0


func _gap(kind: String) -> int:
	var gap: int = _dice.randi_range(GAP_SPANS.x, GAP_SPANS.y)

	return gap * 2 if kind == "drystone" else gap


## O tipo da região, ou "" onde ali não se cerca nada (mata, e metade do resto).
func _kind_at(line: RoadLine, here: Vector2) -> String:
	if line.name in CHAINED:
		return "chain"

	if _dice.randf() < 0.3 + _terrain.forest_share(here.x, here.y) * 0.6:
		return ""

	if here.y < -1900.0 or _hills_near(here) > 0.35:
		return "drystone"

	return "rail"


func _fits(line: RoadLine, travelled: float, side: float) -> bool:
	var foot: Vector2 = line.beside(travelled, side * (line.half + RoadsidePlan.aside_of(line)))
	var next: Vector2 = line.beside(
		travelled + RoadsidePlan.SPAN, side * (line.half + RoadsidePlan.aside_of(line))
	)
	var middle: Vector2 = line.point_at(travelled)
	var high: float = _terrain.height_at(foot.x, foot.y)

	return (
		travelled < line.length - FIRST
		and foot.distance_to(next) > RoadsidePlan.SPAN * 0.7
		and foot.distance_to(next) < RoadsidePlan.SPAN * 1.35
		and _is_free(foot, 0.3)
		and _trails.edge_at(foot.x, foot.y) > RoadsidePlan.aside_of(line) - 0.7
		and absf(_terrain.height_at(next.x, next.y) - high) < MOST_STEP
		and absf(_terrain.height_at(middle.x, middle.y) - high) < MOST_OFF_LEVEL
	)


func _is_free(spot: Vector2, room: float) -> bool:
	if spot.length() < HOME or _terrain._is_kept(spot.x, spot.y, room + CLEAR_OF_KEPT):
		return false

	if WaysidePlan.is_kept(spot.x, spot.y, room + 1.5):
		return false

	for halt: Dictionary in _trails.halts:
		if spot.distance_to(Vector2(halt["x"], halt["z"])) < CLEAR_OF_HALTS:
			return false

	for step in 6:
		var edge: Vector2 = spot + Vector2.from_angle(TAU * step / 6.0) * (room + 1.2)

		if _terrain.is_water_at(edge.x, edge.y):
			return false

	for taken in _taken:
		if Vector2(taken.x, taken.y).distance_to(spot) < taken.z + room:
			return false

	return _is_clear_of_places(spot)


func _is_clear_of_places(spot: Vector2) -> bool:
	for place in _terrain.clearing.pads.places:
		if place.distance_to_core(spot.x, spot.y) < CLEAR_OF_PLACES:
			return false

	for tower in LinkTowers.SPOTS:
		if spot.distance_to(Vector2(tower.x, tower.z)) < CLEAR_OF_TOWERS:
			return false

	return true


func _put(kind: StringName, spot: Vector2, front: Vector2) -> void:
	_singles.append(
		'["%s",%.1f,%.1f,%.1f]' % [kind, spot.x, spot.y, rad_to_deg(atan2(front.x, front.y))]
	)
	_taken.append(Vector3(spot.x, spot.y, RoadsidePlan.ROOM[kind]))


## Põe a peça ao lado da pista, se couber de um dos lados: o pedido primeiro.
func _put_beside(line: RoadLine, travelled: float, kind: StringName, side: float) -> bool:
	for tried: float in [side, -side]:
		var aside: float = tried * (line.half + RoadsidePlan.aside_of(line))
		var spot: Vector2 = line.beside(travelled, aside)

		if (
			_is_free(spot, RoadsidePlan.ROOM[kind])
			and _trails.edge_at(spot.x, spot.y) > RoadsidePlan.aside_of(line) - 0.7
			and (
				absf(
					(
						_terrain.height_at(spot.x, spot.y)
						- _terrain.height_at(line.point_at(travelled).x, line.point_at(travelled).y)
					)
				)
				< MOST_OFF_LEVEL
			)
		):
			var to_road: Vector2 = spot.direction_to(line.point_at(travelled))

			# O pano abre por cima da beira, de cara para quem vem pela estrada.
			_put(kind, spot, Vector2(-to_road.y, to_road.x) if kind in FLAGS else to_road)

			return true

	return false


## Marco a cada 500 m; estandartes nas pontas da estrada e, na Key Road, ao longo dela.
func _mark(line: RoadLine) -> void:
	var travelled: float = MILE * 0.5

	while line.kind != "path" and travelled < line.length - 60.0:
		_put_beside(line, travelled, &"milestone", 1.0)
		travelled += MILE

	if line.kind == "road" and line.length > 400.0:
		for end: float in [34.0, line.length - 34.0]:
			for side: float in [1.0, -1.0]:
				_put_beside(line, end, &"road_banner", side)

	travelled = POLE_EVERY

	while line.kind == "barrow" and travelled < line.length - 40.0:
		_put_beside(line, travelled, &"barrow_pole", 1.0 if _singles.size() % 2 == 0 else -1.0)
		travelled += POLE_EVERY

	travelled = BANNER_EVERY

	while line.name == "Key Road" and travelled < line.length - 100.0:
		_put_beside(line, travelled, &"road_banner", 1.0)
		travelled += BANNER_EVERY


func _light(line: RoadLine) -> void:
	var travelled: float = 14.0
	var side: float = 1.0

	while travelled < line.length - 14.0:
		var is_near: bool = _is_near_town(line.point_at(travelled))

		if is_near or line.name in LIT:
			_put_beside(line, travelled, &"road_lamp", side)
			side = -side

		travelled += LAMP_EVERY if is_near else LAMP_EVERY_FAR


func _is_near_town(here: Vector2) -> bool:
	if here.length() < HOME + LAMPS_FROM_TOWN:
		return true

	for place in _terrain.clearing.pads.places:
		if place.kind in TOWNS and place.distance_to_core(here.x, here.y) < LAMPS_FROM_TOWN:
			return true

	return false


## Medas no pasto atrás das cercas.
func _stack_hay(line: RoadLine) -> void:
	var travelled: float = _dice.randf_range(60.0, RICK_EVERY)

	while travelled < line.length - 60.0:
		var here: Vector2 = line.point_at(travelled)
		var side: float = 1.0 if _dice.randf() < 0.5 else -1.0
		var out: float = line.half + _dice.randf_range(8.0, 19.0)
		var spot: Vector2 = line.beside(travelled, side * out)

		if (
			here.y > -1900.0
			and _terrain.forest_share(spot.x, spot.y) < 0.35
			and _is_free(spot, RoadsidePlan.ROOM[&"rick"])
			and _trails.edge_at(spot.x, spot.y) > 5.0
			and _fall(spot, 2.2) < 0.55
		):
			_put(&"rick", spot, spot.direction_to(here))

			if _dice.randf() < 0.45:
				var other: Vector2 = spot + spot.direction_to(here).orthogonal() * 5.2

				if (
					_is_free(other, 0.0)
					and _trails.edge_at(other.x, other.y) > 5.0
					and _fall(other, 2.2) < 0.55
				):
					_put(&"rick", other, other.direction_to(here))

		travelled += RICK_EVERY * _dice.randf_range(0.6, 1.5)


## Onde a estrada é reta e plana, para o arco se ver de longe e a pista passar no meio dele.
func _raise_arches(line: RoadLine) -> void:
	var count: int = ARCHES.get(line.name, 0) if line.length > 1000.0 else 0

	for index in count:
		var best: float = -1.0
		var least: float = INF
		var middle: float = line.length * (index + 0.5) / count

		for step in 41:
			var travelled: float = middle + (step - 20) * line.length * 0.35 / count / 20.0
			var cost: float = _arch_cost(line, travelled)

			if cost < least:
				least = cost
				best = travelled

		if best > 0.0:
			_put(&"road_arch", line.point_at(best), line.heading_at(best))


func _arch_cost(line: RoadLine, travelled: float) -> float:
	var here: Vector2 = line.point_at(travelled)
	var way: Vector2 = line.heading_at(travelled)
	var level: float = _terrain.height_at(here.x, here.y)
	var bend: float = 0.0
	var worst: float = 0.0

	if not _is_free(here, 10.0):
		return INF

	for side: float in [-1.0, 1.0]:
		for out: float in [ARCH_HALF - 0.9, ARCH_HALF + 0.9, 7.5]:
			var foot: Vector2 = here + way.orthogonal() * side * out

			worst = maxf(worst, absf(_terrain.height_at(foot.x, foot.y) - level))

	for ahead: float in [-160.0, -80.0, 80.0, 160.0]:
		bend += absf(way.angle_to(line.heading_at(travelled + ahead)))

	return INF if worst > 0.7 else worst + bend * 0.6


func _fall(spot: Vector2, room: float) -> float:
	var middle: float = _terrain.height_at(spot.x, spot.y)
	var most: float = 0.0

	for step in 8:
		var edge: Vector2 = spot + Vector2.from_angle(TAU * step / 8.0) * room

		most = maxf(most, absf(_terrain.height_at(edge.x, edge.y) - middle))

	return most


func _hills_near(spot: Vector2) -> float:
	var most: float = 0.0

	for step in 8:
		var there: Vector2 = spot + Vector2.from_angle(TAU * step / 8.0) * 90.0

		most = maxf(most, _terrain.mountain_share(there.x, there.y))

	return most
