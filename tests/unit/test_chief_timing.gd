extends GutTest


func test_each_choreographed_contact_retains_an_exact_animation_key() -> void:
	var checked := 0
	for id: StringName in [&"mini_island", &"mini_east"]:
		var outfit: Dictionary = BossCatalog.of(id)["outfit"]
		var base: StrikeSequence = outfit["motion"]
		for name_key: StringName in outfit["moves"]:
			var move: Dictionary = outfit["moves"][name_key]
			if not move.has("motion_timing"):
				assert_same(BossOutfit._timing(base, move), base)
				continue
			var timing := BossOutfit._timing(base, move)
			assert_ne(timing, base)
			var clip := timing.build(move, outfit["clips"][name_key], BossOutfit.LIBRARIES)
			var times: Vector3 = move["motion_timing"]
			var hits: Array = move["strikes"]
			assert_almost_eq(clip.length, hits[-1].x + move["recover"] * times.z, 0.001)
			for hit: Vector4 in hits:
				assert_gte(clip.track_find_key(0, hit.x, Animation.FIND_MODE_APPROX), 0)
			checked += 1
	assert_eq(checked, 8)


func test_pose_tracks_are_strictly_ordered_and_stay_within_the_clip() -> void:
	var sets := [
		KingClips.STRIKES,
		MireClips.STRIKES,
		FrostmaneClips.STRIKES,
		IronhideClips.STRIKES,
		ForemanClips.STRIKES
	]
	for moves: Dictionary in sets:
		for move: StringName in moves:
			var spec: Dictionary = moves[move]
			var keys: Array = spec["keys"]
			var previous := -1.0
			for key: Array in keys:
				var t: float = key[0]
				assert_gt(t, previous, "%s at %s" % [move, t])
				assert_between(t, 0.0, float(spec["seconds"]), move)
				previous = t
