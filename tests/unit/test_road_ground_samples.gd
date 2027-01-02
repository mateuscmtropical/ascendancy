extends GutTest


func test_clear_ground_keeps_each_original_height_probe_in_order() -> void:
	var ground := RoadGround.new()
	var taps: Array[Vector2] = []
	ground.height = func(x: float, z: float) -> float:
		taps.append(Vector2(x, z))
		return 0.0
	ground.is_water = func(_x: float, _z: float) -> bool: return false
	for center: Vector2 in [Vector2(-320.5, 911.75), Vector2.ZERO, Vector2(0.0001, -0.0003)]:
		for radius: float in [0.0, 0.125, 4.5, 12.0]:
			taps.clear()
			var expected: Array[Vector2] = [center]
			for step in RoadGround.RING_STEPS:
				expected.append(center + Vector2.from_angle(TAU * step / RoadGround.RING_STEPS) * radius)
			assert_true(ground.is_good(center, radius))
			assert_eq(taps, expected)


func test_place_boundary_uses_the_original_strict_distance() -> void:
	var ground := RoadGround.new()
	var place := WildsPlace.new()
	place.center = Vector2(-16, 20)
	place.core_half = 10.0
	ground.places.append(place)
	var boundary := place.center + Vector2.RIGHT * (place.core_half + RoadGround.CLEAR_OF_PLACES)
	assert_true(ground.is_near_place(boundary - Vector2(0.002, 0.0)))
	assert_false(ground.is_near_place(boundary))
	assert_false(ground.is_near_place(boundary + Vector2(0.002, 0.0)))
