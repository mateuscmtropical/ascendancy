extends SceneTree
## Escreve world/floors/floor1_stretches.json: um lugar para cada trecho em que a volta a pé
## (tests/shots/road_walk.gd) andou centenas de metros sem gente nem nada a ver. Cada tipo existe
## uma vez só no andar. O lugar é o pedaço mais plano, seco e livre na beira da estrada, perto do
## meio do trecho. Depois de tools_src/bake_trails.gd.
##
## Uso: godot --headless --path . -s tools_src/plan_stretches.gd

## Tipo -> o meio do trecho vazio (leste, sul).
const WISHES: Dictionary[StringName, Vector2] = {
	&"lamp_wall": Vector2(3487.0, 4002.0),
	&"cart_scale": Vector2(1377.0, -1302.0),
	&"quintain": Vector2(1133.0, -3513.0),
	&"lost_millstone": Vector2(3924.0, -532.0),
	&"chain_harp": Vector2(-2062.0, -2097.0),
	&"sky_ladder": Vector2(544.0, -2837.0),
	&"sword_row": Vector2(-3363.0, 2317.0),
	&"boat_house": Vector2(2706.0, 1246.0),
	&"semaphore": Vector2(4190.0, -2557.0),
	&"boot_fence": Vector2(-3634.0, -1322.0),
	&"bread_oven": Vector2(40.0, 221.0),
	&"old_ram": Vector2(-3755.0, 4060.0),
}
const ALONG: float = 240.0
const STEP: float = 4.0
const OUTS: Array[float] = [0.4, 1.4, 2.6, 4.0, 6.0, 9.0]
const RING: int = 12
## Metros até o lugar mais perto que já existia: ao pé de outro, o trecho seguia vazio.
const APART: float = 70.0

var _terrain: WildsTerrain


func _initialize() -> void:
	var rows: PackedStringArray = PackedStringArray()

	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())

	for kind in WISHES:
		var found: Vector3 = _best(kind, WISHES[kind])

		if found.is_finite():
			rows.append('["%s",%.1f,%.1f,%.1f]' % [kind, found.x, found.y, rad_to_deg(found.z)])
			print("STRETCH %s" % rows[-1])
		else:
			push_error("no room for %s" % kind)

	FileAccess.open(WaysidePlan.STRETCHES_PATH, FileAccess.WRITE).store_string(
		(
			(
				'{"note":"kind, x, z, turn: one for each empty stretch of road. '
				+ 'Written by tools_src/plan_stretches.gd","stretches":[\n%s\n]}\n'
			)
			% ",\n".join(rows)
		)
	)
	quit()


## Leste, sul e giro do melhor pedaço; INF sem nenhum.
func _best(kind: StringName, middle: Vector2) -> Vector3:
	var room: float = WaysidePlan.ROOM[kind]
	var line: RoadLine
	var centre: float = 0.0
	var least: float = INF
	var best: Vector3 = Vector3.INF
	var best_cost: float = INF

	for tried in RoadLine.all_of(_terrain.clearing.trails):
		var travelled: float = 0.0

		while travelled < tried.length and tried.name != "Barrow Road":
			var away: float = tried.point_at(travelled).distance_to(middle)

			if away < least:
				least = away
				line = tried
				centre = travelled

			travelled += STEP

	for step in range(-int(ALONG / STEP), int(ALONG / STEP) + 1):
		var along: float = clampf(centre + step * STEP, 0.0, line.length)

		for out in OUTS:
			for side: float in [-1.0, 1.0]:
				var spot: Vector2 = line.beside(along, (line.half + room + out) * side)
				var slope: float = _unevenness(spot, room)
				var cost: float = slope + absf(step * STEP) * 0.01 + out * 0.05

				if slope < room * 0.17 + 0.4 and cost < best_cost and _is_free(spot, room):
					var front: Vector2 = line.point_at(along) - spot

					best_cost = cost
					best = Vector3(spot.x, spot.y, atan2(front.x, front.y))

	return best


## O maior desnível entre o meio e a volta; INF se há água.
func _unevenness(spot: Vector2, room: float) -> float:
	var level: float = _terrain.height_at(spot.x, spot.y)
	var worst: float = 0.0

	for reach: float in [0.5, 1.0]:
		for step in RING:
			var edge: Vector2 = spot + Vector2.from_angle(TAU * step / RING) * room * reach

			if _terrain.is_water_at(edge.x, edge.y):
				return INF

			worst = maxf(worst, absf(_terrain.height_at(edge.x, edge.y) - level))

	return worst


func _is_free(spot: Vector2, room: float) -> bool:
	if _terrain.clearing.trails.edge_at(spot.x, spot.y) < room - 0.4:
		return false

	if _terrain._is_kept(spot.x, spot.y, room):
		return false

	for place in WaysidePlan.spots():
		if not WISHES.has(place.kind) and place.at.distance_to(spot) < APART:
			return false

	for place in _terrain.clearing.pads.places:
		if place.distance_to_core(spot.x, spot.y) < room + 3.0:
			return false

	return true
