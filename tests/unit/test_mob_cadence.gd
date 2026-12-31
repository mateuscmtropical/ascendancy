extends GutTest


func test_stomp_tracks_the_hit_and_has_time_to_stand_up() -> void:
	var strike: Vector4 = CapArts.MURKCAP["moves"][&"stomp"]["strikes"][0]
	for hit: float in [strike.x, strike.x + 0.12]:
		assert_almost_eq(MurkcapModel.stomp_height(hit - 0.19, hit), MurkcapModel.TOP_HEIGHT, 0.001)
		assert_almost_eq(MurkcapModel.stomp_height(hit, hit), MurkcapModel.CROUCH, 0.001)
		assert_almost_eq(MurkcapModel.stomp_height(hit + 0.52, hit), MurkcapModel.STAND, 0.001)


func test_thorns_release_smoothly_and_drift_loops_at_rest() -> void:
	assert_eq(HoarArts.thorn_hold(INF), 0.0)
	assert_eq(HoarArts.thorn_hold(0.4), 1.0)
	assert_almost_eq(HoarArts.thorn_hold(0.57), 0.5, 0.001)
	assert_eq(HoarArts.thorn_hold(0.74), 0.0)
	assert_lt(HoarArts.drift_lift(0.14), 0.0)
	assert_gt(HoarArts.drift_lift(0.45), 0.2)
	assert_eq(HoarArts.drift_lift(0.0), HoarArts.drift_lift(1.0))


func test_thresher_drops_walk_remainder_and_keeps_contact_after_the_hit() -> void:
	var puppet := ThresherModel.new()
	autofree(puppet)
	var actor := Creature.new()
	autofree(actor)
	var artist := CreatureArtist.new(actor, {})
	artist._move = {"strikes": [Vector4(0.5, 1, 1, 1)]}
	artist._clock = 0.51
	artist._done = 1
	assert_eq(ThresherModel._strike_step(artist), 0.0)
	artist._clock = 0.61
	assert_gt(ThresherModel._strike_step(artist), 0.0)
	for hz in [30, 60, 120]:
		puppet._take_time(&"walk", false, 0.1, 1.0 / 9.0)
		var dt: float = 1.0 / hz
		assert_almost_eq(puppet._take_time(&"cut", false, dt, 0.0), dt, 0.00001)
		assert_eq(puppet._take_time(&"cut", true, dt, 0.0), 0.0)
