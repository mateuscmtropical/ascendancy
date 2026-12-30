extends RefCounted
## Escolhe o que há na beira das estradas do andar 1 e onde, sobre o relevo de verdade, e escreve
## world/floors/floor1_waysides.json (WaysidePlan). A cada trecho de estrada sem vila, acampamento
## nem outro lugar por perto cabe um; os raros primeiro, longe uns dos outros, onde o terreno
## combina: o carvoeiro na mata, a torre e o marco no pé da serra, a colmeia e o pasto no aberto.
## Quem o chama é tools_src/plan_waysides.gd.

const EVERY: Dictionary[String, float] = {"barrow": 310.0, "road": 320.0, "path": 300.0}
const FIRST: float = 170.0
const SHIFTS: Array[float] = [0.0, 30.0, -30.0, 60.0, -60.0, 95.0, -95.0, 130.0, -130.0]
## Metros da beira da pista à beira do chão do lugar.
const OUTS: Array[float] = [1.5, 5.0, 9.0, 14.0]
const CLEAR_OF_PLACES: float = 95.0
const CLEAR_OF_HOME: float = 360.0
const CLEAR_OF_KEPT: float = 34.0
const CLEAR_OF_HALTS: float = 120.0
const APART: float = 200.0
const FAR: float = 3400.0
const RING: int = 10
## Quem vem pela estrada vê o lugar à frente? Medido destas distâncias, nos dois sentidos.
const VIEWED_FROM: Array[float] = [70.0, 110.0, 160.0, 220.0, 290.0]
const VIEW_COS: float = 0.9
const EYE: float = 1.7
const AIM_WORTH: float = 0.9
## Quantos de cada um no andar, os raros primeiro, e o terreno que pede: mata, serra, aberto (peso).
const QUOTAS: Array[Array] = [
	[&"giant", 2, Vector3(0.0, 1.0, 0.3)],
	[&"ribs", 4, Vector3(-0.6, 0.0, 1.0)],
	[&"tree", 4, Vector3(1.0, 0.0, 0.0)],
	[&"ring", 6, Vector3(0.0, 0.3, 0.8)],
	[&"stall", 5, Vector3(0.0, 0.0, 0.4)],
	[&"easel", 6, Vector3(-0.4, 0.8, 0.5)],
	[&"tower", 9, Vector3(0.0, 1.0, 0.0)],
	[&"link", 8, Vector3(-0.3, 0.0, 0.6)],
	[&"graves", 8, Vector3(0.2, 0.0, 0.3)],
	[&"charcoal", 8, Vector3(1.2, 0.0, 0.0)],
	[&"sawyers", 11, Vector3(1.0, 0.0, 0.0)],
	[&"hives", 12, Vector3(-0.4, 0.0, 0.8)],
	[&"orchard", 13, Vector3(-0.4, 0.0, 0.6)],
	[&"hut", 14, Vector3(-0.8, 0.0, 0.9)],
	[&"cairn", 13, Vector3(-0.2, 0.9, 0.0)],
	[&"camp", 14, Vector3(0.4, 0.0, 0.0)],
	[&"shelter", 99, Vector3.ZERO],
]

var _terrain: WildsTerrain
var _trails: WildsTrails
## O já medido: os mesmos pontos voltam a cada tipo de lugar.
var _aims: Dictionary[Vector2, float] = {}
var _falls: Dictionary[Vector3, float] = {}


class Stretch:
	extends RefCounted

	var road: Dictionary
	var travelled: float
	var at: Vector2
	var woods: float
	var hills: float
	var kind: StringName = &""
	var site: Vector3 = Vector3.INF


func plan() -> void:
	var stretches: Array[Stretch]
	var lines: PackedStringArray = PackedStringArray()

	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())
	_trails = _terrain.clearing.trails
	stretches = _all_stretches()

	for quota in QUOTAS:
		_hand_out(stretches, quota[0], quota[1], quota[2])

	for stretch in stretches:
		if stretch.kind == &"":
			continue

		lines.append(
			(
				'["%s",%.1f,%.1f,%.1f]'
				% [stretch.kind, stretch.site.x, stretch.site.y, rad_to_deg(stretch.site.z)]
			)
		)

	FileAccess.open(WaysidePlan.PATH, FileAccess.WRITE).store_string(
		(
			'{"note":"kind, x, z, turn in degrees (front to the road). '
			+ 'Written by tools_src/plan_waysides.gd","waysides":[\n%s\n]}\n' % ",\n".join(lines)
		)
	)
	print("WAYSIDES %d of %d stretches" % [lines.size(), stretches.size()])


func _all_stretches() -> Array[Stretch]:
	var found: Array[Stretch] = []

	for road in _trails.roads:
		var length: float = _length(road)
		var travelled: float = FIRST

		while travelled < length - 90.0:
			var stretch: Stretch = Stretch.new()

			stretch.road = road
			stretch.travelled = travelled
			stretch.at = _along(road, travelled)[0]
			stretch.woods = _terrain.forest_share(stretch.at.x, stretch.at.y)
			stretch.hills = _hills_near(stretch.at)
			travelled += EVERY[road["kind"]]

			if found.all(
				func(other: Stretch) -> bool: return other.at.distance_to(stretch.at) > APART
			):
				found.append(stretch)

	return found


func _hand_out(all: Array[Stretch], kind: StringName, most: int, likes: Vector3) -> void:
	for _turn in most:
		var best: Stretch = null
		var best_score: float = -INF
		var site: Vector3 = Vector3.INF
		var ranked: Array[Stretch] = all.filter(func(it: Stretch) -> bool: return it.kind == &"")

		ranked.sort_custom(
			func(one: Stretch, other: Stretch) -> bool:
				return _score(all, one, kind, likes) > _score(all, other, kind, likes)
		)

		for stretch in ranked:
			site = _site_for(all, stretch, kind)

			if site != Vector3.INF:
				best = stretch
				best_score = _score(all, stretch, kind, likes)

				break

		if best == null or best_score == -INF:
			return

		best.kind = kind
		best.site = site


func _score(all: Array[Stretch], one: Stretch, kind: StringName, likes: Vector3) -> float:
	var nearest: float = FAR

	for other in all:
		if other.kind == kind:
			nearest = minf(nearest, other.at.distance_to(one.at))

	return (
		likes.x * one.woods
		+ likes.y * one.hills
		+ likes.z * (1.0 - one.woods) * (1.0 - one.hills)
		+ 2.0 * nearest / FAR
		+ 0.05 * sin(one.at.x * 0.37 + one.at.y * 0.21)
	)


## Onde o lugar cabe ao lado do trecho: (leste, sul, giro), ou INF.
func _site_for(all: Array[Stretch], stretch: Stretch, kind: StringName) -> Vector3:
	var room: float = WaysidePlan.ROOM[kind]
	var half: float = stretch.road["half"]
	var best: Vector3 = Vector3.INF
	var least: float = INF

	for shift in SHIFTS:
		var way: Array[Vector2] = _along(stretch.road, stretch.travelled + shift)

		for out in OUTS:
			for side: float in [1.0, -1.0]:
				var spot: Vector2 = way[0] + way[1].orthogonal() * side * (half + out + room)
				var fall: float = _fall(spot, room)
				var cost: float = fall + out * 0.012 + absf(shift) * 0.001

				if fall > 0.35 + room * 0.085 or cost - AIM_WORTH > least:
					continue

				if not _is_free(all, spot, room):
					continue

				cost -= AIM_WORTH * _aim(stretch.road, stretch.travelled + shift, spot)

				if cost < least:
					var front: Vector2 = -way[1].orthogonal() * side

					least = cost
					best = Vector3(spot.x, spot.y, atan2(front.x, front.y))

	return best


## De quantos pontos da estrada, indo e vindo, o lugar aparece à frente e sem morro no meio (0 a 1).
func _aim(road: Dictionary, travelled: float, spot: Vector2) -> float:
	var seen: int = 0

	if _aims.has(spot):
		return _aims[spot]

	for back in VIEWED_FROM:
		for toward: float in [1.0, -1.0]:
			var here: Array[Vector2] = _along(road, travelled - back * toward)

			if (
				here[0].direction_to(spot).dot(here[1] * toward) > VIEW_COS
				and _is_in_sight(here[0], spot)
			):
				seen += 1

	_aims[spot] = float(seen) / (VIEWED_FROM.size() * 2)

	return _aims[spot]


func _is_in_sight(from: Vector2, spot: Vector2) -> bool:
	var eye: float = _terrain.height_at(from.x, from.y) + EYE
	var top: float = _terrain.height_at(spot.x, spot.y) + EYE

	for step in range(1, 9):
		var there: Vector2 = from.lerp(spot, step / 9.0)

		if _terrain.height_at(there.x, there.y) > lerpf(eye, top, step / 9.0):
			return false

	return true


func _is_free(all: Array[Stretch], spot: Vector2, room: float) -> bool:
	if _trails.edge_at(spot.x, spot.y) < room + 0.8:
		return false

	if (
		spot.length() < CLEAR_OF_HOME
		or _terrain._is_kept(spot.x, spot.y, room + CLEAR_OF_KEPT)
		or _terrain.clearing.is_road(spot.x, spot.y, room)
	):
		return false

	for halt: Dictionary in _trails.halts:
		if spot.distance_to(Vector2(halt["x"], halt["z"])) < CLEAR_OF_HALTS:
			return false

	for other in all:
		if (
			other.site != Vector3.INF
			and Vector2(other.site.x, other.site.y).distance_to(spot) < APART * 0.7
		):
			return false

	return _is_clear_of_places(spot)


func _is_clear_of_places(spot: Vector2) -> bool:
	for place in _terrain.clearing.pads.places:
		if place.distance_to_core(spot.x, spot.y) < CLEAR_OF_PLACES:
			return false

	for tower in LinkTowers.SPOTS:
		if spot.distance_to(Vector2(tower.x, tower.z)) < CLEAR_OF_PLACES:
			return false

	return true


## O maior desnível do chão dali, ou INF com água.
func _fall(spot: Vector2, room: float) -> float:
	var middle: float
	var most: float = 0.0
	var key: Vector3 = Vector3(spot.x, spot.y, room)

	if _falls.has(key):
		return _falls[key]

	middle = _terrain.height_at(spot.x, spot.y)
	_falls[key] = INF

	for step in RING:
		var edge: Vector2 = spot + Vector2.from_angle(TAU * step / RING) * room
		var wider: Vector2 = spot + Vector2.from_angle(TAU * step / RING) * (room + 2.5)

		if _terrain.is_water_at(wider.x, wider.y):
			return INF

		most = maxf(most, absf(_terrain.height_at(edge.x, edge.y) - middle))

	_falls[key] = most

	return most


func _hills_near(spot: Vector2) -> float:
	var most: float = 0.0

	for step in 8:
		var there: Vector2 = spot + Vector2.from_angle(TAU * step / 8.0) * 110.0

		most = maxf(most, _terrain.mountain_share(there.x, there.y))

	return most


func _length(road: Dictionary) -> float:
	var points: PackedVector2Array = road["points"]
	var length: float = 0.0

	for index in points.size() - 1:
		length += points[index].distance_to(points[index + 1])

	return length


## [ponto, direção] a tantos metros do começo da estrada.
func _along(road: Dictionary, travelled: float) -> Array[Vector2]:
	var points: PackedVector2Array = road["points"]
	var left: float = maxf(travelled, 0.0)

	for index in points.size() - 1:
		var length: float = points[index].distance_to(points[index + 1])

		if left <= length and length > 0.0:
			var way: Vector2 = points[index].direction_to(points[index + 1])

			return [points[index] + way * left, way]

		left -= length

	return [points[-1], points[-2].direction_to(points[-1])]
