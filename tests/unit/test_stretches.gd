extends GutTest
## Os lugares dos trechos em que a volta a pé não achou nada (tools_src/plan_stretches.gd): um de
## cada no andar, à vista da estrada, com palavras e boato próprios. E a estrada que corre na
## encosta de um rio é plana de lado a lado: subindo a trilha do morro o herói escorregava dela.

const KINDS: Array[StringName] = [
	&"lamp_wall",
	&"cart_scale",
	&"quintain",
	&"lost_millstone",
	&"chain_harp",
	&"sky_ladder",
	&"sword_row",
	&"boat_house",
	&"semaphore",
	&"boot_fence",
	&"bread_oven",
	&"old_ram",
]
## Metros da beira da pista até o lugar: mais longe, quem passa não o vê.
const BY_THE_ROAD: float = 18.0
const BANKED_ROADS: Array[String] = ["Woods Track", "Key Road"]
## Subida de lado a lado da pista (m por metro), medida a dois metros do meio.
const TILT: float = 0.2
const ASIDE: float = 2.0
const STEP: float = 6.0

var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func test_there_is_one_of_each_in_sight_of_its_road() -> void:
	for kind in KINDS:
		assert_true(WaysidePlan.is_single(kind), kind)

	for place in WaysidePlan.spots():
		if place.kind in KINDS:
			assert_lt(
				_terrain.clearing.trails.edge_at(place.at.x, place.at.y), BY_THE_ROAD, place.kind
			)


func test_each_has_its_own_words_and_a_rumour_that_leads_to_it() -> void:
	var told: Array[String] = []

	for kind in KINDS:
		assert_eq(WaysideWords.READ[kind].size(), 1, kind)
		assert_string_contains(RoadTalk.RUMOURS[kind], "%s", kind)
		assert_false(RoadTalk.RUMOURS[kind] in told, kind)
		told.append(RoadTalk.RUMOURS[kind])
		assert_eq(
			WaysideWords.SAID.has(kind),
			not WaysideRecipes.PEOPLE[kind].is_empty(),
			"%s talks" % kind
		)


func test_who_stands_there_says_the_words_of_the_place() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())

	for place in WaysidePlan.spots():
		if WaysideWords.SAID.has(place.kind):
			var wayside: Wayside = Wayside.new(place, _terrain.height_at, null, hero)

			add_child_autofree(wayside)
			assert_eq(Array(wayside.folk.says), WaysideWords.SAID[place.kind], place.kind)


func test_a_road_on_the_flank_of_a_river_is_level_across() -> void:
	for line in RoadLine.all_of(_terrain.clearing.trails):
		var travelled: float = STEP

		while travelled < line.length - STEP and line.name in BANKED_ROADS:
			var left: Vector2 = line.beside(travelled, -ASIDE)
			var right: Vector2 = line.beside(travelled, ASIDE)
			var rise: float = (
				_terrain.height_at(right.x, right.y) - _terrain.height_at(left.x, left.y)
			)

			assert_lt(absf(rise) / (ASIDE * 2.0), TILT, "%s at %.0f m" % [line.name, travelled])
			travelled += STEP
