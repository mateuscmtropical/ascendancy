extends GutTest
## Relevo fixo por baixo do BlastGround (GroundRelief), estrago copiado de um chão para outro
## (adopt_damage, adopt_fire) e fogo que não pega onde não há o que queimar.

const SIZE: float = 16.0
const SPACING: float = 2.0


func test_relief_lifts_the_ground_and_the_crater_digs_on_top() -> void:
	var ground: BlastGround = _ground_on_slope(Vector3.ZERO)
	var corner: Vector3 = Vector3(-SIZE / 2.0, 0.0, -SIZE / 2.0)
	var middle_before: float = ground.height_at(Vector3.ZERO)

	assert_almost_eq(ground.height_at(corner), 0.0, 0.001, "canto no zero do relevo")
	assert_almost_eq(middle_before, SIZE / 2.0 * 0.25, 0.001, "rampa de 25% em x")

	ground.dig_crater(Vector3.ZERO, 3.0, 1.0)

	assert_almost_eq(ground.height_at(Vector3.ZERO), middle_before - 1.0, 0.1, "fundura somada")


func test_relief_interpolates_between_grid_samples() -> void:
	var relief: GroundRelief = GroundRelief.new(PackedFloat32Array([0, 2, 4, 6]), SIZE, 2)

	assert_almost_eq(relief.height_at(Vector2(SIZE / 2.0, SIZE / 2.0)), 3.0, 0.001)
	assert_eq(relief.span(), Vector2(0.0, 6.0))


func test_adopted_damage_lands_in_the_same_world_spot() -> void:
	var old: BlastGround = _ground_on_slope(Vector3.ZERO)
	var bigger: WildsScarGround = WildsScarGround.new()
	var spot: Vector3 = Vector3(2.0, 0.0, 1.0)
	var old_damage: float

	bigger.size = SIZE * 2.0
	bigger.has_grass = false
	bigger.position = Vector3(SIZE / 2.0, 0.0, 0.0)
	add_child_autoqfree(bigger)
	old.dig_crater(spot, 2.0, 1.0)
	old.scorch(spot, 3.0, 1.0)
	bigger.adopt_damage(old)

	old_damage = old.height_at(spot) - old.global_position.y - _relief_at(old, spot)

	assert_lt(old_damage, -0.5, "a cratera velha afundou")
	assert_almost_eq(bigger.height_at(spot) - bigger.global_position.y, old_damage, 0.05)
	assert_almost_eq(bigger.burn_at(spot), old.burn_at(spot), 0.01)
	assert_true(bigger.is_damaged())


func test_adopted_fire_keeps_burning_and_the_old_one_goes_out() -> void:
	var old: BlastGround = _ground_on_slope(Vector3.ZERO)
	var bigger: BlastGround = BlastGround.new()
	var old_fire: FireGrid = FireGrid.new()
	var new_fire: FireGrid = FireGrid.new()

	bigger.size = SIZE * 2.0
	bigger.has_grass = false
	add_child_autoqfree(bigger)
	old_fire.ground = old
	new_fire.ground = bigger
	add_child_autoqfree(old_fire)
	add_child_autoqfree(new_fire)
	old_fire.ignite(Vector3.ZERO, 2.0)
	new_fire.adopt_fire(old_fire)

	assert_eq(old_fire.burning_cell_count(), 0)
	assert_gt(new_fire.burning_cell_count(), 0)
	assert_true(new_fire.is_burning_at(Vector3(0.2, 0.0, 0.2)))


func test_a_big_adopted_fire_is_lit_a_few_cells_at_a_time() -> void:
	var old: BlastGround = _ground_on_slope(Vector3.ZERO)
	var old_fire: FireGrid = FireGrid.new()
	var new_fire: FireGrid = FireGrid.new()
	var burning: int

	old_fire.ground = old
	new_fire.ground = _ground_on_slope(Vector3.ZERO)
	add_child_autoqfree(old_fire)
	add_child_autoqfree(new_fire)
	old_fire.ignite(Vector3.ZERO, 4.0)
	old_fire.advance(0.01)
	burning = old_fire.burning_cell_count()
	new_fire.adopt_fire(old_fire)

	assert_gt(burning, FireGrid.KINDLE_PER_STEP)
	assert_lte(new_fire._cells.burning.size(), FireGrid.KINDLE_PER_STEP, "o resto fica para depois")

	for step in 5:
		new_fire.advance(FrameJobs.REFERENCE_SECONDS)

	assert_gt(new_fire._cells.burning.size(), FireGrid.KINDLE_PER_STEP, "todas acabam acesas")
	assert_true(new_fire._cells.adopted.is_empty())


func test_fire_stays_off_ground_without_fuel() -> void:
	var ground: BlastGround = _ground_on_slope(Vector3.ZERO)
	var fire: FireGrid = FireGrid.new()

	fire.ground = ground
	fire.has_fuel_at = func(world_point: Vector3) -> bool: return world_point.x > 0.0
	add_child_autoqfree(fire)
	fire.ignite(Vector3.ZERO, 3.0)

	assert_true(fire.is_burning_at(Vector3(1.5, 0.0, 0.5)))
	assert_false(fire.is_burning_at(Vector3(-1.5, 0.0, 0.5)), "sem combustível não pega")


## As montanhas não quebravam: na encosta a cratera só afundava uns metros. A explosão leva o que
## fica acima dela morro acima, e morro abaixo segue a cratera de sempre.
func test_a_blast_on_a_slope_tears_off_what_rises_above_it() -> void:
	var ground: BlastGround = _ground_on_slope(Vector3.ZERO)
	var flat: BlastGround = BlastGround.new()
	var radius: float = SIZE * 0.25
	var uphill: Vector3 = Vector3(radius * 0.7, 0.0, 0.0)
	var depth: float = 0.5
	var before: float = ground.height_at(uphill)

	for sample in ground.relief.heights.size():
		ground.relief.heights[sample] *= 6.0

	before = ground.height_at(uphill)
	flat.size = SIZE
	flat.has_grass = false
	add_child_autoqfree(flat)
	flat.dig_crater(Vector3.ZERO, radius, depth)
	ground.dig_crater(Vector3.ZERO, radius, depth)

	assert_lt(ground.height_at(uphill) - before, -radius * 0.5, "o morro acima dela some")
	assert_almost_eq(
		ground.height_at(-uphill) - _relief_at(ground, -uphill), flat.height_at(-uphill), 0.01
	)


func _ground_on_slope(at: Vector3) -> BlastGround:
	var ground: BlastGround = BlastGround.new()
	var per_side: int = roundi(SIZE / SPACING) + 1
	var heights: PackedFloat32Array = PackedFloat32Array()

	heights.resize(per_side * per_side)

	for sample in heights.size():
		heights[sample] = (sample % per_side) * SPACING * 0.25

	ground.size = SIZE
	ground.has_grass = false
	ground.position = at
	ground.relief = GroundRelief.new(heights, SPACING, per_side)
	add_child_autoqfree(ground)

	return ground


func _relief_at(ground: BlastGround, world_point: Vector3) -> float:
	var local: Vector3 = ground.to_local(world_point)

	return ground.relief.height_at(Vector2(local.x, local.z) + Vector2.ONE * ground.size / 2.0)
