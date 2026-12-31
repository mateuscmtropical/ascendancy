extends GutTest


func test_flight_leans_toward_center_and_keeps_the_ground_pose_at_takeoff() -> void:
	var flock := SquareDoves.new()
	add_child_autofree(flock)
	var ground := flock._stand_of(0, 0.3)
	flock.scare()
	assert_true(ground.is_equal_approx(flock._stand_of(0, 0.3)))
	flock._flight = SquareDoves.FLIGHT_SECONDS * 0.5
	for index in SquareDoves.COUNT:
		var flight := flock._stand_of(index, 0.3)
		var inward := (SquareDoves.CENTER - flight.origin).slide(Vector3.UP).normalized()
		assert_gt(flight.basis.y.dot(inward), 0.3)
