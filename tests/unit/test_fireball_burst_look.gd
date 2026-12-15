extends GutTest

const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")


func test_the_full_charge_burst_is_a_ball_9_m_across() -> void:
	var full_radius: float = Fireball.sphere_radius_for(
		Fireball.radius_for(FireballSpell.MAX_ENERGY)
	)

	assert_almost_eq(full_radius * 2.0, 9.0, 0.001, "owner's request: 9 m across at full charge")


func test_weaker_bursts_keep_the_full_charge_proportion() -> void:
	var weak: float = Fireball.radius_for(FireballSpell.MIN_ENERGY)

	assert_almost_eq(
		Fireball.sphere_radius_for(weak) / weak,
		Fireball.sphere_radius_for(Fireball.STRONG_RADIUS) / Fireball.STRONG_RADIUS,
		0.0001
	)


func test_the_burst_is_a_real_sphere_round_from_every_side() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var sphere: MeshInstance3D = ball.get_node("Burst/Sphere")

	assert_true(sphere.mesh is SphereMesh, "a sphere mesh, not a card facing the camera")
	ball.free()


## Regression (rodada 1 de 15/12): the ember cracks had no age limit, and the hottest lumps of the
## ball are also the last smoke left, so a glowing lump floated in the smoke until the ball's end.
func test_the_ember_cracks_go_out_before_the_smoke_does() -> void:
	var code: String = _sphere_shader_code()
	var embers: Vector2 = _vec2_default(code, "ember_out_age")
	var fire: Vector2 = _vec2_default(code, "fire_out_age")
	var crack_line: RegEx = RegEx.create_from_string(
		"float crack = [^;]*smoothstep\\(ember_out_age\\.x, ember_out_age\\.y, age\\)"
	)

	assert_not_null(crack_line.search(code), "the crack glow fades with ember_out_age")
	assert_gt(embers.x, fire.x, "the cracks outlive the fire a little")
	assert_lt(embers.y, 0.8, "and are gone well before the smoke (eroded at age 0.8)")


func test_fire_that_goes_out_turns_to_smoke_not_to_cracks() -> void:
	var code: String = _sphere_shader_code()

	assert_true(
		code.contains("float crack = (1.0 - burning)"),
		"the cracks sit at the fire's edge, not where the fire was snuffed"
	)


func _sphere_shader_code() -> String:
	var ball: Fireball = BALL_SCENE.instantiate()
	var sphere: MeshInstance3D = ball.get_node("Burst/Sphere")
	var material: ShaderMaterial = sphere.mesh.surface_get_material(0) as ShaderMaterial
	var code: String = material.shader.code if material else ""

	ball.free()

	return code


func _vec2_default(code: String, uniform_name: String) -> Vector2:
	var pattern: RegEx = RegEx.create_from_string(
		"uniform vec2 " + uniform_name + " = vec2\\(([0-9.]+), ([0-9.]+)\\)"
	)
	var found: RegExMatch = pattern.search(code)

	if found == null:
		return Vector2(-1.0, -1.0)

	return Vector2(found.get_string(1).to_float(), found.get_string(2).to_float())


## Regression (rodada 1 de 15/12): the first frame of the burst was lit before the charge's
## light share was set, so a weak tap flashed with the full-charge light for a frame.
func test_a_weak_burst_is_lit_by_its_own_charge_from_the_first_frame() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var light: OmniLight3D = ball.get_node("Burst/Light")
	var expected: float = (
		Fireball.SPHERE_LIGHT_ENERGY
		* Fireball.LIGHT_SHARE_RANGE.x
		* (1.0 + Fireball.WHITE_HOT_LIGHT_BOOST)
	)

	add_child_autofree(ball)
	ball.energy = FireballSpell.MIN_ENERGY
	ball._play_burst(Fireball.radius_for(ball.energy), Vector3.ZERO, Vector3.UP)

	assert_almost_eq(light.light_energy, expected, 0.01)
