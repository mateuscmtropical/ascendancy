extends GutTest
## O shader soma as duas texturas (relevo e estrago). A caixa de desenho precisa conter essa
## superfície até quando uma segunda explosão escava o fundo da primeira.

const FIREBALL: float = ExplosionEffect.STRONG_RADIUS
const RADIUS: float = FIREBALL * ExplosionSpell.CRATER_SHARE
const DEPTH: float = FIREBALL * ExplosionSpell.CRATER_DEPTH_SHARE


func _ground(slope: bool = false) -> WildsScarGround:
	var ground: WildsScarGround = WildsScarGround.new()

	ground.size = 128.0
	ground.vertices_per_meter = 0.5
	ground.has_grass = false
	ground.position = Vector3(150, 17, 80)
	if slope:
		ground.relief = GroundRelief.new(PackedFloat32Array([-12.0, 20.0, 8.0, 40.0]), 128.0, 2)
	add_child_autofree(ground)
	return ground


func _box(ground: BlastGround) -> AABB:
	return (ground.get_node("Surface") as MeshInstance3D).custom_aabb


func _contains_surface(ground: BlastGround) -> void:
	var box: AABB = _box(ground)
	var lowest: float = INF
	var highest: float = -INF
	var count: int = ground._samples_per_side

	for row in count:
		for col in count:
			var point: Vector2 = Vector2(col, row) / ground.vertices_per_meter
			var height: float = ground.relief.height_at(point) + ground._heights[row * count + col]

			lowest = minf(lowest, height)
			highest = maxf(highest, height)

	assert_lte(box.position.y, lowest, "a caixa contém o fundo (altura local)")
	assert_gte(box.end.y, highest, "a caixa contém a borda levantada")
	assert_eq(Vector2(box.size.x, box.size.z), Vector2.ONE * ground.size)


func test_four_full_blasts_fit_on_flat_ground_and_healing_restores_the_original_box() -> void:
	var ground: WildsScarGround = _ground()
	var original: AABB = _box(ground)

	for shot in 4:
		ground.dig_crater(ground.global_position, RADIUS, DEPTH)
		gut.p(
			(
				"tiro %d: fundo %.3f, caixa %.3f"
				% [
					shot + 1,
					ground.height_at(ground.global_position) - ground.global_position.y,
					_box(ground).position.y
				]
			)
		)
		_contains_surface(ground)
		if shot == 0:
			assert_eq(_box(ground), original, "uma cratera rasa não infla a caixa")

	ground._begin_heal()
	ground._apply_heal_step(0.625)
	_contains_surface(ground)
	ground.restore()
	assert_eq(_box(ground), original)
	_contains_surface(ground)


func test_sliced_blasts_and_a_copied_crater_fit_on_a_slope() -> void:
	var old: WildsScarGround = _ground(true)
	var replacement: WildsScarGround = _ground(true)
	var spot: Vector3 = old.global_position + Vector3(-48, 0, -32)

	for shot in 4:
		for part in 5:
			old.dig_crater(spot, RADIUS, DEPTH, Vector2i(part, 5))
	_contains_surface(old)
	replacement.adopt_damage(old)
	assert_almost_eq(replacement.height_at(spot), old.height_at(spot), 0.001)
	_contains_surface(replacement)


func test_deep_groove_is_contained_after_settle() -> void:
	var ground: WildsScarGround = _ground()
	var center: Vector3 = ground.global_position

	ground.dig_groove(center - Vector3.RIGHT * 12, center + Vector3.RIGHT * 12, 3.0, 48.0)
	ground.settle_groove()
	assert_almost_eq(ground.height_at(center) - center.y, -48.0, 0.001)
	_contains_surface(ground)


func _flat_scar(side: int) -> WildsScar:
	var scar: WildsScar = WildsScar.new()
	var samples: int = roundi(side / WildsScar.CELL) + 1
	var heights: PackedFloat32Array = PackedFloat32Array()
	var colors: Image = Image.create(samples, samples, false, Image.FORMAT_RGBA8)

	heights.resize(samples * samples)
	scar._lay_out(Rect2(-side * 0.5, -side * 0.5, side, side), heights, colors)
	return scar


func test_forecast_keeps_its_deep_bounds_until_the_explosion_is_released() -> void:
	var older: WildsScar = _flat_scar(128)
	var next: WildsScar = _flat_scar(256)
	var caster: Node3D = add_child_autofree(Node3D.new())
	var forecast: WildsScarDraft

	add_child_autofree(older)
	for shot in 3:
		older.ground.dig_crater(Vector3.ZERO, RADIUS, DEPTH)
	forecast = WildsScarDraft.new(
		next, Vector4(0, 0, 0, FIREBALL), Vector2(RADIUS, DEPTH), caster, [older]
	)
	OwnThreads.wait_for(forecast.task)
	add_child_autofree(next)
	assert_eq(next.ground.height_at(Vector3.ZERO), 0.0, "a previsão ainda não alterou a superfície")
	assert_eq(_box(next.ground).position.y, -35.0)
	next.ground.show_blast(forecast)
	assert_lt(next.ground.height_at(Vector3.ZERO), -90.0, "o estrago copiado e o novo se somam")
	_contains_surface(next.ground)
