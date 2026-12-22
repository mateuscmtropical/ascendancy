extends SceneTree
## Mede o chão de cada lugar do plano do andar 1, os mesmos números que
## tests/unit/test_wilds_places.gd trava: relevo natural no miolo (mín, máx), altura dos patamares,
## anel, inclinação do anel além da natural do mesmo passo, inclinação no miolo (rampas), plantas
## e pontos com água no miolo, e quantas peças o lugar tem.
## Uso: godot --headless --path . -s tools_src/place_relief.gd [-- --hub]

const GRID: int = 15
const STEP: float = 2.0
const LINES: int = 9
const GROUND_LINE: String = (
	"       ring=%5.1f clear=%5.0f ring_extra_slope=%4.2f core_slope=%4.2f water=%d"
	+ " flora=%d pieces=%d chunks=%d"
)


func _initialize() -> void:
	var with_hub: bool = OS.get_cmdline_user_args().has("--hub")
	var clearing: WildsClearing = WildsClearing.hub_default() if with_hub else null
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, clearing)

	for place in terrain.clearing.pads.places:
		_report(terrain, place)

	quit()


func _report(terrain: WildsTerrain, place: WildsPlace) -> void:
	var natural: Array[float] = []
	var wet: int = 0
	var reach: float = place.core_half + place.ring
	var steps: int = int(reach * 2.0 / STEP)
	var ring_slope: float = 0.0
	var core_slope: float = 0.0
	var counts: Vector3i = _pieces(terrain, place)

	for index in GRID * GRID:
		var unit: Vector2 = Vector2(index % GRID, index / GRID) / (GRID - 1) - Vector2(0.5, 0.5)
		var point: Vector2 = place.center + unit * place.core_half * 2.0

		natural.append(terrain._ground_without_lake(point.x, point.y))
		wet += int(terrain.is_water_at(point.x, point.y))

	for index in steps * LINES * 2:
		var line: int = index / steps
		var along: float = -reach + (index % steps) * STEP
		var across: float = reach * ((line % LINES) / float(LINES - 1) * 2.0 - 1.0)
		var offset: Vector2 = Vector2(along, across) if line < LINES else Vector2(across, along)
		var way: Vector2 = Vector2(STEP, 0.0) if line < LINES else Vector2(0.0, STEP)
		var from: Vector2 = place.center + offset
		var to: Vector2 = from + way
		var slope: float = (
			absf(terrain.height_at(to.x, to.y) - terrain.height_at(from.x, from.y)) / STEP
		)
		var is_core: bool = place.distance_to_core(from.x, from.y) == 0.0
		var is_core_end: bool = place.distance_to_core(to.x, to.y) == 0.0

		var natural_slope: float = absf(_natural(terrain, to) - _natural(terrain, from)) / STEP

		if is_core and is_core_end:
			core_slope = maxf(core_slope, slope)
		else:
			ring_slope = maxf(ring_slope, slope - natural_slope)

	print(
		(
			"RELIEF %-18s %6.0f,%6.0f core=%4.0f natural %6.1f..%6.1f (%5.1f) levels=%s ramp=%4.1f"
			% [
				place.name,
				place.center.x,
				place.center.y,
				place.core_half * 2.0,
				natural.min(),
				natural.max(),
				natural.max() - natural.min(),
				str(place.levels),
				place.ramp
			]
		)
	)
	print(
		(
			GROUND_LINE
			% [
				place.ring,
				place.clear_half * 2.0,
				ring_slope,
				core_slope,
				wet,
				counts.x,
				counts.y,
				counts.z
			]
		)
	)


## O chão sem os lugares: a conta de WildsTerrain.height_at antes de a clareira entrar.
func _natural(terrain: WildsTerrain, point: Vector2) -> float:
	var detail: float = terrain.detail_height(point.x, point.y) * terrain.rivers.detail_share(point)
	var base: float = terrain._raw_smooth_height(point.x, point.y) + detail

	return terrain._carve_lake(point, terrain.rivers.carve(point, base))


## (plantas no miolo, peças do lugar, pedaços que o miolo toca).
func _pieces(terrain: WildsTerrain, place: WildsPlace) -> Vector3i:
	var core: Rect2 = place.core().grow(WildsPlacePlan.REACH)
	var first: Vector2i = Vector2i((core.position / WildsChunk.SIZE).floor())
	var last: Vector2i = Vector2i((core.end / WildsChunk.SIZE).floor())
	var span: Vector2i = last - first + Vector2i.ONE
	var counts: Vector3i = Vector3i(0, 0, span.x * span.y)

	for index in span.x * span.y:
		var chunk: WildsChunk = WildsChunkBuilder.build(
			terrain, first + Vector2i(index % span.x, index / span.x)
		)

		for key: int in chunk.flora:
			counts.x += _inside(chunk, chunk.flora[key], place.core())

		for part: int in chunk.places:
			counts.y += chunk.places[part].size() / WildsChunk.TRANSFORM_FLOATS

	return counts


func _inside(chunk: WildsChunk, transforms: PackedFloat32Array, core: Rect2) -> int:
	var count: int = 0
	var origin: Vector2 = chunk.area().position

	for index in transforms.size() / WildsChunk.TRANSFORM_FLOATS:
		var at: int = index * WildsChunk.TRANSFORM_FLOATS
		var spot: Vector2 = origin + Vector2(transforms[at + 3], transforms[at + 11])

		count += int(core.has_point(spot))

	return count
