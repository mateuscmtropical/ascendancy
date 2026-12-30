extends RefCounted
## Escolhe onde ficam os achados da lavoura (WaysidePlan.FINDS): dentro de um talhão da cultura que
## a história de cada um pede, chão manso e enxuto, com a frente para a passagem mais perto, longe
## uns dos outros e do que já está na estrada. Números do Claude.

## Lugar (FarmBelts.Belt.name) -> [achado, as culturas em que pode ficar, metros da estrada que se
## prefere].
const WISHES: Dictionary[String, Array] = {
	"Westfold":
	[
		[&"plough_left", ["STUBBLE", "BARLEY", "PALE"], 34.0],
		[&"rick_den", ["STUBBLE", "PALE"], 60.0]
	],
	"Eastwater":
	[[&"rain_stone", ["BARLEY", "PALE", "STUBBLE"], 24.0], [&"rick_den", ["STUBBLE"], 60.0]],
	"Spirewick":
	[
		[&"bees", ["LAVENDER"], 26.0],
		[&"bees", ["LAVENDER"], 40.0],
		[&"bees", ["LAVENDER"], 60.0],
		[&"bees", ["LAVENDER"], 90.0],
	],
	"Glasshaven":
	[
		[&"plough_left", ["STUBBLE", "BARLEY"], 40.0],
		[&"rick_den", ["STUBBLE"], 60.0],
		[&"kite_crow", ["FLAX"], 24.0],
	],
	"North Post": [[&"coat_crow", ["BARLEY"], 26.0]],
	"East Post":
	[[&"cow_stone", ["STUBBLE", "POPPY", "FLAX"], 26.0], [&"rick_den", ["STUBBLE"], 60.0]],
	"Middle Post": [[&"helm_post", ["POPPY", "PALE"], 22.0]],
	"Bandit Stronghold": [[&"last_tree", ["BURNT"], 30.0]],
}
## Este se procura a partir de um lugar: o recado na porta da casa vazia fala da macieira.
const FROM: Dictionary[StringName, Vector2] = {&"last_tree": Vector2(4054.8, 769.5)}
const TRIES: int = 5
## Da beira do talhão para dentro, além do raio.
const INSIDE: float = 3.0
## Estes ficam no miolo: a relva leva a cor de um ladrilho de 16 m, e a da passagem os esverdeava.
const DEEP_IN: Dictionary[StringName, float] = {&"rick_den": 13.0, &"last_tree": 13.0}
const APART: float = 55.0
const DRY: float = 0.6
const FALL_SHARE: float = 0.1

var _terrain: WildsTerrain
var _given: Array[Array] = []


func plan() -> void:
	var lines: PackedStringArray = PackedStringArray()
	var text: String = FileAccess.get_file_as_string(FarmBelts.PATH)

	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())

	for belt in FarmBelts.belts():
		for wish: Array in WISHES.get(belt.name, []):
			var found: Array = _best(belt, wish)

			if found.is_empty():
				push_error("No room for %s at %s" % [wish[0], belt.name])
				continue

			_given.append(found)
			lines.append('["%s",%.1f,%.1f,%.1f]' % found)
			print("FIND %s %s" % [belt.name, found])

	text = text.strip_edges().trim_suffix("}")
	FileAccess.open(FarmBelts.PATH, FileAccess.WRITE).store_string(
		'%s,"finds":[\n%s\n]}\n' % [text, ",\n".join(lines)]
	)


## [tipo, leste, sul, giro em graus], ou vazio.
func _best(belt: FarmBelts.Belt, wish: Array) -> Array:
	var room: float = WaysidePlan.ROOM[wish[0]]
	var inside: float = DEEP_IN.get(wish[0], INSIDE) + FarmBelts.PATH_HALF
	var best: Array = []
	var least: float = INF

	for cell in belt.cells:
		if not FarmBelts.Crop.find_key(belt.cells[cell]) in wish[1]:
			continue

		for index in TRIES * 4:
			var side: int = index % 4
			@warning_ignore("integer_division")
			var along: float = (index / 4 + 1.0) / (TRIES + 1.0)
			var out: Vector2 = Vector2.from_angle(PI * 0.5 * side)
			var span: Vector2 = belt.plot * 0.5
			var middle: Vector2 = out * (span - Vector2.ONE * (room + inside))
			var grid: Vector2 = span + middle + out.orthogonal() * span * (along * 2.0 - 1.0) * 0.6
			var spot: Vector2 = belt.in_cell(cell, grid / belt.plot)
			var cost: float = _cost(spot, room, wish)

			if cost < least:
				var ahead: Vector2 = belt.in_cell(cell, (grid + out * 4.0) / belt.plot) - spot

				least = cost
				best = [
					wish[0],
					snappedf(spot.x, 0.1),
					snappedf(spot.y, 0.1),
					snappedf(rad_to_deg(atan2(ahead.x, ahead.y)), 0.1)
				]

	return best


## INF onde não cabe.
func _cost(spot: Vector2, room: float, wish: Array) -> float:
	var level: float = _terrain.height_at(spot.x, spot.y)
	var worst: float = 0.0
	var road: float = _terrain.clearing.trails.edge_at(spot.x, spot.y)

	if road < room + 4.0 or RoadsidePlan.is_near(spot, room + 8.0):
		return INF

	for spots: WaysidePlan.Spot in WaysidePlan.spots():
		if not spots.kind in WaysidePlan.FINDS and spots.at.distance_to(spot) < APART:
			return INF

	for other: Array in _given:
		if Vector2(other[1], other[2]).distance_to(spot) < APART * 1.6:
			return INF

	for step in 12:
		var edge: Vector2 = spot + Vector2.from_angle(TAU * step / 12.0) * room

		if _terrain.height_at(edge.x, edge.y) < _terrain.water_level_at(edge.x, edge.y) + DRY:
			return INF

		worst = maxf(worst, absf(_terrain.height_at(edge.x, edge.y) - level))

	if worst > 0.25 + room * FALL_SHARE:
		return INF

	if FROM.has(wish[0]):
		worst += spot.distance_to(FROM[wish[0]]) * 0.02

	return worst + absf(road - float(wish[2])) * 0.03
