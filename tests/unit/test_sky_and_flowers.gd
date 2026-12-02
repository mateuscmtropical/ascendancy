extends GutTest
## Testes dos campos de papoulas/flores silvestres (features/wilds/wilds_grass.gd) e dos extremos
## de cor de dia, crepusculo e noite do ceu (features/sky/day_night_cycle.gd + sky.gdshader).

const SEED: int = 20261128
const OTHER_SEED: int = 77
const SKY_SHADER: Shader = preload("res://art/shaders/sky.gdshader")


func test_poppy_cornflower_and_mixed_fields_appear_as_coherent_patches() -> void:
	var grass_node: WildsGrass = WildsGrass.new()
	var grass: WildsGrass
	var poppy_code: float = WildsGrass.poppy_code()
	var cornflower_code: float = GrassCover.flower_code(WildsFlowerFields.CORNFLOWER_KIND)
	var daisy_code: float = GrassCover.flower_code(WildsFlowerFields.DAISY_KIND)
	var stats: Dictionary

	grass_node.world_seed = SEED
	grass = add_child_autofree(grass_node)
	stats = _survey_flower_fields(grass, poppy_code, cornflower_code, daisy_code)

	assert_almost_eq(poppy_code, 1.0, 0.001, "codigo da papoula bate com a cor 4 do shader")
	assert_gt(stats["poppy_in_poppy_field"], 20, "campos de papoula tem papoulas vermelhas densas")
	assert_gt(stats["blue_in_cornflower_field"], 20, "campos azuis tem centaureas densas")
	assert_gt(stats["mixed_poppies"], 5, "prados mistos tem papoulas")
	assert_gt(stats["mixed_blues"], 5, "prados mistos tem centaureas")
	assert_gt(stats["mixed_daisies"], 3, "prados mistos tem margaridas")
	assert_gt(stats["coherence"], 0.85, "campos de flores sao manchas largas, nao ruido uniforme")


func test_flower_fields_are_deterministic_and_skip_town_roads_and_shore() -> void:
	var first_node: WildsGrass = WildsGrass.new()
	var again_node: WildsGrass = WildsGrass.new()
	var other_node: WildsGrass = WildsGrass.new()
	var first: WildsGrass
	var again: WildsGrass
	var other: WildsGrass
	var clearing: WildsClearing = WildsClearing.hub_default()
	var terrain: WildsTerrain = WildsTerrain.new(SEED, 0, clearing)
	var chunk: WildsChunk = WildsChunkBuilder.build(terrain, Vector2i(-3, -1))
	var tile: Vector2i = Vector2i(-9, -4)
	var corner: Vector2 = Vector2(tile) * WildsGrass.TILE_SIZE
	var samples: Dictionary
	var buffer_a: PackedFloat32Array
	var buffer_b: PackedFloat32Array
	var buffer_other: PackedFloat32Array
	var violations: int

	first_node.world_seed = SEED
	first_node.clearing = clearing
	again_node.world_seed = SEED
	again_node.clearing = clearing
	other_node.world_seed = OTHER_SEED
	other_node.clearing = clearing
	first = add_child_autofree(first_node)
	again = add_child_autofree(again_node)
	other = add_child_autofree(other_node)
	samples = first._tile_samples(chunk, corner)
	buffer_a = first._tuft_buffer(tile, corner, samples, true)
	buffer_b = again._tuft_buffer(tile, corner, samples, true)
	buffer_other = other._tuft_buffer(tile, corner, samples, true)
	violations = _count_forbidden_flower_tufts(buffer_a, chunk, corner, clearing)

	assert_gt(buffer_a.size(), 0)
	assert_eq(buffer_a, buffer_b, "mesma semente gera exatamente as mesmas flores")
	assert_ne(buffer_a, buffer_other, "outra semente muda as manchas de flores")
	assert_eq(violations, 0, "flores nunca nascem na vila, em estradas ou na margem")


func test_day_night_cycle_preserves_day_twilight_and_night_endpoints() -> void:
	var rig: Dictionary = _build_sky_rig()
	var cycle: DayNightCycle = rig["cycle"]
	var env: Environment = rig["environment"]
	var sun: DirectionalLight3D = rig["sun"]
	var sky_mat: ShaderMaterial = rig["sky_material"]
	var noon_day: float
	var noon_twilight: float
	var sunset_twilight: float
	var night_day: float
	var night_twilight: float
	var is_day_fog: bool
	var is_day_ambient: bool
	var is_night_fog: bool
	var is_night_ambient: bool

	cycle.set_time_of_day(SkyClock.NOON)
	noon_day = float(sky_mat.get_shader_parameter(&"day_amount"))
	noon_twilight = float(sky_mat.get_shader_parameter(&"twilight_amount"))
	is_day_fog = env.fog_light_color.is_equal_approx(DayNightCycle.DAY_FOG)
	is_day_ambient = env.ambient_light_color.is_equal_approx(DayNightCycle.DAY_AMBIENT)
	assert_almost_eq(noon_day, 1.0, 0.01, "meio-dia tem day_amount cheio")
	assert_almost_eq(noon_twilight, 0.0, 0.01, "meio-dia nao tem crepusculo")
	assert_true(is_day_fog, "nevoa diurna base")
	assert_true(is_day_ambient)
	assert_true(sun.visible)

	cycle.set_time_of_day(SkyClock.SUNSET)
	sunset_twilight = float(sky_mat.get_shader_parameter(&"twilight_amount"))
	assert_gt(sunset_twilight, 0.7, "por do sol ativa crepusculo")
	assert_gt(env.fog_light_color.r, env.fog_light_color.b, "nevoa do crepusculo fica quente")

	cycle.set_time_of_day(SkyClock.MIDNIGHT)
	night_day = float(sky_mat.get_shader_parameter(&"day_amount"))
	night_twilight = float(sky_mat.get_shader_parameter(&"twilight_amount"))
	is_night_fog = env.fog_light_color.is_equal_approx(DayNightCycle.NIGHT_FOG)
	is_night_ambient = env.ambient_light_color.is_equal_approx(DayNightCycle.NIGHT_AMBIENT)
	assert_almost_eq(night_day, 0.0, 0.01, "meia-noite zera day_amount")
	assert_almost_eq(night_twilight, 0.0, 0.01, "meia-noite zera crepusculo")
	assert_true(is_night_fog, "nevoa noturna")
	assert_true(is_night_ambient)
	assert_almost_eq(env.tonemap_exposure, DayNightCycle.NIGHT_EXPOSURE, 0.01)

	cycle.set_time_of_day(SkyClock.NOON)


func _survey_flower_fields(
	grass: WildsGrass, poppy_code: float, cornflower_code: float, daisy_code: float
) -> Dictionary:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var poppy_in_poppy_field: int = 0
	var blue_in_cornflower_field: int = 0
	var mixed_poppies: int = 0
	var mixed_blues: int = 0
	var mixed_daisies: int = 0
	var coherent_pairs: int = 0
	var samples: int = 2400

	random.seed = SEED

	for _index in samples:
		var x: float = random.randf_range(-600.0, 600.0)
		var z: float = random.randf_range(-600.0, 600.0)
		var draw: float = random.randf()
		var field: WildsFlowerFields.FieldKind = grass.fields.field_kind_at(x, z)
		var neighbor_field: WildsFlowerFields.FieldKind = grass.fields.field_kind_at(x + 1.0, z)
		var code: float = grass.fields.flower_at(x, z, draw)

		coherent_pairs += int(field == neighbor_field)
		poppy_in_poppy_field += int(
			field == WildsFlowerFields.FieldKind.POPPY and code == poppy_code
		)
		blue_in_cornflower_field += int(
			field == WildsFlowerFields.FieldKind.CORNFLOWER and code == cornflower_code
		)
		mixed_poppies += int(field == WildsFlowerFields.FieldKind.MIXED and code == poppy_code)
		mixed_blues += int(field == WildsFlowerFields.FieldKind.MIXED and code == cornflower_code)
		mixed_daisies += int(field == WildsFlowerFields.FieldKind.MIXED and code == daisy_code)

	return {
		"poppy_in_poppy_field": poppy_in_poppy_field,
		"blue_in_cornflower_field": blue_in_cornflower_field,
		"mixed_poppies": mixed_poppies,
		"mixed_blues": mixed_blues,
		"mixed_daisies": mixed_daisies,
		"coherence": float(coherent_pairs) / float(samples),
	}


func _count_forbidden_flower_tufts(
	buffer: PackedFloat32Array, chunk: WildsChunk, corner: Vector2, clearing: WildsClearing
) -> int:
	var violations: int = 0
	var first: Vector2i = Vector2i(
		((corner - Vector2(chunk.coords) * WildsChunk.SIZE) / WildsChunk.CELL).round()
	)

	for offset in range(0, buffer.size(), GrassCover.FLOATS_PER_INSTANCE):
		var flower: float = buffer[offset + 15]
		var local_x: float = buffer[offset + 3]
		var local_z: float = buffer[offset + 11]
		var world_x: float = corner.x + local_x
		var world_z: float = corner.y + local_z
		var grid: Vector2 = Vector2(local_x, local_z) / WildsChunk.CELL
		var nearest: Vector2i = Vector2i(grid.round()).clampi(0, WildsGrass.CELLS_PER_TILE)
		var sample: Vector2i = first + nearest
		var vertex: int = sample.y * WildsChunk.SAMPLES_PER_SIDE + sample.x
		var in_town: bool = clearing.is_built(world_x, world_z)
		var on_road: bool = clearing.road_map.spot_at(world_x, world_z).x < -1.0
		var on_shore: bool = chunk.colors[vertex].a >= WildsGrass.SHORE_LIMIT

		if flower > 0.0 and (in_town or on_road or on_shore):
			violations += 1

	return violations


func _build_sky_rig() -> Dictionary:
	var sun_node: DirectionalLight3D = DirectionalLight3D.new()
	var env_node: WorldEnvironment = WorldEnvironment.new()
	var cycle_node: DayNightCycle = DayNightCycle.new()
	var env: Environment = Environment.new()
	var sky: Sky = Sky.new()
	var sky_mat: ShaderMaterial = ShaderMaterial.new()
	var sun: DirectionalLight3D
	var world_env: WorldEnvironment
	var cycle: DayNightCycle

	sky_mat.shader = SKY_SHADER
	sky.sky_material = sky_mat
	env.sky = sky
	env_node.environment = env
	sun = add_child_autofree(sun_node)
	world_env = add_child_autofree(env_node)
	cycle_node.sun = sun
	cycle_node.world_environment = world_env
	cycle_node.time_scale = 0.0
	cycle = add_child_autofree(cycle_node)

	return {
		"cycle": cycle,
		"sun": sun,
		"environment": env,
		"sky_material": sky_mat,
	}
