extends GutTest
## O chão pisado diante do portão do castelo das armaduras (WornYard): a beira da terra não é reta,
## a relva volta aos poucos e em moitas de altura desigual, e nada nasce dentro da pedra.

const SEED: int = Wilds.DEFAULT_SEED
## Sorteios por ponto: o tufo nasce ou não, e mais alto ou mais baixo, conforme o dele.
const DRAWS: int = 24

var _terrain: WildsTerrain
var _yard: WornYard


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED, 0, null)
	_yard = (
		_terrain
		. clearing
		. pads
		. places
		. filter(func(place: WildsPlace) -> bool: return place.yard != null)
		. front()
		. yard
	)


func test_the_edge_of_the_path_is_never_a_straight_line() -> void:
	for side: float in [-1.0, 1.0]:
		var strays: Array = range(10, 46).map(
			func(ahead: int) -> float: return _edge_offset(float(ahead), side)
		)
		var bends: int = 0

		for index in range(1, strays.size() - 1):
			var before: float = strays[index] - strays[index - 1]
			var after: float = strays[index + 1] - strays[index]

			bends += int(before * after < 0.0)

		assert_gt(strays.max() - strays.min(), 2.0, "the edge comes and goes by metres")
		assert_gt(bends, 4, "and turns back several times")


func test_the_path_narrows_from_the_gate_and_fades_into_the_field() -> void:
	var widths: Array = [7.0, 26.0, 46.0].map(_width_at)

	assert_gt(widths[0], widths[1])
	assert_gt(widths[1], widths[2])
	assert_lt(_bareness(Vector2(84.0, 1.5)), 0.4, "gone eighty metres out")


func test_grass_comes_back_little_by_little() -> void:
	var middle: Vector2 = _growth_by_edge(-9.0, -1.5)
	var fringe: Vector2 = _growth_by_edge(-0.5, 1.5)
	var beside: Vector2 = _growth_by_edge(5.0, 9.0)

	assert_lt(middle.x, 0.15, "a weed here and there on the beaten earth")
	assert_between(fringe.x, middle.x + 0.1, beside.x - 0.1, "sparse on the edge")
	assert_gt(beside.x, 0.6, "a meadow beside it")
	assert_lt(fringe.y, beside.y * 0.75, "and short on the edge")


func test_clumps_stand_at_uneven_heights_near_the_gate_and_level_far_from_it() -> void:
	var near_gate: Array = _heights_around(Vector2(24.0, -14.0), 6.0)
	var far: Vector2 = _yard.gate + Vector2(WornYard.WILD.y + 1.0, 30.0)
	var mean: float = near_gate.reduce(_add, 0.0) / near_gate.size()
	var spread: float = near_gate.reduce(
		func(sum: float, height: float) -> float: return sum + absf(height - mean), 0.0
	)

	assert_gt(spread / near_gate.size() / mean, 0.25, "not a carpet")
	assert_gt(near_gate.max() / near_gate.min(), 3.0)
	assert_eq(_yard.tuft_height(far, 0.37), 1.0, "the field is the field again")


func test_nothing_grows_in_the_stone_nor_on_the_doorstep() -> void:
	var tower: Vector3 = _yard.towers[0]
	var inside: Array[Vector2] = [
		Vector2(tower.x, tower.y),
		Vector2(tower.x + tower.z - 0.3, tower.y),
		_yard.gate + Vector2(4.0, -12.0),
		_yard.gate + Vector2(1.0, 0.5),
	]

	for spot in inside:
		var tallest: float = range(DRAWS).map(_tuft_at.bind(spot)).max()

		assert_eq(tallest, 0.0, str(spot - _yard.gate))


## O pé da torre fica dentro da terra batida, e mesmo assim tem mato: ali ninguém pisa.
func test_weeds_hug_the_foot_of_the_walls() -> void:
	var tower: Vector3 = _yard.towers[0]
	var grown: int = 0

	for index in DRAWS:
		var way: Vector2 = Vector2.from_angle(lerpf(-0.9, 0.2, index / float(DRAWS)))
		var spot: Vector2 = Vector2(tower.x, tower.y) + way * (tower.z + 0.8)

		grown += int(_yard.tuft_height(spot, index / float(DRAWS) + 0.013) > 0.0)

	assert_gt(grown, DRAWS / 3.0)


func test_a_tile_asks_only_what_is_near_it_and_hears_the_same() -> void:
	var tile: Rect2 = Rect2(_yard.gate + Vector2(4.0, -14.0), Vector2.ONE * WildsGrass.TILE_SIZE)
	var part: WornYard = _yard.near(tile)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()

	random.seed = 4
	assert_lt(part.stones.size(), _yard.stones.size())

	for _index in 200:
		var spot: Vector2 = tile.position + Vector2(random.randf(), random.randf()) * tile.size
		var draw: float = random.randf()

		if part.tuft_height(spot, draw) != _yard.tuft_height(spot, draw):
			fail_test("another answer at %s" % (spot - _yard.gate))
			return

	assert_null(_yard.near(Rect2(_yard.gate + Vector2(0.0, 400.0), tile.size)))


func test_the_painted_ground_follows_and_no_tree_stands_on_the_path() -> void:
	var on_path: Vector2 = _yard.gate + Vector2(9.0, 0.0)
	var beside: Vector2 = _yard.gate + Vector2(30.0, -24.0)
	var coords: Vector2i = Vector2i(((_yard.gate + Vector2(44.0, 0.0)) / WildsChunk.SIZE).floor())
	var chunk: WildsChunk = WildsChunkBuilder.build(_terrain, coords)
	var corner: Vector2 = Vector2(coords) * WildsChunk.SIZE

	assert_gt(_ground_at(on_path).a, WildsGrass.SHORE_LIMIT)
	assert_lt(_ground_at(beside).a, WildsGrass.SHORE_LIMIT)
	assert_gt(chunk.obstacle_feet.size(), 0, "there are trees around")

	for foot in chunk.obstacle_feet:
		assert_gt(_yard.edge_at(corner + foot), 1.5, "a trunk on the path")


func _ground_at(spot: Vector2) -> Color:
	var height: float = _terrain.height_at(spot.x, spot.y)

	return WildsChunkBuilder.ground_color(_terrain, spot.x, spot.y, height)


## Quanto a beira do caminho se afasta do meio dele, `ahead` metros à frente do portão.
func _edge_offset(ahead: float, side: float) -> float:
	for step in range(1, 120):
		if _yard.edge_at(_yard.gate + Vector2(ahead, side * step * 0.15)) > 0.0:
			return step * 0.15 + _middle_at(ahead) * side

	return INF


func _middle_at(ahead: float) -> float:
	for leg in _yard.path.size() - 1:
		var start: Vector3 = _yard.path[leg] - Vector3(_yard.gate.x, _yard.gate.y, 0.0)
		var end: Vector3 = _yard.path[leg + 1] - Vector3(_yard.gate.x, _yard.gate.y, 0.0)

		if ahead <= end.x:
			return -lerpf(start.y, end.y, inverse_lerp(start.x, end.x, ahead))

	return 0.0


## A largura média da terra batida nos 4 m em volta dessa distância do portão.
func _width_at(ahead: float) -> float:
	var trodden: int = 0

	for index in 161 * 5:
		@warning_ignore("integer_division")
		var spot: Vector2 = Vector2(ahead - 2.0 + index / 161, (index % 161 - 80) * 0.25)

		trodden += int(_yard.edge_at(_yard.gate + spot) < 0.0)

	return trodden * 0.25 / 5.0


func _bareness(from_gate: Vector2) -> float:
	return _yard.share_at(_yard.gate + from_gate)


## Entre duas distâncias da beira: que parte dos tufos nasce, e a altura média dos que nasceram.
func _growth_by_edge(from: float, to: float) -> Vector2:
	var heights: Array[float] = []

	for index in 4000:
		var spot: Vector2 = (
			_yard.gate
			+ Vector2(14.0 + fposmod(index * 0.37, 26.0), fposmod(index * 0.61, 40.0) - 20.0)
		)
		var edge: float = _yard.edge_at(spot)

		if edge >= from and edge < to:
			heights.append(_yard.tuft_height(spot, fposmod(index * 0.7548, 1.0)))

	var grown: Array = heights.filter(_has_grown)

	return Vector2(
		grown.size() / float(heights.size()), grown.reduce(_add, 0.0) / maxf(grown.size(), 1.0)
	)


func _heights_around(from_gate: Vector2, reach: float) -> Array:
	return range(600).map(_tuft_around.bind(from_gate, reach)).filter(_has_grown)


func _tuft_around(index: int, from_gate: Vector2, reach: float) -> float:
	var away: Vector2 = Vector2.from_angle(index * 2.4) * sqrt(index / 600.0) * reach

	return _yard.tuft_height(_yard.gate + from_gate + away, fposmod(index * 0.7548, 1.0))


func _has_grown(height: float) -> bool:
	return height > 0.0


func _tuft_at(index: int, spot: Vector2) -> float:
	return _yard.tuft_height(spot, (index + 0.5) / DRAWS)


func _add(sum: float, height: float) -> float:
	return sum + height
