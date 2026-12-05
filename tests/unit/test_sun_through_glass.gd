extends GutTest

const INWARD: Vector3 = Vector3(0.0, 0.0, -1.0)


func test_sun_outside_the_window_shines_in() -> void:
	var light_travel: Vector3 = Vector3(0.0, -0.6, -0.8)

	assert_almost_eq(SunThroughGlass.entry_strength(light_travel, INWARD), 1.0, 0.001)


func test_sun_on_the_other_side_gives_no_light() -> void:
	var light_travel: Vector3 = Vector3(0.0, -0.6, 0.8)

	assert_eq(SunThroughGlass.entry_strength(light_travel, INWARD), 0.0)


func test_grazing_sun_gives_no_light() -> void:
	var light_travel: Vector3 = Vector3(1.0, -0.2, -0.01)

	assert_eq(SunThroughGlass.entry_strength(light_travel, INWARD), 0.0)


## Os vitrais da catedral acertavam a luz a cada quadro com quem joga a centenas de metros dali.
func test_a_window_far_from_the_camera_rests_and_catches_up_when_it_comes_back() -> void:
	var cycle: DayNightCycle = DayNightCycle.new()
	var camera: Camera3D = Camera3D.new()
	var glass: SunThroughGlass = SunThroughGlass.new()

	cycle.time_scale = 0.0
	add_child_autofree(cycle)
	add_child_autofree(camera)
	camera.make_current()
	glass.day_night = cycle
	glass.inward_normal = INWARD
	add_child_autofree(glass)
	cycle.sun_direction_now = Vector3(0.0, 0.6, 0.8)
	cycle.sunlight = 1.0

	camera.global_position = Vector3.RIGHT * (SunThroughGlass.REST_DISTANCE + 10.0)
	glass._process(0.016)
	assert_false(glass.visible, "longe, fica como estava")

	camera.global_position = Vector3.RIGHT * (SunThroughGlass.REST_DISTANCE - 10.0)
	glass._process(0.016)
	assert_true(glass.visible, "de volta, acerta na hora")
	assert_almost_eq(glass.light_energy, glass.base_energy, 0.001)
	assert_almost_eq(-glass.global_basis.z, Vector3(0.0, -0.6, -0.8), Vector3.ONE * 0.001)
