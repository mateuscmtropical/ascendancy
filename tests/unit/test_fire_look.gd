extends GutTest


func test_the_live_fire_fades_out_near_the_camera() -> void:
	var flame: ShaderMaterial = FireLook.for_cell_size(1.0).flame_mesh.material

	assert_eq(flame.get_shader_parameter(&"near_fade_from"), FireLook.NEAR_FADE.x)
	assert_eq(flame.get_shader_parameter(&"near_fade_to"), FireLook.NEAR_FADE.y)
	assert_gt(FireLook.NEAR_FADE.y, FireLook.NEAR_FADE.x, "invisible at the lens, whole farther off")


func test_other_flames_of_the_same_shader_do_not_fade() -> void:
	var plain: ShaderMaterial = ShaderMaterial.new()

	plain.shader = FireLook.FLAME_SHADER

	assert_eq(plain.get_shader_parameter(&"near_fade_to"), null, "not set: the shader's own 0, no fade")
