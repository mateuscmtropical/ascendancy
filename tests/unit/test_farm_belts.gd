extends GutTest
## A lavoura em volta das cidades e postos do andar 1: talhão seco, fora da estrada e de quem já
## tem o lugar; cada roça tem mais de uma cultura; sebe, pomar e horta nascem de verdade; o pasto é
## fechado e tem vacas; o terreiro fica no talhão dele.

var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func test_every_walled_place_has_its_fields() -> void:
	var named: Array = FarmBelts.belts().map(func(belt: FarmBelts.Belt) -> String: return belt.name)

	for name: String in [
		"Westfold",
		"Eastwater",
		"Spirewick",
		"Glasshaven",
		"North Post",
		"East Post",
		"Middle Post",
		"Bandit Stronghold"
	]:
		assert_true(name in named, name)

	for belt in FarmBelts.belts():
		var crops: Dictionary = {}

		for cell in belt.cells:
			crops[belt.cells[cell]] = true

		assert_gt(belt.cells.size(), 12, belt.name)
		assert_gt(crops.size(), 3, belt.name)


func test_the_fields_are_dry_and_nobody_else_s() -> void:
	for belt in FarmBelts.belts():
		for cell in belt.cells:
			for share: Vector2 in [Vector2(0.1, 0.1), Vector2(0.5, 0.5), Vector2(0.9, 0.9)]:
				var spot: Vector2 = belt.in_cell(cell, share)
				var what: String = "%s %s %s" % [belt.name, cell, spot.round()]

				assert_false(_terrain.is_water_at(spot.x, spot.y), what)
				assert_false(WestfoldSite.BOUNDS.has_point(spot), what)
				assert_false(AlmosteadGround.is_kept(spot.x, spot.y, 0.0), what)
				assert_false(HoldfastGround.is_kept(spot.x, spot.y, 0.0), what)
				assert_eq(int(FarmBelts.plot_at(spot.x, spot.y).y), belt.cells[cell], what)
				assert_true(_terrain.is_road_at(spot.x, spot.y), "the forest stays out: " + what)


func test_the_grid_goes_and_comes_back() -> void:
	var belt: FarmBelts.Belt = FarmBelts.belts()[0]

	for spot: Vector2 in [Vector2(40.0, 70.0), Vector2(-210.0, 33.0), Vector2(150.0, -260.0)]:
		assert_almost_eq(belt.to_grid(belt.from_grid(spot)).distance_to(spot), 0.0, 0.3)


func test_wheat_stands_flowers_bloom_and_the_ground_wears_the_crop() -> void:
	var seen: Dictionary = {}

	for belt in FarmBelts.belts():
		for cell in belt.cells:
			var crop: int = belt.cells[cell]
			var middle: Vector2 = belt.in_cell(cell, Vector2(0.4, 0.45))
			var corner: Vector2 = (middle / WildsGrass.TILE_SIZE).floor() * WildsGrass.TILE_SIZE
			var grid: Vector2 = (middle - corner) / WildsChunk.CELL

			if seen.has(crop) or FarmBelts.plot_at(middle.x, middle.y).x < 4.0:
				continue

			seen[crop] = true

			var samples: PackedVector2Array = WheatTufts.samples_in(corner, _terrain.clearing, 0)
			var tuft: Vector2 = WheatTufts.at(samples, grid, 1.0)

			if crop <= FarmBelts.Crop.BARLEY:
				assert_gt(tuft.x, 1.0, "wheat")
			else:
				assert_eq(tuft, Vector2(0.0, -crop))

			# Onde se cortou ou queimou a relva é baixa, da cor do chão e sem flor do mato.
			var is_straw: bool = crop in FarmBelts.STRAW
			var earth: Color = Color(0.3, 0.2, 0.1, 0.28)

			assert_eq(WheatTufts.flower_of(tuft, 0.9, 0.5) == 0.0, is_straw)
			assert_eq(WheatTufts.cut_share(tuft) < 1.0, is_straw)
			assert_eq(WildsRoadside.tuft_tint(_terrain.clearing, middle, earth) == earth, is_straw)
			assert_eq(
				FarmBelts.painted(middle.x, middle.y, Color.BLACK) != Color.BLACK,
				FarmBelts.COLORS.has(crop)
			)

	assert_gt(seen.size(), 8)
	assert_gt(FarmBelts.bloom_of(FarmBelts.Crop.LAVENDER, 0.1), 0.0)
	assert_eq(FarmBelts.bloom_of(FarmBelts.Crop.PASTURE, 0.1), 0.0)


func test_a_chunk_of_the_farm_grows_hedges_orchards_and_rows() -> void:
	var wanted: Dictionary[int, bool] = {
		FarmBelts.Crop.ORCHARD: false, FarmBelts.Crop.GREENS: false
	}

	for belt in FarmBelts.belts():
		for cell in belt.cells:
			var crop: int = belt.cells[cell]

			if not wanted.has(crop) or wanted[crop]:
				continue

			var middle: Vector2 = belt.in_cell(cell, Vector2.ONE * 0.5)
			var chunk: WildsChunk = WildsChunkBuilder.build(
				_terrain, Vector2i((middle / WildsChunk.SIZE).floor())
			)

			if crop == FarmBelts.Crop.GREENS:
				wanted[crop] = chunk.places.has(WildsPlaceParts.Part.CROP_ROW)
			else:
				wanted[crop] = chunk.flora.keys().any(
					func(key: int) -> bool: return WildsFlora.kind_of(key) in FarmBelts.FRUIT
				)

			assert_true(wanted[crop], FarmBelts.Crop.find_key(crop))


func test_every_pasture_is_fenced_and_has_its_cows() -> void:
	var fences: Array[RoadsidePlan.Run] = FarmPastures.fences(100)
	var pastures: Array[Array] = FarmPastures.pastures()
	var gates: int = 0

	assert_gt(pastures.size(), 4)
	assert_eq(fences.size(), pastures.size() * 4)

	for index in fences.size():
		var run: RoadsidePlan.Run = fences[index]

		assert_eq(run.number, 100 + index)

		for foot in run.feet.size() - 1:
			assert_almost_eq(run.feet[foot].distance_to(run.feet[foot + 1]), 3.0, 0.9)

		for foot in run.feet:
			assert_false(_terrain.clearing.is_road(foot.x, foot.y), "%s" % foot)

		for span in run.feet.size() - 1:
			gates += int(
				(
					RoadsideRun.piece_at(String(run.kind), run.number, span, run.feet.size() - 1)
					== RoadsideRun.GATE
				)
			)

	assert_gt(gates, 0, "somebody can walk in")

	for pasture in pastures:
		for spot: Vector2 in pasture[2]:
			assert_eq(int(FarmBelts.plot_at(spot.x, spot.y).y), FarmBelts.Crop.PASTURE)


func test_the_yards_stand_among_the_fields() -> void:
	var steads: int = 0

	for place in WaysidePlan.spots():
		if WaysidePlan.is_stead(place.kind):
			steads += 1
			assert_gt(FarmBelts.plot_at(place.at.x, place.at.y).x, 0.0, "%s" % place.at)

	assert_gt(steads, 14)


func test_the_empty_farm_is_dark() -> void:
	for place in WaysidePlan.spots():
		if place.kind == &"farm_left":
			var wayside: Wayside = Wayside.new(place, _terrain.height_at, null, null)

			add_child_autofree(wayside)
			assert_eq(wayside.find_children("*", "OmniLight3D", true, false).size(), 0)

			return


func test_somebody_at_every_farm_talks_and_no_two_say_the_same() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var heard: Array[Array] = []

	for place in WaysidePlan.spots():
		var says: Array = FarmWords.of(place)

		if not WaysidePlan.is_stead(place.kind) or place.kind == &"farm_left":
			assert_true(says.is_empty(), "%s %s" % [place.kind, place.at])
			continue

		assert_false(says.is_empty(), "%s %s" % [place.kind, place.at])
		assert_false(says in heard, str(says))
		heard.append(says)

		if heard.size() == 1:
			var wayside: Wayside = Wayside.new(place, _terrain.height_at, null, hero)

			add_child_autofree(wayside)
			hero.global_position = wayside.global_position
			wayside.folk.look_around()
			await wait_process_frames(6)

			var talk: Array[Node] = wayside.folk.find_children("Talk", "PlaceTalk", true, false)

			assert_eq(talk.size(), 1)
			(talk[0] as PlaceTalk).tell()
			assert_eq((talk[0] as PlaceTalk).words.text, says[0])

	assert_eq(heard.size(), 23)


func test_no_plot_has_a_step_of_rock() -> void:
	var worst: float = 0.0

	for belt in FarmBelts.belts():
		for cell in belt.cells:
			for step in 9:
				@warning_ignore("integer_division")
				var share: Vector2 = Vector2(step % 3, step / 3) * 0.45 + Vector2.ONE * 0.05
				var spot: Vector2 = belt.in_cell(cell, share)

				worst = maxf(worst, FarmBelts.off_share(spot.x, spot.y))

	assert_lt(worst, 0.02, "cinco metros de degrau viram menos de dez centímetros")
	assert_eq(FarmBelts.off_share(-9000.0, 9000.0), 1.0)
