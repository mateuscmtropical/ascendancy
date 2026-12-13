extends GutTest

const BURST_MATERIAL: ShaderMaterial = preload("res://art/vfx/fireball_burst_material.tres")


func test_the_round_fire_is_thin_when_it_bursts_on_top_of_the_caster() -> void:
	var whole_from: float = BURST_MATERIAL.get_shader_parameter(&"near_fade_distance")
	var close_burst: float = PlayerCamera.ARM_LENGTH + Fireball.STRONG_RADIUS

	assert_eq(whole_from, Fireball.BURST_WHOLE_DISTANCE)
	assert_lt(close_burst / whole_from, 0.5, "a full ball 8 m ahead: less than half way to whole")
