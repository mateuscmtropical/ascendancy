extends GutTest
## A hora dourada (SkyPalette), a cor da imagem por hora e o lago grande visto de longe (FarLake).


func test_the_golden_hour_is_only_with_a_low_sun() -> void:
	assert_eq(SkyPalette.golden_amount_for(0.9), 0.0, "meio-dia")
	assert_almost_eq(SkyPalette.golden_amount_for(0.12), 1.0, 0.01)
	assert_eq(SkyPalette.golden_amount_for(-0.3), 0.0, "noite")


func test_the_low_sun_is_warmer_than_the_noon_sun() -> void:
	var noon: Color = SkyPalette.sun_tint(0.9)
	var golden: Color = SkyPalette.sun_tint(0.15)

	assert_gt(golden.r - golden.b, noon.r - noon.b)


func test_the_picture_loses_color_and_contrast_at_night() -> void:
	var day: Environment = Environment.new()
	var night: Environment = Environment.new()
	var look: WorldLook = WorldLook.new()

	look.grade(day, 0.9, 1.0)
	look.grade(night, -0.3, 0.0)
	assert_lt(night.adjustment_saturation, day.adjustment_saturation)
	assert_lt(night.adjustment_contrast, day.adjustment_contrast)


func test_the_far_lake_covers_the_whole_lake_facing_up() -> void:
	var disc: ArrayMesh = FarLake._disc()
	var corners: PackedVector3Array = disc.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = disc.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var first: Vector3 = corners[order[1]] - corners[order[0]]
	var second: Vector3 = corners[order[2]] - corners[order[0]]

	assert_almost_eq(disc.get_aabb().size.x, WildsGreatLake.RADIUS * 2.0, 0.5)
	assert_almost_eq(disc.get_aabb().size.z, WildsGreatLake.RADIUS * 2.0, 0.5)
	assert_lt(first.cross(second).y, 0.0, "no Godot a frente gira no sentido do relógio")


func test_the_pink_sky_lights_less_of_the_shade_at_golden_hour() -> void:
	assert_eq(SkyPalette.sky_share(0.9, 0.75), 0.75, "meio-dia: como sempre")
	assert_eq(SkyPalette.sky_share(-0.3, 0.3), 0.3, "noite: como sempre")
	assert_almost_eq(
		SkyPalette.sky_share(0.12, 0.75), SkyPalette.GOLDEN_SKY_CONTRIBUTION, 0.01, "hora dourada"
	)
	assert_gt(SkyPalette.GOLDEN_AMBIENT.g, SkyPalette.GOLDEN_AMBIENT.r, "a sombra não é marrom")


func test_light_and_shade_part_only_at_golden_hour() -> void:
	assert_eq(SkyPalette.contrast(0.9), Vector2.ONE, "meio-dia: como sempre")
	assert_eq(SkyPalette.contrast(-0.3), Vector2.ONE, "noite: como sempre")
	assert_gt(SkyPalette.contrast(0.12).x, 1.0, "sol mais forte")
	assert_lt(SkyPalette.contrast(0.12).y, 1.0, "sombra mais funda")
