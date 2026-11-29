extends GutTest

const SIZE: float = 12.0
const SAMPLES: int = 49
const FLOATS_PER_INSTANCE: int = 16


func test_every_tuft_reads_the_ground_sample_right_under_it() -> void:
	var grass: GrassCover = _covered_grass()
	var buffer: PackedFloat32Array = grass.multimesh.buffer
	var meters_per_sample: float = SIZE / float(SAMPLES - 1)
	var worst_miss: float = 0.0

	for index in grass.multimesh.instance_count:
		var offset: int = index * FLOATS_PER_INSTANCE
		var spot: Vector2 = Vector2(buffer[offset + 3], buffer[offset + 11])
		var sample_uv: Vector2 = Vector2(buffer[offset + 12], buffer[offset + 13])
		var sampled_spot: Vector2 = (
			(sample_uv * SAMPLES - Vector2(0.5, 0.5)) * meters_per_sample
			- Vector2(SIZE, SIZE) / 2.0
		)

		worst_miss = maxf(worst_miss, spot.distance_to(sampled_spot))

	assert_lt(worst_miss, 0.001)


func test_tufts_fill_the_square_and_only_some_flower() -> void:
	var grass: GrassCover = _covered_grass()
	var buffer: PackedFloat32Array = grass.multimesh.buffer
	var count: int = grass.multimesh.instance_count
	var flowers: int = 0
	var bounds: Rect2 = Rect2(Vector2(buffer[3], buffer[11]), Vector2.ZERO)

	for index in count:
		var offset: int = index * FLOATS_PER_INSTANCE

		flowers += int(buffer[offset + 15] > 0.0)
		bounds = bounds.expand(Vector2(buffer[offset + 3], buffer[offset + 11]))

	assert_eq(count, int(pow(floorf(SIZE / grass.spacing), 2.0)))
	assert_gt(bounds.size.x, SIZE * 0.95)
	assert_lt(bounds.size.x, SIZE)
	assert_between(float(flowers) / count, 0.02, 0.1)


func test_blast_ground_grows_grass_unless_told_not_to() -> void:
	var grassy: BlastGround = BlastGround.new()
	var bare: BlastGround = BlastGround.new()

	grassy.size = SIZE
	bare.size = SIZE
	bare.has_grass = false
	add_child_autofree(grassy)
	add_child_autofree(bare)

	assert_not_null(grassy.get_node_or_null("Grass"))
	assert_null(bare.get_node_or_null("Grass"))


func _covered_grass() -> GrassCover:
	var grass: GrassCover = GrassCover.new()
	var blank: ImageTexture = ImageTexture.create_from_image(
		Image.create(SAMPLES, SAMPLES, false, Image.FORMAT_RF)
	)

	add_child_autofree(grass)
	grass.cover(SIZE, blank, blank, SAMPLES)

	return grass
