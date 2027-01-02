extends GutTest
## A fila para a frente grande deve manter os IDs da espiral escalar: o número também
## determina a fração do tick em que a última célula pega fogo.

const COLUMNS: int = 24
const SAMPLES: int = 37
const SAMPLE_SCALE: float = 2.0


func test_listed_fire_front_preserves_sparse_spiral_order_at_edges() -> void:
	var mask := PackedByteArray()
	mask.resize(SAMPLES * SAMPLES * BlastGround.MASK_CHANNELS)
	for i in SAMPLES * SAMPLES:
		mask[i * BlastGround.MASK_CHANNELS + BlastGround.BURN_CHANNEL] = (i * 37 + 13) % 256

	var origins: Array[Vector2] = [
		Vector2(-1.75, 0.5), Vector2(9.5, 7.25), Vector2(23.25, 23.5), Vector2(-18, -19),
		Vector2(40, 5), Vector2(41, 43), Vector2(0.5, 36)
	]
	for at in origins:
		for radius: float in [-3.5, 0.0, 3.5, 14.0, 17.25, 42.0]:
			var plan := FireFrontPlan.new()
			plan.front = Vector3(at.x, at.y, radius)
			plan._columns = COLUMNS
			plan._samples_per_side = SAMPLES
			plan._samples_per_cell = SAMPLE_SCALE
			plan._mask = mask
			plan._list()
			assert_eq(plan.orders, _reference(at, radius, mask), "%s, raio %s" % [at, radius])


func _reference(at: Vector2, radius: float, mask: PackedByteArray) -> PackedInt32Array:
	var ordered := PackedInt32Array()
	var last := FireFrontPlan.orders_of(radius)
	for i in last:
		var cell := FireFrontPlan.cell_at(at, i)
		var middle := Vector2(cell) + Vector2(0.5, 0.5)
		if not Rect2i(0, 0, COLUMNS, COLUMNS).has_point(cell) or middle.distance_to(at) > radius:
			continue
		var sample := Vector2i((middle * SAMPLE_SCALE).round())
		if Rect2i(0, 0, SAMPLES, SAMPLES).has_point(sample):
			var index := (sample.y * SAMPLES + sample.x) * BlastGround.MASK_CHANNELS
			if mask[index + BlastGround.BURN_CHANNEL] / 255.0 > FireGrid.FUEL_BURN_LIMIT:
				continue
		ordered.append(i)
	ordered.append(last)
	return ordered
