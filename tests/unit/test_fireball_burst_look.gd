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


## Regression (rodada 2 de 15/12): the hot core always faces the camera, so the last fire was a
## tongue standing in the middle of the ball while the shell around it had turned to thin grey
## smoke. The top cools first now, so what burns last sits at the foot of the smoke.
func test_the_last_fire_sits_at_the_foot_of_the_smoke() -> void:
	var code: String = _sphere_shader_code()
	var cooling_line: RegEx = RegEx.create_from_string(
		(
			"float cooling = [^;]*smoothstep\\(top_cool_age\\.x, top_cool_age\\.y, age\\)"
			+ "[^;]*sphere_point\\.y[^;]*top_cooling;"
		)
	)
	var top_cool: Vector2 = _vec2_default(code, "top_cool_age")
	var fire: Vector2 = _vec2_default(code, "fire_out_age")

	assert_not_null(cooling_line.search(code), "the cooling grows with the height on the ball")
	assert_lt(top_cool.y, fire.y, "the top is cold before the last fire goes out")


## Regression (rodada 2 de 15/12): the smoke puffs stayed near full opacity for ~4 s and kept
## growing, so a burst 5 m ahead left a dark blot over a third of the screen, hiding the target,
## well after the fire was gone. They still take over thick when the ball's own smoke breaks up.
func test_the_smoke_takes_over_from_the_ball_then_clears_in_a_few_seconds() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()

	assert_gt(_smoke_alpha_after(ball, 1.3), 0.8, "thick when the ball's smoke breaks up")
	assert_lt(_smoke_alpha_after(ball, 3.0), 0.4, "thin 3 s after the burst")
	assert_lt(_smoke_alpha_after(ball, 4.5), 0.05, "gone 4.5 s after the burst")
	ball.free()


## Regression (rodada 3 de 15/12): the smoke and dust puffs were soft round blots (a radial
## gradient fading to the edge) next to a ball drawn in hard bands with an outline, so the smoke
## read as a smudge. They are drawn as lumpy puffs with a hard edge now, and fading raises the cut
## instead of turning them see-through.
func test_the_smoke_and_dust_puffs_have_a_hard_lumpy_edge() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var smoke: GPUParticles3D = ball.get_node("Burst/Smoke")
	var dust: GPUParticles3D = ball.get_node("Burst/Dust")
	var smoke_material: ShaderMaterial = smoke.draw_pass_1.surface_get_material(0) as ShaderMaterial
	var dust_material: ShaderMaterial = dust.draw_pass_1.surface_get_material(0) as ShaderMaterial
	var code: String = smoke_material.shader.code if smoke_material else ""

	assert_not_null(smoke_material, "the smoke is drawn by the puff shader")
	assert_not_null(dust_material, "and so is the dust on the ground")
	assert_true(code.contains("float cut = fading"), "fading raises the cut")
	assert_true(code.contains("ALPHA = coverage"), "the alpha is the cut coverage, not COLOR.a")
	ball.free()


## Opacity of the full-charge smoke puffs this many seconds after the burst.
func _smoke_alpha_after(ball: Fireball, seconds: float) -> float:
	var smoke: GPUParticles3D = ball.get_node("Burst/Smoke")
	var process: ParticleProcessMaterial = smoke.process_material
	var ramp: GradientTexture1D = process.color_ramp as GradientTexture1D
	var start: float = Fireball.SPHERE_SECONDS * Fireball.SMOKE_FROM_SHARE
	var life_share: float = (seconds - start) / smoke.lifetime

	if life_share < 0.0 or life_share > 1.0:
		return 0.0
	return ramp.gradient.sample(life_share).a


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
