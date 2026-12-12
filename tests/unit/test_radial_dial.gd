extends GutTest

const REACH: float = RadialDial.AIM_REACH


func test_nothing_lights_near_the_middle_or_without_slices() -> void:
	assert_eq(RadialDial.index_at(Vector2.ZERO, 3), -1)
	assert_eq(RadialDial.index_at(Vector2(0.0, -RadialDial.AIM_DEAD_ZONE * 0.5), 3), -1)
	assert_eq(RadialDial.index_at(Vector2(0.0, -REACH), 0), -1)


func test_three_slices_start_at_the_top_and_go_clockwise() -> void:
	assert_eq(RadialDial.index_at(Vector2(0.0, -REACH), 3), 0, "up")
	assert_eq(RadialDial.index_at(Vector2(0.866, 0.5) * REACH, 3), 1, "lower right")
	assert_eq(RadialDial.index_at(Vector2(-0.866, 0.5) * REACH, 3), 2, "lower left")


func test_eight_slices_each_light_in_their_own_direction() -> void:
	for index in 8:
		var pointer: Vector2 = Vector2.UP.rotated(TAU * index / 8.0) * REACH

		assert_eq(RadialDial.index_at(pointer, 8), index, "slice %d" % index)


func test_a_single_slice_takes_every_direction() -> void:
	assert_eq(RadialDial.index_at(Vector2(0.0, REACH), 1), 0)
	assert_eq(RadialDial.index_at(Vector2(-REACH, 0.0), 1), 0)


func test_pointing_moves_the_pointer_and_stops_at_the_reach() -> void:
	var dial: RadialDial = RadialDial.new()

	add_child_autofree(dial)
	dial.names = PackedStringArray(["a", "b", "c"])
	dial.colors = PackedColorArray([Color.RED, Color.GREEN, Color.BLUE])
	dial.point(Vector2(0.0, -REACH * 5.0))

	assert_eq(dial.selected_index, 0)
	assert_almost_eq(dial.aim.length(), REACH, 0.01, "the pointer never goes past the reach")

	dial.reset()

	assert_eq(dial.selected_index, -1)
	assert_eq(dial.aim, Vector2.ZERO)


func test_slices_count_as_available_unless_the_callable_says_no() -> void:
	var dial: RadialDial = RadialDial.new()

	add_child_autofree(dial)

	assert_true(dial.is_slice_available(0), "no callable: everything counts")

	dial.is_available = func(index: int) -> bool: return index == 1

	assert_false(dial.is_slice_available(0))
	assert_true(dial.is_slice_available(1))


func test_the_dial_fills_the_screen_so_it_draws_in_the_middle() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	var dial: RadialDial = RadialDial.new()

	add_child_autofree(layer)
	layer.add_child(dial)
	await wait_frames(1)

	assert_eq(dial.size, Vector2(get_viewport().get_visible_rect().size), "not stuck at 0x0")
