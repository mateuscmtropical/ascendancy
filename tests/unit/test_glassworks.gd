extends GutTest
## Glasshaven's own landmarks (features/town/glassworks.gd): nothing of the first city's stands in
## another, the cone is open on four sides with people at work round its fire, and what is built
## stands on flat ground inside the square.

const CHEST: float = 1.2
## What people know the first city by.
const FIRST_CITY: Array[String] = [
	"art/town/cathedral", "art/town/casarao", "art/town/town_gate", "art/town/fountain_large"
]

var _city: WildsPlace
var _works: Glassworks
var _listener: Node3D


func before_all() -> void:
	_city = GlasshavenSite.place_among(
		WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null).clearing.pads.places
	)


func before_each() -> void:
	_listener = add_child_autofree(Node3D.new())
	_listener.position = _at(GlassworksSite.CONE + Vector2(0.0, 20.0))
	_works = Glassworks.new(_city, null, _listener)
	add_child_autofree(_works)


func test_no_landmark_of_the_first_city_stands_in_another_place() -> void:
	var others: Array = (
		WildsPlaceTown.SHOPS
		+ [WildsPlaceParts.Part.GLASS_GATE, WildsPlaceParts.Part.GLASS_TOWER]
		+ WildsVillageTheme.CONES[&"square"].values()
		+ WildsVillageTheme.DOMES[&"square"].values()
	)

	for part: int in WildsPlaceParts.SPECS.keys() + others:
		for known in FIRST_CITY:
			assert_false(
				known in str(WildsPlaceParts.spec_of(part).get("model", "")),
				WildsPlaceParts.name_of(part)
			)

	for part: int in others:
		assert_false(
			"art/town/houses" in str(WildsPlaceParts.spec_of(part)["model"]),
			WildsPlaceParts.name_of(part)
		)


func test_one_walks_into_the_cone_from_every_side_and_out_by_the_long_hall() -> void:
	var middle: Vector3 = _at(GlassworksSite.CONE) + Vector3.UP * CHEST

	await wait_physics_frames(2)

	for way: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.LEFT]:
		var hit: Dictionary = _ray(middle + way * 19.0, middle)

		assert_false(hit.is_empty())
		assert_lt((hit["position"] as Vector3).distance_to(middle), 6.8, "a wall at %s" % way)

	assert_true(
		_ray(middle + Vector3(1.7, 0.0, -9.0), middle + Vector3(1.2, 0.0, -32.0)).is_empty(),
		"from the fire to the back door"
	)


func test_the_avenue_goes_through_the_exchange() -> void:
	var front: Vector2 = GlassworksSite.exchange_of(_city)
	var from: Vector3 = Vector3(front.x, _city.floor_at(front.x, front.y) + CHEST, front.y - 6.0)

	await wait_physics_frames(2)
	assert_true(_ray(from, from + Vector3.BACK * 30.0).is_empty())
	assert_false(_ray(from + Vector3.RIGHT * 9.0, from + Vector3(9.0, 0.0, 30.0)).is_empty())


func test_it_stands_on_flat_ground_inside_the_square() -> void:
	var square: Rect2 = WildsPlaceTown.square_rect(_city)
	var middle: Vector2 = square.get_center()
	var level: float = _city.floor_at(middle.x, middle.y)

	for spot: Vector2 in [
		GlassworksSite.CONE + Vector2(-15.0, 15.0),
		GlassworksSite.CONE + Vector2(15.0, -15.0),
		GlassworksSite.CONE + GlassworksSite.HALL.position,
		GlassworksSite.FOUNTAIN,
	]:
		assert_true(square.has_point(middle + spot))
		assert_almost_eq(_city.floor_at(middle.x + spot.x, middle.y + spot.y), level, 0.05)

	for side: float in [-1.0, 1.0]:
		var end: Vector2 = GlassworksSite.exchange_of(_city) + Vector2(42.0 * side, 8.0)

		assert_almost_eq(_city.floor_at(end.x, end.y), level, 0.05)


func test_people_work_round_the_fire() -> void:
	var folk: Array[Node]

	await wait_until(func() -> bool: return _works.folk._recruits.is_empty(), 15.0)
	folk = _works.folk.members()
	assert_gt(folk.size(), 12)

	for person: Node3D in folk:
		var spot: Vector2 = Vector2(person.global_position.x, person.global_position.z)

		assert_gt(spot.distance_to(_works.folk.middle), 4.4, "nobody stands in the furnace")


func _at(spot: Vector2) -> Vector3:
	var at: Vector2 = GlassworksSite.middle_of(_city) + spot

	return Vector3(at.x, _city.floor_at(at.x, at.y), at.y)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _works.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to)
	)
