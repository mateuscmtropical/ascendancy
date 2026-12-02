extends GutTest
## O chão sarando e a colisão dele são feitos no motor (imagens inteiras), não amostra por amostra.

const SIZE: float = 24.0

var _ground: BlastGround


func before_each() -> void:
	_ground = BlastGround.new()
	_ground.size = SIZE
	_ground.vertices_per_meter = 2
	_ground.has_grass = false
	add_child_autofree(_ground)
	_ground.dig_crater(Vector3(1.5, 0.0, -2.0), 5.0, -2.0)
	_ground.scorch(Vector3(1.5, 0.0, -2.0), 8.0, 1.0)


func test_half_healed_ground_keeps_half_of_the_damage() -> void:
	var heights: PackedFloat32Array = _ground._heights.duplicate()
	var mask: PackedByteArray = _ground._mask.duplicate()
	var height_error: float = 0.0
	var mask_error: float = 0.0

	_ground._begin_heal()
	_ground._apply_heal_step(0.5)

	for index in heights.size():
		height_error = maxf(height_error, absf(_ground._heights[index] - heights[index] * 0.5))

	for index in mask.size():
		mask_error = maxf(mask_error, absf(_ground._mask[index] - mask[index] * 0.5))

	assert_lt(Array(heights).min(), -1.0, "cavou")
	assert_lt(height_error, 0.001, "metade da cratera, no fundo e na borda levantada")
	assert_lte(mask_error, 1.0, "metade do queimado e da brasa")


func test_the_collision_stands_on_the_height_of_every_whole_meter() -> void:
	var shape: HeightMapShape3D = _ground._collision_shape
	var corner: Vector3 = Vector3(-SIZE, 0.0, -SIZE) / 2.0
	var worst: float = 0.0

	for cell_index in shape.map_data.size():
		@warning_ignore("integer_division")
		var cell: Vector3 = Vector3(cell_index % shape.map_width, 0.0, cell_index / shape.map_width)

		worst = maxf(worst, absf(shape.map_data[cell_index] - _ground.height_at(corner + cell)))

	assert_lt(Array(shape.map_data).min(), -1.0, "a cratera chegou à colisão")
	assert_lt(worst, 0.01)
