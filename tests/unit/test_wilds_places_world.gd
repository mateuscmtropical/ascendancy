extends GutTest
## Os lugares do plano do andar dentro do mundo aberto: o streamer liga colisão e sombra das peças
## só perto do foco, a relva e as miudezas ficam fora do miolo, nenhum rebanho nasce no chão limpo,
## os bandos de bandido seguem nos acampamentos, a cratera abre no chão achatado como no resto, e
## a clareira da vila inicial fica como era.

const SEED: int = Wilds.DEFAULT_SEED
const VIEW_RADIUS: int = 3
const SETTLE_SECONDS: float = 40.0
const FIREBALL: float = 3.0
const EDGE_TOLERANCE: float = 0.001
const VILLAGE_POINTS: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(-140.0, 10.0),
	Vector2(250.0, -3.0),
	Vector2(20.0, -150.0),
	Vector2(-60.0, 130.0),
	Vector2(400.0, 400.0),
]

var _terrain: WildsTerrain
var _camp: WildsPlace


func before_all() -> void:
	_terrain = WildsTerrain.new(SEED, 0, null)
	_camp = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.CAMP)


func test_the_streamer_makes_pieces_solid_and_shadowed_only_near_the_focus() -> void:
	var streamer: WildsStreamer = _streamer_at(_camp.center)
	var corner: Vector2 = _camp.center - Vector2.ONE * (_camp.core_half - 4.0)
	var near: WildsChunkView = streamer.views_in(Rect2(_camp.center, Vector2.ONE))[0]
	var far_spot: Vector2 = corner - Vector2.ONE * WildsChunk.SIZE * 2.0
	var far: WildsChunkView

	await wait_until(streamer.is_settled, SETTLE_SECONDS)
	far = streamer.views_in(Rect2(far_spot, Vector2.ONE))[0]

	assert_not_null(near.places(), "the camp's chunk draws its pieces")
	assert_true(near.places().is_solid(), "solid where the player stands")
	assert_gt(near.places().box_count(), 0)
	assert_null(far.places(), "two chunks past the core: nothing of the place")
	assert_false(far.is_solid(), "and no collision that far")


func test_pieces_two_rings_away_draw_without_collision_or_shadow() -> void:
	var away: Vector2 = _camp.center + Vector2(WildsChunk.SIZE * 3.0, 0.0)
	var streamer: WildsStreamer = _streamer_at(away)
	var views: Array[WildsChunkView]

	await wait_until(streamer.is_settled, SETTLE_SECONDS)
	views = streamer.views_in(Rect2(_camp.center, Vector2.ONE))

	assert_eq(views.size(), 1, "the camp is inside the loaded rings")
	assert_not_null(views[0].places())
	assert_false(views[0].places().is_solid(), "past solid_radius: no boxes")

	for draw: GeometryInstance3D in views[0].places().find_children(
		"*", "GeometryInstance3D", true, false
	):
		# A tree's shadow is a shape of its own, taken out of the scene when far.
		var throws_shadow: bool = (
			draw.visible and draw.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)

		assert_false(throws_shadow, "past shadow_radius: no shadow from %s" % draw.name)


func test_a_crater_opens_on_a_flattened_core_like_anywhere_else() -> void:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var scars: WildsScars = WildsScars.new()
	var center: Vector3 = Vector3(_camp.center.x + 9.0, _camp.levels[0], _camp.center.y + 9.0)
	var scar: WildsScar
	var edge: Vector2

	streamer.open_world(SEED)
	scars.streamer = streamer
	add_child_autoqfree(scars)
	streamer.load_around(center)
	scars.dig_crater(
		center, FIREBALL * ExplosionSpell.CRATER_SHARE, FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE
	)
	scars.scorch(center, FIREBALL * ExplosionSpell.SCORCH_SHARE, 1.0)
	scars.flush_jobs()
	scar = scars._scar_at(center)
	edge = scar.rect.position + scar.rect.size * Vector2(0.5, 0.0)

	assert_not_null(scar, "the pad takes a crater")
	assert_almost_eq(
		scar.ground.height_at(Vector3(edge.x, 0.0, edge.y)), _camp.levels[0], EDGE_TOLERANCE
	)
	assert_lt(scar.ground.height_at(center), _camp.levels[0] - 0.1, "dug below the pad")


func test_grass_and_clutter_stay_out_of_the_cores_only() -> void:
	var grass: WildsGrass = autofree(WildsGrass.new())
	var clearing: WildsClearing = _terrain.clearing
	var post: WildsPlace = WildsPlaceProbe.place_of(_terrain, WildsPlace.Kind.POST)
	var inside: Vector2 = post.center - Vector2.ONE * WildsGrass.TILE_SIZE * 0.5
	var wall_foot: Vector2 = (post.layout as WildsPostLayout).spot(20.0, WildsPostLayout.WALL)
	var outside: Vector2 = _camp.center + Vector2(_camp.core_half + 20.0, 0.0)

	grass.clearing = clearing
	assert_false(_is_turf(wall_foot), "no grass through the wall of a post")
	assert_false(grass._is_town_tile(inside), "but its yard is green")
	assert_false(_is_turf(_camp.center), "nor on the worn ground by the fire")
	assert_false(grass._is_town_tile(outside), "grass on the cleared ground around")
	assert_true(_is_turf(outside))
	assert_true(WildsClutter._is_excluded_by_clearing(_camp.center, clearing))
	assert_false(WildsClutter._is_excluded_by_clearing(Vector2(300.0, 250.0), clearing))


func test_only_bandits_are_born_inside_a_camp() -> void:
	var layout: FloorLayout = FloorLayout.of_floor(1)
	var strays: Array = CreatureWildSites.place(layout, RandomNumberGenerator.new()).filter(
		func(site: CreatureRings.Site) -> bool:
			return (
				site.species != Creature.Species.BANDIT
				and layout.is_in_camp(Vector2(site.spot.x, site.spot.z))
			)
	)

	assert_eq(strays.size(), 0)


func test_bandit_bands_still_stand_at_every_camp_and_inside_its_cleared_ground() -> void:
	var layout: FloorLayout = FloorLayout.of_floor(1)
	var sites: Array[CreatureRings.Site] = CreatureWildSites.place(
		layout, RandomNumberGenerator.new()
	)
	var bandits: Array = sites.filter(
		func(site: CreatureRings.Site) -> bool: return site.species == Creature.Species.BANDIT
	)

	for place in _terrain.clearing.pads.places:
		var here: Array = bandits.filter(
			func(site: CreatureRings.Site) -> bool:
				return place.clear().has_point(Vector2(site.spot.x, site.spot.z))
		)
		var is_bandit_ground: bool = (
			place.kind
			in [WildsPlace.Kind.CAMP, WildsPlace.Kind.STRONGHOLD, WildsPlace.Kind.POST_TAKEN]
		)

		if is_bandit_ground:
			assert_gt(here.size(), 0, "%s keeps its bandits" % place.name)
		else:
			assert_eq(here.size(), 0, "%s has no bandit band" % place.name)


func test_the_village_clearing_is_what_it_was_before_the_places() -> void:
	var shared: WildsClearing = WildsClearing.hub_default()
	var own: WildsClearing = WildsTerrain.new(SEED, 0, shared).clearing

	assert_eq(own.footprint_rects, shared.footprint_rects)
	assert_eq(own.cutout_rects, shared.cutout_rects)
	assert_eq(own.open_rects, shared.open_rects)
	assert_eq(own.blend_width, shared.blend_width)
	assert_eq(own.ground_height, shared.ground_height)
	assert_eq(own.built_rects(), shared.built_rects(), "far grass reads the same rectangles")

	for point in VILLAGE_POINTS:
		assert_eq(own.wilds_share(point.x, point.y), shared.wilds_share(point.x, point.y))
		assert_eq(own.is_excluded(point.x, point.y), shared.is_excluded(point.x, point.y))
		assert_eq(own.is_built(point.x, point.y), shared.is_built(point.x, point.y))
		assert_eq(
			own.blend_height(point.x, point.y, 31.5), shared.blend_height(point.x, point.y, 31.5)
		)
		assert_eq(
			own.flora_share(point.x, point.y, WildsClearing.FLORA_TREE_START),
			shared.flora_share(point.x, point.y, WildsClearing.FLORA_TREE_START)
		)


## O mundo sem vila ganhou clareira (a dos lugares): a relva e as miudezas leem a do relevo, e o
## som segue com a que o andar deu (null sem vila), como antes.
func test_the_open_world_hands_the_terrain_clearing_to_grass_and_clutter_only() -> void:
	var code: String = FileAccess.get_file_as_string("res://features/wilds/open_world.gd")

	assert_true("_ground_clearing = streamer.terrain.clearing" in code)
	assert_true("grass.clearing = _ground_clearing" in code)
	assert_true("clutter.clearing = _ground_clearing" in code)
	assert_true("soundscape.clearing = _clearing" in code, "town music only at the village")
	assert_true("streamer.open_world(world_seed, floor_index, clearing)" in code)


func _streamer_at(spot: Vector2) -> WildsStreamer:
	var streamer: WildsStreamer = add_child_autoqfree(WildsStreamer.new())
	var focus: Node3D = add_child_autoqfree(Node3D.new())
	var ground: Vector3

	streamer.view_radius = VIEW_RADIUS
	streamer.open_world(SEED)
	ground = Vector3(spot.x, streamer.terrain.height_at(spot.x, spot.y), spot.y)
	focus.global_position = ground
	streamer.focus = focus
	streamer.load_around(ground)

	return streamer


func _is_turf(spot: Vector2) -> bool:
	return WildsRoadside.is_turf(_terrain.clearing, null, spot, 0.0)
