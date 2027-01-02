extends GutTest
## O que acompanha as estradas do andar 1: em pé, seco, fora da pista e dos lugares, e de qualquer
## ponto da estrada, indo ou vindo, há algo à frente para olhar.

const WALK_STEP: float = 500.0
## Meio campo de visão e até onde uma peça ainda se distingue.
const HALF_VIEW: float = 0.62
const NEAR_VIEW: float = 170.0
const FAR_VIEW: float = 380.0
const SEEN_SHARE: float = 0.95

var _terrain: WildsTerrain


func before_all() -> void:
	_terrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, WildsClearing.hub_default())


func test_every_post_stands_dry_off_the_road_and_out_of_the_places() -> void:
	assert_gt(RoadsidePlan.runs().size(), 400)

	for run in RoadsidePlan.runs():
		for foot in run.feet:
			var what: String = "%s %d %s" % [run.kind, run.number, foot.round()]

			assert_gt(_terrain.clearing.trails.edge_at(foot.x, foot.y), 0.9, what)
			assert_false(_terrain.is_water_at(foot.x, foot.y), what)
			assert_false(_terrain._is_kept(foot.x, foot.y, 0.0), what)
			assert_false(WaysidePlan.is_kept(foot.x, foot.y, 0.0), what)


func test_there_is_something_ahead_all_along_the_roads() -> void:
	var seen: int = 0
	var bare: Array[Vector2] = []

	for line in RoadLine.all_of(_terrain.clearing.trails):
		var travelled: float = WALK_STEP * 0.5

		while travelled < line.length:
			for toward: float in [1.0, -1.0]:
				var here: Vector2 = line.point_at(travelled)

				if _has_a_sight(here, line.heading_at(travelled) * toward):
					seen += 1
				else:
					bare.append(here.round())

			travelled += WALK_STEP

	assert_gt(seen, int((seen + bare.size()) * SEEN_SHARE), "bare: %s" % str(bare))


func test_a_run_is_raised_span_by_span_with_its_front_to_the_road() -> void:
	for kind: StringName in [&"rail", &"drystone", &"chain"]:
		var of_kind: Array[RoadsidePlan.Run] = RoadsidePlan.runs().filter(
			func(it: RoadsidePlan.Run) -> bool: return it.kind == kind
		)
		var run: RoadsidePlan.Run = of_kind[0]
		var raised: RoadsideRun = RoadsideRun.new(run, _terrain.height_at, Roadsides.RUN_SEEN)
		var span: Transform3D = raised._span(
			raised._foot(run.feet[0]), raised._foot(run.feet[1])
		)
		var before: Vector3 = raised.position + span.origin + span.basis.z
		var behind: Vector3 = raised.position + span.origin - span.basis.z
		var trails: WildsTrails = _terrain.clearing.trails

		add_child_autofree(raised)
		assert_lt(trails.edge_at(before.x, before.z), trails.edge_at(behind.x, behind.z), kind)
		assert_gt(raised.find_children("*", "CollisionShape3D", true, false).size(), 2, kind)
		assert_eq(_near_spans(raised), run.feet.size(), "the spans and the last post")


func test_shared_endpoints_of_roadside_spans_sample_the_terrain_once() -> void:
	var run: RoadsidePlan.Run = RoadsidePlan.runs()[0]
	var sampled := PackedVector2Array()
	var ground := func(x: float, z: float) -> float:
		sampled.append(Vector2(x, z))
		return _terrain.height_at(x, z)
	var raised: RoadsideRun = autofree(RoadsideRun.new(run, ground, Roadsides.RUN_SEEN))

	assert_eq(sampled, run.feet, "same path order, each shared endpoint once")
	assert_eq(_near_spans(raised), run.feet.size(), "every span plus the last post")


func test_the_lone_pieces_are_raised_near_the_hero_and_gone_far_from_him() -> void:
	var hero: Node3D = add_child_autofree(Node3D.new())
	var sides: Roadsides = Roadsides.new(_terrain.height_at, null, hero)
	var kinds: Array[StringName] = []

	add_child_autofree(sides)
	sides.set_process(false)

	for single in RoadsidePlan.singles():
		if single.kind in kinds:
			continue

		kinds.append(single.kind)
		sides.look_around(single.at)
		assert_true(sides._singles.has(single.number), single.kind)
		sides.look_around(Vector2(90000.0, 0.0))
		assert_true(sides._singles.is_empty(), "gone")

	assert_eq(kinds.size(), RoadsidePlan.ROOM.size())


func _near_spans(raised: RoadsideRun) -> int:
	var count: int = 0

	for batch: MultiMeshInstance3D in raised.find_children("*", "MultiMeshInstance3D", true, false):
		if batch.visibility_range_begin == 0.0 and batch.cast_shadow == 0:
			count += batch.multimesh.instance_count

	return count


func _has_a_sight(here: Vector2, way: Vector2) -> bool:
	for place in WaysidePlan.spots():
		if _is_ahead(here, way, place.at, FAR_VIEW):
			return true

	for single in RoadsidePlan.singles():
		if _is_ahead(here, way, single.at, NEAR_VIEW):
			return true

	for run in RoadsidePlan.runs():
		if _is_ahead(here, way, run.middle, NEAR_VIEW):
			return true

	for place in _terrain.clearing.pads.places:
		if place.distance_to_core(here.x, here.y) < FAR_VIEW:
			return true

	return _terrain._is_kept(here.x, here.y, FAR_VIEW)


func _is_ahead(here: Vector2, way: Vector2, what: Vector2, reach: float) -> bool:
	return (
		here.distance_to(what) < reach and absf(way.angle_to(here.direction_to(what))) < HALF_VIEW
	)
