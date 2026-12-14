extends GutTest

const SUN: Vector3 = Vector3(0.0, 0.7071, 0.7071)
const AMOUNTS: Vector4 = Vector4(1.0, 0.0, 0.0, 0.0)
const CLEAR_FOG_DENSITY: float = 0.0009


func test_first_sky_state_is_always_sent() -> void:
	assert_true(DayNightCycle.is_sky_change_visible(Vector3.ZERO, SUN, -Vector4.ONE, AMOUNTS))


func test_tiny_sun_motion_does_not_refresh_the_sky() -> void:
	var nudged: Vector3 = SUN.rotated(Vector3.RIGHT, DayNightCycle.SKY_REFRESH_ANGLE * 0.5)

	assert_false(DayNightCycle.is_sky_change_visible(SUN, nudged, AMOUNTS, AMOUNTS))


func test_visible_sun_motion_refreshes_the_sky() -> void:
	var moved: Vector3 = SUN.rotated(Vector3.RIGHT, DayNightCycle.SKY_REFRESH_ANGLE * 2.0)

	assert_true(DayNightCycle.is_sky_change_visible(SUN, moved, AMOUNTS, AMOUNTS))


func test_eclipse_start_refreshes_the_sky() -> void:
	var eclipsed: Vector4 = AMOUNTS + Vector4(0.0, 0.0, DayNightCycle.SKY_REFRESH_AMOUNT * 2.0, 0.0)

	assert_true(DayNightCycle.is_sky_change_visible(SUN, SUN, AMOUNTS, eclipsed))


func test_time_of_day_argument_before_ready_preserves_fog_density() -> void:
	var environment: Environment = Environment.new()
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	var cycle: DayNightCycle = DayNightCycle.new()
	var arguments: PackedStringArray = PackedStringArray(["--time-of-day=0.25"])
	var apply_arguments: Callable = func() -> void: cycle._read_arguments(arguments)

	environment.fog_density = CLEAR_FOG_DENSITY
	world_environment.environment = environment
	add_child_autofree(world_environment)
	cycle.world_environment = world_environment
	cycle.tree_entered.connect(apply_arguments)
	add_child_autofree(cycle)

	assert_almost_eq(environment.fog_density, CLEAR_FOG_DENSITY, 0.00001)
	assert_almost_eq(cycle.time_of_day(), 0.25, 0.001)
	assert_almost_eq(cycle.time_scale, 0.0, 0.0001)


func test_set_time_of_day_preserves_fog_density_across_storm() -> void:
	var environment: Environment = Environment.new()
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	var cycle: DayNightCycle = DayNightCycle.new()
	var apply_time: Callable = func() -> void: cycle.set_time_of_day(0.18)
	var storm_fog: float = CLEAR_FOG_DENSITY * DayNightCycle.STORM_FOG_DENSITY

	environment.fog_density = CLEAR_FOG_DENSITY
	world_environment.environment = environment
	add_child_autofree(world_environment)
	cycle.world_environment = world_environment
	cycle.tree_entered.connect(apply_time)
	add_child_autofree(cycle)
	cycle.storm_amount = 1.0
	cycle.apply_sky()

	assert_almost_eq(environment.fog_density, storm_fog, 0.00001)

	cycle.storm_amount = 0.0
	cycle.apply_sky()

	assert_almost_eq(environment.fog_density, CLEAR_FOG_DENSITY, 0.00001)
