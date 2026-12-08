extends SceneTree
## Mede o chão de cada lugar do plano do andar 1: relevo natural no miolo, patamares achados,
## anel, a maior inclinação do chão pronto (miolo + anel), o degrau na borda do miolo e quantos
## pontos do miolo têm água. São os números que tests/unit/test_wilds_places.gd trava.
## Uso: godot --headless --path . -s tools_src/place_relief.gd

const GRID: int = 15
const STEP: float = 2.0


func _initialize() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)

	for place in terrain.clearing.pads.places:
		_report(terrain, place)

	quit()


func _report(terrain: WildsTerrain, place: WildsPlace) -> void:
	var natural: Array[float] = []
	var wet: int = 0
	var reach: float = place.core_half + place.ring + 20.0
	var steps: int = int(reach * 2.0 / STEP)
	var steepest: float = 0.0

	for index in GRID * GRID:
		var unit: Vector2 = Vector2(index % GRID, index / GRID) / (GRID - 1) - Vector2(0.5, 0.5)
		var point: Vector2 = place.center + unit * place.core_half * 2.0

		natural.append(terrain._ground_without_lake(point.x, point.y))
		wet += int(terrain.is_water_at(point.x, point.y))

	for index in steps * 4:
		var line: int = index / steps
		var along: float = -reach + (index % steps) * STEP
		var across: float = place.core_half * (line - 1.5) * 0.6
		var from: Vector2 = place.center + Vector2(along, across)
		var to: Vector2 = from + Vector2(STEP, 0.0)
		var rise: float = terrain.height_at(to.x, to.y) - terrain.height_at(from.x, from.y)
		var rise_z: float = terrain.height_at(from.y - place.center.y + place.center.x, from.x - place.center.x + place.center.y)

		steepest = maxf(steepest, absf(rise) / STEP)
		rise_z = 0.0

	print(
		(
			"RELIEF %-18s %6.0f,%6.0f core=%4.0f natural %6.1f..%6.1f (%5.1f) levels=%s ramp=%4.1f ring=%5.1f clear=%5.0f slope=%4.2f water=%d"
			% [
				place.name, place.center.x, place.center.y, place.core_half * 2.0,
				natural.min(), natural.max(), natural.max() - natural.min(),
				str(place.levels), place.ramp, place.ring, place.clear_half * 2.0, steepest, wet
			]
		)
	)
