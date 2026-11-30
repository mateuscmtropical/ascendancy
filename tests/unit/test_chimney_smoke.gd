extends GutTest


func test_every_chimney_gets_a_plume() -> void:
	var house: Node3D = Node3D.new()
	var smoke: ChimneySmoke = ChimneySmoke.new()

	for index in 3:
		var mouth: Marker3D = Marker3D.new()

		mouth.add_to_group(ChimneySmoke.CHIMNEY_GROUP)
		house.add_child(mouth)

	add_child_autofree(house)
	add_child_autofree(smoke)

	for mouth: Node in get_tree().get_nodes_in_group(ChimneySmoke.CHIMNEY_GROUP):
		assert_true(mouth.get_node_or_null("Smoke") is GPUParticles3D)


func test_smoke_is_light_by_day_and_dark_at_night() -> void:
	var day: Color = ChimneySmoke.smoke_color_for(1.0)
	var night: Color = ChimneySmoke.smoke_color_for(0.0)

	assert_gt(day.get_luminance(), 0.5)
	assert_lt(night.get_luminance(), 0.2)
