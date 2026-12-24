extends GutTest
## As peças dos lugares do plano (world/wilds_place_*.gd) e a vista delas
## (features/wilds/wilds_place_view.gd): muro fechado fora os portões, posto tomado com trechos
## caídos e bandeira de bandido, forte com modelos próprios, cidade por quarteirão sem peça
## repetida, desenho com alcance e sumiço, sombra só perto e colisão só com o pedaço sólido.

const SEED: int = Wilds.DEFAULT_SEED
## O streamer carrega 6 anéis de 64 m: além disso nenhuma peça está na cena.
const LOADED_REACH: float = 6.0 * WildsChunk.SIZE
## Metros de um lado que as peças de muro podem deixar abertos além do vão do portão (emendas).
## O que o muro novo cobre (SPAN em tools_src/haven_works.py, para os dois lados do portão).
const HANDMADE_WALL: int = 102
const SEAM_SLACK: int = 2

var _terrain: WildsTerrain
var _probes: Dictionary[WildsPlace.Kind, WildsPlaceProbe] = {}


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED, 0, null)


func test_a_stone_wall_is_closed_except_for_its_gate() -> void:
	var spec: WildsPlaceWall.Spec = _stone_wall()
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.POST)
	var probe: WildsPlaceProbe = WildsPlaceProbe.new(_terrain, place)
	var open: Array[int]

	for chunk in probe.chunks:
		WildsPlaceWall.fill(WildsPlaceSink.new(place, chunk, _terrain), spec)

	open = WildsPlaceProbe.open_meters(spec.rect, probe.pieces(WildsPlaceParts.Part.STONE_BOX))

	for side in WildsPlaceWall.SIDES.size():
		var has_gate: bool = WildsPlaceWall.SIDES[side]["out"] == spec.gates[0]
		var gap: int = ceili(spec.gate_gap) if has_gate else 0

		assert_between(open[side], gap - SEAM_SLACK, gap + SEAM_SLACK, "side %d" % side)

	assert_eq(probe.count(WildsPlaceParts.Part.GATE), 1)
	assert_eq(probe.count(WildsPlaceParts.Part.TOWER_STONE), 4)


## Os muros e as casas do posto são da cena (WatchPost); nos pedaços do mundo ficam as sobras.
func test_only_the_taken_post_has_tents_fires_and_bandit_banners() -> void:
	var held: WildsPlaceProbe = _probe(WildsPlace.Kind.POST)
	var taken: WildsPlaceProbe = _probe(WildsPlace.Kind.POST_TAKEN)

	for part: int in [
		WildsPlaceParts.Part.BANNER_BANDIT,
		WildsOutlawParts.Part.TENT_RIDGE,
		WildsOutlawParts.Part.FIRE,
	]:
		assert_eq(held.count(part), 0)
		assert_gt(taken.count(part), 1)

	for probe: WildsPlaceProbe in [held, taken]:
		assert_eq(probe.count(WildsPlaceParts.Part.STONE_BOX), 0)
		assert_eq(probe.count(WildsAlleyParts.Part.YARD_WELL), 1)


func test_a_camp_is_drawn_with_its_own_models() -> void:
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.CAMP)
	var probe: WildsPlaceProbe = _probe(WildsPlace.Kind.CAMP)
	var simple: Array[int] = [
		WildsPlaceParts.Part.LOG,
		WildsPlaceParts.Part.TENT_A,
		WildsPlaceParts.Part.TENT_B,
		WildsPlaceParts.Part.FLAME,
		WildsPlaceParts.Part.STONE_BOX,
	]

	assert_eq(probe.count(WildsOutlawParts.Part.FIRE), 1)

	for part in simple:
		assert_eq(probe.count(part), 0, "no plain shapes left")

	for part: int in [
		WildsOutlawParts.Part.PALISADE,
		WildsOutlawParts.Part.STAKES,
		WildsOutlawParts.Part.ROCK_LONG,
		WildsOutlawParts.Part.ROCK_SHORT,
	]:
		var planned: Array = place.layout.pieces.filter(
			func(piece: Array) -> bool: return piece[0] == part
		)

		assert_eq(probe.count(part), planned.size(), "the chunks together hold the whole plan")


func test_the_stronghold_is_drawn_with_its_own_models() -> void:
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.STRONGHOLD)
	var probe: WildsPlaceProbe = _probe(WildsPlace.Kind.STRONGHOLD)
	var simple: Array[int] = [
		WildsPlaceParts.Part.TOWER_WOOD,
		WildsPlaceParts.Part.TENT_A,
		WildsPlaceParts.Part.TENT_B,
		WildsPlaceParts.Part.WOOD_BOX,
	]

	assert_eq(probe.count(WildsOutlawParts.Part.FORT_GATEHOUSE), 1)
	assert_eq(probe.count(WildsOutlawParts.Part.FORT_HALL), 1)

	for part in simple:
		assert_eq(probe.count(part), 0, "no plain shapes left")

	for part: int in [WildsOutlawParts.Part.FORT_WALL, WildsOutlawParts.Part.FORT_TOWER]:
		var planned: Array = place.layout.pieces.filter(
			func(piece: Array) -> bool: return piece[0] == part
		)

		assert_eq(probe.count(part), planned.size(), "the chunks together hold the whole plan")

	assert_gt(
		place.core_half, WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.CAMP).core_half * 2.0
	)


func test_a_village_has_a_low_stone_wall_with_two_gates() -> void:
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.VILLAGE)
	var probe: WildsPlaceProbe = _probe(WildsPlace.Kind.VILLAGE)
	var spec: WildsPlaceWall.Spec = WildsVillagePlan.wall_of(place)
	var wall: Array[Transform3D] = probe.pieces(WildsPlaceParts.Part.STONE_BOX)
	var open: Array[int] = WildsPlaceProbe.open_meters(spec.rect, wall)
	var gated: Array = open.filter(func(meters: int) -> bool: return meters > SEAM_SLACK)

	assert_eq(gated.size(), 2, "two gates, on opposite sides")
	assert_lt(wall[0].basis.get_scale().y, 2.0, "low wall")
	assert_eq(probe.count(WildsVillageTheme.of(place)[&"gate"]), 2, "an arch in each gap")


func test_the_big_city_is_walled_with_four_gates_blocks_and_its_landmarks() -> void:
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.CITY_BIG)
	var probe: WildsPlaceProbe = _probe(WildsPlace.Kind.CITY_BIG)
	var spec: WildsPlaceWall.Spec = WildsPlaceTown.wall_of(place)
	var open: Array[int] = WildsPlaceProbe.open_meters(
		spec.rect, probe.pieces(WildsPlaceParts.Part.STONE_BOX)
	)
	var houses: Array[Transform3D] = []
	var spots: Dictionary[Vector3i, bool] = {}
	var shops: int = 0

	for part: int in WildsHavenParts.HOMES:
		houses.append_array(probe.pieces(part))

	for part: int in WildsPlaceTown.SHOPS:
		shops += probe.count(part)

	for house in houses:
		spots[Vector3i((house.origin * 10.0).round())] = true

	for side in WildsPlaceWall.SIDES.size():
		# O lado sul é o de Glasshaven: portão e muro feitos à mão no lugar destas peças.
		var is_handmade: bool = WildsPlaceWall.SIDES[side]["out"] == Vector2.DOWN
		var gap: int = HANDMADE_WALL if is_handmade else ceili(spec.gate_gap)

		assert_between(open[side], gap - SEAM_SLACK, gap + SEAM_SLACK)

	assert_eq(probe.count(WildsPlaceParts.Part.GATE), 3)
	assert_eq(
		probe.count(WildsPlaceParts.Part.CATHEDRAL),
		1,
		"built once, whatever chunks touch the square"
	)
	assert_eq(probe.count(WildsPlaceParts.Part.CASARAO), 1)
	assert_eq(probe.count(WildsPlaceParts.Part.FOUNTAIN_LARGE), 1)
	assert_gt(shops, 3, "shops face the square")
	assert_gt(houses.size(), 400)
	assert_eq(spots.size(), houses.size(), "no block is generated twice by neighbor chunks")
	assert_gt(probe.count(WildsPlaceParts.Part.TOWER_STONE), 12)


func test_every_piece_lies_in_the_chunk_that_holds_it_and_on_its_floor() -> void:
	for kind: WildsPlace.Kind in [
		WildsPlace.Kind.CITY_MEDIUM, WildsPlace.Kind.CAMP, WildsPlace.Kind.POST_TAKEN
	]:
		var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, kind)

		for chunk in _probe(kind).chunks:
			_assert_pieces_inside(chunk, place)


func test_the_view_draws_each_piece_with_range_fade_and_shadow_only_when_near() -> void:
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.VILLAGE)
	var middle: Vector2 = place.center + Vector2(20.0, 20.0)
	var chunk: WildsChunk = WildsChunkBuilder.build(
		_terrain, Vector2i((middle / WildsChunk.SIZE).floor())
	)
	var view: WildsPlaceView = WildsPlaceView.build(chunk)
	var masses: Array = view.draws().filter(_is_part.bind(WildsPlaceParts.Part.PROXY))
	var houses: Array = view.draws().filter(
		func(draw: Node) -> bool:
			return (
				WildsPlaceParts.has_far_mass(draw.get_meta(&"part")) and draw is MultiMeshInstance3D
			)
	)

	add_child_autofree(view)
	assert_gt(houses.size(), 0)
	assert_eq(masses.size(), 1, "every far house of the chunk in one mesh")
	assert_eq(
		_shadow_masses_in(view).filter(_is_house_draw).size(), 1, "and their shadow in another"
	)
	assert_gt((masses[0] as MeshInstance3D).mesh.get_faces().size(), 0)

	for house: Node3D in houses:
		assert_eq(
			house.get_node(house.visibility_parent), masses[0], "shown while the mass is too near"
		)

	assert_eq(
		masses[0].visibility_range_fade_mode,
		GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED,
		"swapped at once: no see-through house"
	)

	for draw: GeometryInstance3D in view.draws().filter(
		func(draw: Node) -> bool: return not houses.has(draw) and not masses.has(draw)
	):
		assert_gt(draw.visibility_range_end, 0.0)
		assert_lte(
			draw.visibility_range_end, LOADED_REACH + WildsChunk.SIZE * 2.0, "past the loaded rings"
		)
		assert_eq(
			draw.visibility_range_fade_mode,
			(
				GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
				if WildsPlaceParts.near_of(draw.get_meta(&"part")) > 0.0
				else GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			),
			"the far shape of a tree comes in at once, under the leaving tree"
		)
		assert_true(
			not draw.visible or draw.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"far: no shadow"
		)

	view.set_shadowed(true)
	assert_true(_shadow_masses_in(view).all(func(mass: Node3D) -> bool: return mass.visible))
	assert_eq(houses[0].cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_eq(masses[0].cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	view.set_shadowed(false)
	assert_false(_shadow_masses_in(view).any(func(mass: Node3D) -> bool: return mass.visible))


func test_the_far_tree_stands_before_the_near_one_starts_to_fade() -> void:
	var near: MeshInstance3D = autofree(MeshInstance3D.new())
	var far: MeshInstance3D = autofree(MeshInstance3D.new())

	WildsPlaceView._fade(near, WildsPlaceParts.Part.UMBRELLA_PINE)
	WildsPlaceView._fade(far, WildsPlaceParts.Part.UMBRELLA_PINE_FAR)

	assert_lte(
		far.visibility_range_begin + far.visibility_range_begin_margin,
		near.visibility_range_end - near.visibility_range_end_margin,
		"no ghost of a tree in between"
	)


func test_boxes_collide_only_while_the_chunk_is_solid() -> void:
	var chunk: WildsChunk = _walled_chunk()
	var view: WildsChunkView = WildsChunkView.build(chunk)
	var places: WildsPlaceView = view.places()
	@warning_ignore("integer_division")
	var walls: int = (
		chunk.places[WildsPlaceParts.Part.STONE_BOX].size() / WildsChunk.TRANSFORM_FLOATS
	)

	add_child_autofree(view)
	assert_not_null(places)
	assert_false(places.is_solid())
	assert_eq(places.box_count(), 0)
	view.set_solid(true)
	assert_true(places.is_solid())
	assert_gt(places.box_count(), walls, "walls plus the tower")
	view.set_solid(false)
	assert_false(places.is_solid())
	view.set_shadowed(true)
	view.set_shadowed(false)


func test_a_wall_box_stands_where_the_wall_is_drawn() -> void:
	var chunk: WildsChunk = _walled_chunk()
	var view: WildsPlaceView = WildsPlaceView.build(chunk)
	var wall: Transform3D = WildsPlaceView._transform_at(
		chunk.places[WildsPlaceParts.Part.STONE_BOX], 0
	)
	var body: StaticBody3D
	var shape_node: CollisionShape3D

	add_child_autofree(view)
	view.set_solid(true)
	body = view.get_node("Body")
	shape_node = body.get_child(_first_index_of(chunk, WildsPlaceParts.Part.STONE_BOX))

	assert_almost_eq(
		(shape_node.shape as BoxShape3D).size, wall.basis.get_scale(), Vector3.ONE * 0.01
	)
	assert_almost_eq(
		shape_node.position,
		wall.origin + Vector3.UP * wall.basis.get_scale().y * 0.5,
		Vector3.ONE * 0.01
	)
	assert_eq(body.collision_layer, 1, "world layer")


func _probe(kind: WildsPlace.Kind) -> WildsPlaceProbe:
	if not _probes.has(kind):
		_probes[kind] = WildsPlaceProbe.new(_terrain, WildsPlaceProbe.place_of(_terrain, kind))

	return _probes[kind]


## Um muro de pedra em volta do posto do norte, com o portão ao sul.
static func _stone_wall() -> WildsPlaceWall.Spec:
	var place: WildsPlace = (
		PlaceCrew.places_of(WildsPlace.Kind.POST, WildsPlace.all_of(FloorLayout.of_floor(1)))[0]
	)
	var spec: WildsPlaceWall.Spec = WildsPlaceWall.Spec.new()

	spec.rect = place.core().grow(-3.0)
	spec.style = WildsPlaceWall.Style.STONE
	spec.thickness = 1.6
	spec.height = 6.5
	spec.piece_length = 8.0
	spec.gates = [Vector2.DOWN]
	spec.gate_gap = 22.4
	spec.gate_part = WildsPlaceParts.Part.GATE
	spec.tower_part = WildsPlaceParts.Part.TOWER_STONE

	return spec


func _walled_chunk() -> WildsChunk:
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.POST)
	var chunk: WildsChunk = _corner_chunk(WildsPlace.Kind.POST)

	WildsPlaceWall.fill(WildsPlaceSink.new(place, chunk, _terrain), _stone_wall())

	return chunk


## O pedaço do canto noroeste do miolo: tem muro e torre.
func _corner_chunk(kind: WildsPlace.Kind) -> WildsChunk:
	var place: WildsPlace = WildsPlaceProbe.place_of(_terrain, kind)
	var corner: Vector2 = place.center - Vector2.ONE * (place.core_half - 6.0)

	return WildsChunkBuilder.build(_terrain, Vector2i((corner / WildsChunk.SIZE).floor()))


func _assert_pieces_inside(chunk: WildsChunk, place: WildsPlace) -> void:
	var worst_out: float = 0.0
	var worst_lift: float = 0.0
	var origin: Vector3 = chunk.origin()

	for part: int in chunk.places:
		@warning_ignore("integer_division")
		for index in chunk.places[part].size() / WildsChunk.TRANSFORM_FLOATS:
			var at: Vector3 = WildsPlaceView._transform_at(chunk.places[part], index).origin
			var out: float = maxf(maxf(-at.x, -at.z), maxf(at.x, at.z) - WildsChunk.SIZE)
			# Fora do miolo a peça assenta no chão desenhado, que sobe com o morro.
			var spot: Vector2 = Vector2(origin.x + at.x, origin.z + at.z)
			var floor_here: float = maxf(
				place.floor_at(spot.x, spot.y), _terrain.height_at(spot.x, spot.y)
			)

			worst_out = maxf(worst_out, out)
			worst_lift = maxf(worst_lift, at.y - floor_here)

	assert_lte(worst_out, 0.0, "%s piece outside its chunk" % place.name)
	assert_lt(worst_lift, WildsPlaceKit.BANNER_LIFT + 0.1, "%s piece floating" % place.name)


## Quem faz a sombra das casas no lugar delas.
func _shadow_masses_in(view: WildsPlaceView) -> Array:
	return view.draws().filter(
		func(draw: GeometryInstance3D) -> bool:
			return draw.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	)


func _is_house_draw(draw: Node) -> bool:
	return WildsPlaceParts.is_house(draw.get_meta(&"part"))


func _is_part(draw: Node, part: int) -> bool:
	return draw.get_meta(&"part") == part


## Posição, na fila de caixas do corpo, da primeira caixa da peça `part`.
func _first_index_of(chunk: WildsChunk, part: int) -> int:
	var index: int = 0

	for other: int in chunk.places:
		if other == part:
			return index

		if WildsPlaceParts.collider_of(other)[0] != Vector3.ZERO:
			@warning_ignore("integer_division")
			index += chunk.places[other].size() / WildsChunk.TRANSFORM_FLOATS

	return -1
