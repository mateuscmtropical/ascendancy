extends GutTest
## Batidas na água (WaterHits): teto de anéis, validade e o formato que o shader lê.


func test_full_buffer_drops_the_oldest() -> void:
	var hits: WaterHits = WaterHits.new()

	for index in WaterHits.MAX_HITS + 3:
		hits.add(Vector2(index, 0.0), float(index), 1.0)

	assert_eq(hits.count(), WaterHits.MAX_HITS)
	assert_eq(hits.hit_at(0).x, 3.0, "as três mais velhas saíram")


func test_expire_removes_only_finished_rings() -> void:
	var hits: WaterHits = WaterHits.new()

	hits.add(Vector2.ZERO, 0.0, 0.0)
	hits.add(Vector2.ONE, 0.0, WaterHits.MAX_STRENGTH)

	assert_false(hits.expire(0.5), "ninguém acabou ainda")
	assert_true(hits.expire(WaterHits.life_of(0.0) + 0.1), "o fraco acabou")
	assert_eq(hits.count(), 1, "o forte dura mais")
	assert_true(hits.expire(WaterHits.life_of(WaterHits.MAX_STRENGTH) + 0.1))
	assert_eq(hits.count(), 0)


func test_strength_is_clamped() -> void:
	var hits: WaterHits = WaterHits.new()

	hits.add(Vector2.ZERO, 0.0, 99.0)

	assert_eq(hits.hit_at(0).w, WaterHits.MAX_STRENGTH)


func test_padded_always_has_the_uniform_size() -> void:
	var hits: WaterHits = WaterHits.new()

	assert_eq(hits.padded().size(), WaterHits.MAX_HITS)
	hits.add(Vector2(3.0, 4.0), 1.0, 2.0)

	assert_eq(hits.padded().size(), WaterHits.MAX_HITS)
	assert_eq(hits.padded()[0], Vector4(3.0, 4.0, 1.0, 2.0))
	assert_eq(hits.padded()[1].w, 0.0, "sobra com força 0")


func test_bigger_hits_live_longer() -> void:
	assert_gt(WaterHits.life_of(3.0), WaterHits.life_of(1.0))
