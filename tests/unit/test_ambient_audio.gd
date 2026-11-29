extends GutTest
## Cantos soltos (AmbientCalls) e vozes da água (WaterVoices).


func _strip(start: Vector2, finish: Vector2, half_width: float, level: float) -> PackedFloat32Array:
	var strip: PackedFloat32Array = PackedFloat32Array(
		[start.x, start.y, finish.x, finish.y, half_width, half_width, level, level]
	)

	strip.append_array(PackedFloat32Array([0.0, 0.0, 0.0, 0.0]))

	return strip


func test_a_call_lands_on_the_ring_around_the_listener() -> void:
	var center: Vector3 = Vector3(10.0, 2.0, -5.0)
	var spot: Vector3 = AmbientCalls.spot_around(center, PI / 2.0, 20.0, 6.0)

	assert_almost_eq(Vector2(spot.x - center.x, spot.z - center.z).length(), 20.0, 0.001)
	assert_almost_eq(spot.y, 8.0, 0.001)


func test_calls_never_sing_with_zero_chance_and_do_sing_with_full_chance() -> void:
	var calls: AmbientCalls = AmbientCalls.new()
	var listener: Node3D = Node3D.new()
	var sang: bool = false

	calls.calls = [AudioStreamWAV.new()]
	calls.gap_seconds = Vector2(1.0, 1.0)
	add_child_autofree(listener)
	add_child_autofree(calls)
	calls.listener = listener

	assert_false(calls.advance(100.0, 0.0), "chance 0 waits forever")

	sang = calls.advance(1.5, 1.0)

	assert_true(sang)
	assert_false(calls.advance(0.5, 1.0), "the next call waits a whole gap again")


func test_the_stream_voice_sits_on_the_bank_nearest_the_listener() -> void:
	var strips: PackedFloat32Array = _strip(Vector2(0, 0), Vector2(100, 0), 4.0, 3.0)
	var shore: Vector4 = WaterVoices.shore_of(strips, 0, Vector2(30.0, 20.0))

	assert_almost_eq(shore.x, 30.0, 0.001)
	assert_almost_eq(shore.z, 4.0, 0.001, "on the bank, half a width from the axis")
	assert_almost_eq(shore.y, 3.0, 0.001, "at the water level")
	assert_eq(int(shore.w), WaterVoices.Kind.STREAM)


func test_a_lake_is_a_strip_with_no_length() -> void:
	var strips: PackedFloat32Array = _strip(Vector2(50, 50), Vector2(50, 50), 12.0, 1.0)
	var shore: Vector4 = WaterVoices.shore_of(strips, 0, Vector2(50.0, 80.0))

	assert_eq(int(shore.w), WaterVoices.Kind.LAKE)
	assert_almost_eq(shore.z, 62.0, 0.001)


func test_standing_in_the_water_puts_the_voice_at_the_feet() -> void:
	var strips: PackedFloat32Array = _strip(Vector2(0, 0), Vector2(100, 0), 6.0, 0.0)
	var shore: Vector4 = WaterVoices.shore_of(strips, 0, Vector2(40.0, 2.0))

	assert_almost_eq(Vector2(shore.x, shore.z), Vector2(40.0, 2.0), Vector2.ONE * 0.001)


func test_the_real_rivers_give_voices_nearest_first_and_within_reach() -> void:
	var terrain: WildsTerrain = WildsTerrain.new(Wilds.DEFAULT_SEED, 0, null)
	var found: Array[Vector4] = []
	var probe: Vector3 = Vector3.ZERO
	var previous: float = 0.0

	for attempt in 60:
		probe = Vector3(attempt * 97.0, 0.0, attempt * -53.0)
		found = WaterVoices.nearest_water(terrain.rivers, probe, WaterVoices.VOICE_COUNT)

		if found.size() > 1:
			break

	assert_gt(found.size(), 0, "some water near one of the probes")

	for shore in found:
		var distance: float = Vector2(shore.x - probe.x, shore.z - probe.z).length()

		assert_true(distance <= WaterVoices.REACH + 0.001)
		assert_true(distance >= previous - 0.001, "nearest first")
		previous = distance
