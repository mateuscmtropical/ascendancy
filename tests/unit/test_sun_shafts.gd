extends GutTest
## Raios de sol: onde o sol cai na tela, e quando os raios somem.

const ASPECT: float = 16.0 / 9.0


func test_the_sun_ahead_is_in_the_middle_of_the_screen() -> void:
	var spot: Vector3 = SunShafts.spot_of(_view(), Basis.IDENTITY, Vector3.FORWARD)

	assert_almost_eq(spot, Vector3(0.5, 0.5, 1.0), Vector3.ONE * 0.001)
	assert_almost_eq(SunShafts.share_at(spot, ASPECT), 1.0, 0.001)


func test_a_high_sun_on_the_right_is_up_and_right_on_the_screen() -> void:
	var toward: Vector3 = Vector3(0.2, 0.2, -1.0).normalized()
	var spot: Vector3 = SunShafts.spot_of(_view(), Basis.IDENTITY, toward)

	assert_gt(spot.x, 0.5)
	assert_lt(spot.y, 0.5)


func test_there_are_no_rays_with_the_sun_behind_or_far_off_the_screen() -> void:
	var behind: Vector3 = SunShafts.spot_of(_view(), Basis.IDENTITY, Vector3.BACK)

	assert_eq(SunShafts.share_at(behind, ASPECT), 0.0)
	assert_eq(SunShafts.share_at(Vector3(0.5, -2.0, 1.0), ASPECT), 0.0)
	assert_between(SunShafts.share_at(Vector3(0.5, -0.3, 1.0), ASPECT), 0.01, 0.99)


func test_only_the_sun_sends_rays_never_the_moon() -> void:
	var light: DirectionalLight3D = autofree(DirectionalLight3D.new())

	light.light_energy = DayNightCycle.MOON_ENERGY
	assert_eq(WorldCompositor.sun_share_of(light), 0.0)

	light.light_energy = WorldLook.new().sun_energy
	assert_eq(WorldCompositor.sun_share_of(light), 1.0)

	light.visible = false
	assert_eq(WorldCompositor.sun_share_of(light), 0.0)


## Como RenderSceneData.get_cam_projection a entrega: já virada para o y da tela, que desce.
func _view() -> Projection:
	return (
		Projection.create_depth_correction(true)
		* Projection.create_perspective(60.0, ASPECT, 0.1, 1000.0)
	)
