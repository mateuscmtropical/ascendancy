extends GutTest

const Gesture = preload("res://features/hub/resident_gesture.gd")


func test_neck_angles_are_bounded_and_the_gesture_reaches_a_pose() -> void:
	for role in [
		"street",
		"guest",
		"bard",
		"welcome",
		"offer",
		"guard",
		"village",
		"road",
		"carter",
		"anchor",
		"glass",
		"market",
		"worker",
		"holdfast",
		"spire",
		"field",
		"hop",
		"couple"
	]:
		var peak := 0.0
		for frame in 481:
			var pose := Gesture.pose(role, frame / 60.0, (frame % 60) / 60.0, &"ual1/Idle")
			peak = maxf(peak, pose.length())
		assert_between(peak, 0.04, 0.31, role)


func test_greetings_finish_and_hop_does_not_pop_at_the_seam() -> void:
	for role in ["welcome", "offer"]:
		assert_eq(Gesture.pose(role, 0, 0, &""), Vector3.ZERO)
		assert_eq(Gesture.pose(role, 1.6, 0, &""), Vector3.ZERO)
	var clip := &"combat/Saci_Hop"
	assert_eq(Gesture.pose(&"hop", 0, 0, clip), Gesture.pose(&"hop", 0, 1, clip))
	assert_lt(Gesture.pose(&"hop", 0, 0.19, clip).x, 0.0)
	assert_gt(Gesture.pose(&"hop", 0, 0.83, clip).x, 0.0)


func test_couple_alternate_without_moving_both_heads_at_once() -> void:
	for moment in [1.0, 5.0]:
		var him := Gesture.pose(&"couple", moment, 0, &"combat/Couple_Embrace")
		var her := Gesture.pose(&"couple", moment, 0, &"combat/Couple_Lean")
		assert_ne(him.is_zero_approx(), her.is_zero_approx())
		assert_gt(him.y - her.y, 0.1)
