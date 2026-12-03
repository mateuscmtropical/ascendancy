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
	_ground.dig_crater(Vector3(1.5, 0.0, -2.0), 5.0, 2.0)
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
	var shape: HeightMapShape3D = _ground._body.shape
	var corner: Vector3 = Vector3(-SIZE, 0.0, -SIZE) / 2.0
	var worst: float = 0.0

	for cell_index in shape.map_data.size():
		@warning_ignore("integer_division")
		var cell: Vector3 = Vector3(cell_index % shape.map_width, 0.0, cell_index / shape.map_width)

		worst = maxf(worst, absf(shape.map_data[cell_index] - _ground.height_at(corner + cell)))

	assert_lt(Array(shape.map_data).min(), -1.0, "a cratera chegou à colisão")
	assert_lt(worst, 0.01)


## A borda da cratera sobe metros num quadro, e a cova que sara também: quem está em cima ia parar
## embaixo do mundo e caía para sempre. Quem já está embaixo (uma cripta) fica onde está.
func test_rising_ground_carries_who_stands_on_it() -> void:
	var on_the_rim: Node3D = _rider(Vector3(1.5, 0.0, 4.0))
	var below_the_ground: Node3D = _rider(Vector3(1.5, -6.0, 4.0))
	var in_the_hole: Node3D

	_ground.dig_crater(Vector3(1.5, 0.0, -2.0), 5.0, 8.0)
	assert_gte(on_the_rim.position.y, _ground.height_at(on_the_rim.position), "subiu com a borda")
	assert_gt(on_the_rim.position.y, 0.5)
	assert_eq(below_the_ground.position.y, -6.0)

	in_the_hole = _rider(Vector3(1.5, _ground.height_at(Vector3(1.5, 0.0, -2.0)), -2.0))
	assert_lt(in_the_hole.position.y, -5.0)
	_ground.restore()
	assert_gte(in_the_hole.position.y, 0.0, "a cova fechou embaixo dele")


func _rider(spot: Vector3) -> Node3D:
	var rider: Node3D = Node3D.new()

	rider.position = spot
	rider.add_to_group(BlastGroundBody.RIDER_GROUP)
	add_child_autofree(rider)

	return rider


## Debaixo de uma cratera enorme a grade é larga (uma amostra a cada 2 m): quem anda nela tem de
## pisar na altura que se vê.
func test_a_wide_grid_collides_where_it_is_drawn() -> void:
	var wide: WildsScarGround = _wide_ground()
	var space: PhysicsDirectSpaceState3D = wide.get_world_3d().direct_space_state
	var spots: Array[Vector3] = [Vector3(500, 0, 0), Vector3(520, 0, 8), Vector3(470, 0, -32)]

	wide.dig_crater(Vector3(500, 0, 0), 50.0, 12.0)
	await wait_physics_frames(2)

	for spot in spots:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			spot + Vector3.UP * 60.0, spot + Vector3.DOWN * 60.0, Destruction.WORLD_LAYER
		)
		var hit: Dictionary = space.intersect_ray(query)

		assert_almost_eq(hit.get("position", Vector3.INF).y, wide.height_at(spot), 0.1)

	assert_lt(wide.height_at(spots[0]), -10.0, "cavou de verdade")


func test_a_wide_grid_keeps_the_crater_of_a_fine_one() -> void:
	var fine: BlastGround = BlastGround.new()
	var wide: WildsScarGround = _wide_ground()
	var center: Vector3 = Vector3(510.0, 0.0, -20.0)

	fine.size = 64.0
	fine.vertices_per_meter = 2.0
	fine.has_grass = false
	fine.position = center
	add_child_autofree(fine)
	fine.dig_crater(center, 20.0, 6.0)
	wide.adopt_damage(fine)

	for offset: Vector3 in [Vector3.ZERO, Vector3(10, 0, 0), Vector3(-4, 0, 14)]:
		assert_almost_eq(wide.height_at(center + offset), fine.height_at(center + offset), 0.05)
		assert_almost_eq(wide.burn_at(center + offset), fine.burn_at(center + offset), 0.05)


func _wide_ground() -> WildsScarGround:
	var wide: WildsScarGround = WildsScarGround.new()

	wide.size = 160.0
	wide.vertices_per_meter = 0.5
	wide.has_grass = false
	wide.position = Vector3(500, 0, 0)
	add_child_autofree(wide)

	return wide
