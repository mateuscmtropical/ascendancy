extends GutTest

const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")


## Owner, 27/12: the ball of the burst gets bigger and lasts longer with every level, up to 9 m of
## radius on the last one, and it hurts as far as it is seen.
func test_every_level_bursts_bigger_and_longer_up_to_9_m() -> void:
	var levels: FireballLevels = FireballLevels.table()
	var last_radius: float = 0.0
	var last_seconds: float = 0.0

	for level in range(1, levels.count() + 1):
		var energy: float = FireballSpell.energy_for(levels.top_of(level), levels.last_seconds())
		var ball: Fireball = BALL_SCENE.instantiate()

		add_child_autofree(ball)
		ball.energy = energy
		watch_signals(ball)
		ball.explode(Vector3.ZERO, Vector3.UP, null)

		var impact: Impact = get_signal_parameters(ball, "exploded")[0]

		assert_almost_eq(
			impact.radius,
			ball._sphere_radius * Fireball.HEAT_REACH,
			0.01,
			"what it hurts goes with what is seen"
		)
		assert_almost_eq(ball._sphere_radius, levels.burst_radius[level - 1], 0.01)
		assert_almost_eq(ball._sphere_seconds, levels.burst_seconds[level - 1], 0.01)
		assert_gt(ball._sphere_radius, last_radius * 1.15, "bigger at a glance than the one before")
		assert_gt(ball._sphere_seconds, last_seconds * 1.15, "and longer")
		last_radius = ball._sphere_radius
		last_seconds = ball._sphere_seconds

	assert_almost_eq(last_radius, 9.0, 0.01)


## The storm's lightning is not a fireball: it hurts as far as it always did.
func test_the_bolt_of_the_storm_keeps_its_size() -> void:
	assert_almost_eq(Fireball.bolt_radius_for(FireballSpell.MIN_ENERGY), 1.2, 0.001)
	assert_almost_eq(Fireball.bolt_radius_for(FireballSpell.MAX_ENERGY), 8.0, 0.001)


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


## Regression (01/01, the fireball in the halls of the keep): a lamp added the whole pink tint of
## the shaded side to the smoke, however far from it, and a hall has dozens of windows, chandeliers
## and braziers: the cooled ball was a flat pink dome. Only the sun tints what it does not reach.
func test_a_lamp_tints_only_the_smoke_it_reaches() -> void:
	var code: String = _sphere_shader_code()
	var light: String = code.substr(code.find("void light()"))

	assert_string_contains(light, "float reach = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;")
	assert_string_contains(light, "shadow_tint * 0.35 * reach")
	assert_eq(light.count("shadow_tint"), 1, "and nothing else adds the tint")


## Regression (01/01): over the stone floor of a hall the brown puffs of earth hung like biscuits.
func test_the_dust_is_of_the_floor_it_bursts_on() -> void:
	var fine: ShaderMaterial = await _dust_on(GroundSurface.Kind.STONE)

	assert_ne(fine, null, "pale over stone")
	# Any drawn or baked puff, seen low over a floor, is a cut-out with a ruled line for a foot.
	assert_string_contains(fine.shader.resource_path, "stone_dust", "a haze with no outline")
	assert_not_null(fine.get_shader_parameter("noise_texture"), "torn into wisps")
	assert_eq(await _dust_on(GroundSurface.Kind.GRASS), null, "of earth in the open")
	assert_eq(await _dust_on(GroundSurface.Kind.DIRT), null, "of earth in a crater")
	assert_gt(Fireball.STONE_DUST_SPREAD, 2.0, "and over stone wide and thin, not popcorn")
	assert_lt(Fireball.STONE_DUST_RISE, 0.3, "that keeps to the floor")


## Regression (01/01): a few steps away, in a hall, the puffs drawn for the open were black paper
## cut-outs hanging in the air. Under a vault the smoke is the lit one, and so is that of the pieces
## the ball throws round it; in the open nothing changes.
func test_the_smoke_under_a_vault_is_lit_by_its_lamps() -> void:
	var spell: FireballSpell = FireballSpell.new()

	assert_false(spell.is_indoors, "the open is the rule")
	assert_null((await _burst(false))._smoke.material_override, "drawn in the open")
	assert_string_contains(
		((await _burst(true))._smoke.material_override as ShaderMaterial).shader.resource_path,
		"flipbook_smoke"
	)
	spell.free()


## Regression (01/01, filmed in the hall of oaths): a decal paints all that is lit inside its box.
## That of the scorch is as tall as the burst is wide: the smoke above it was cut by a ruled line,
## pale over it and coal under it.
func test_the_scorch_on_the_floor_never_paints_the_burst_above_it() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var scorch: ScorchMark = autofree(ScorchMark.new())

	add_child_autofree(ball)

	for part: VisualInstance3D in [ball._sphere, ball._smoke, ball._dust]:
		assert_eq(part.layers & scorch.cull_mask, 0, part.name)


## Regression (01/01, filmed in the star chamber): the ball that hit the pedestal opened its shock
## ring upright, and the ring, growing, went through the camera as a white curtain over a third of
## the screen. What is nearer than the hero the camera follows is gone.
func test_a_ring_opened_on_a_wall_is_gone_before_it_reaches_the_camera() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var shock: MeshInstance3D = ball.get_node("Burst/Shock")
	var ring: ShaderMaterial = shock.material_override
	var arm: float = 4.2

	assert_gt(ring.get_shader_parameter("near_fade_distance"), arm, "thin already at the hero")
	assert_string_contains(ring.shader.code, "* near_fade\n", "and the alpha goes with it")
	ball.free()


## Regression (01/01, filmed in the hall of oaths): the ring on a wall of niches and pillars showed
## through them as white panes. Under a vault it runs along the floor, whatever the ball hit.
func test_in_a_hall_the_ring_runs_along_the_floor() -> void:
	var on_floor: Transform3D = await _ring_of_a_ball_on_a_wall(true)
	var on_wall: Transform3D = await _ring_of_a_ball_on_a_wall(false)

	assert_almost_eq(on_floor.basis.y.normalized(), Vector3.UP, Vector3.ONE * 0.01)
	assert_almost_eq(on_floor.origin.y, 0.05, 0.02, "on the floor and not at the height of the hit")
	assert_almost_eq(on_wall.basis.y.normalized(), Vector3.RIGHT, Vector3.ONE * 0.01)
	assert_almost_eq(on_wall.origin.y, 1.5, 0.02, "in the open it opens where it hit")


## Regression (01/01, filmed in the hall of oaths): a full ball is whole until its fire goes out,
## and the cooled shell stayed for half a second as a smooth wine-red bubble against the wall. Under
## a vault it opens with the fire. The wider eye of the halls also burned the fire out to a flat
## yellow: it is no brighter there than by day.
func test_in_a_hall_the_shell_opens_where_its_fire_goes_out() -> void:
	var inside: MeshInstance3D = (await _burst(true))._sphere
	var outside: MeshInstance3D = (await _burst(false))._sphere
	var fire: ShaderMaterial = inside.mesh.surface_get_material(0)
	var share: float = fire.get_shader_parameter("hall_fire_share")

	assert_eq(inside.get_instance_shader_parameter(&"indoors"), 1.0)
	assert_eq(outside.get_instance_shader_parameter(&"indoors"), 0.0, "it cools into smoke")
	assert_string_contains(fire.shader.code, "soft_cover *= mix(1.0, soot, indoors);")
	assert_string_contains(
		fire.shader.code,
		"(1.0 - near) * mix(2.4, hall_near_bite, indoors)",
		"and never on the hero"
	)
	assert_lt(share * KeepGloom.BRIGHTNESS, WorldLook.new().day_exposure)


## Regression (01/01, film of the Hall of Oaths): cast point-blank, the camera ends inside the ball,
## and its last fire paled all at once: a sheet of orange glass over the whole screen. In a hall it
## shrinks into its hottest lumps and is never see-through, and no haze fills the far wall.
func test_in_a_hall_the_last_fire_shrinks_and_never_pales() -> void:
	var code: String = _sphere_shader_code()

	assert_string_contains(code, "float cut = fire_cut + going_out * hall_last_heat * indoors;")
	assert_string_contains(code, "float fire = burning * (1.0 - going_out * (1.0 - indoors));")
	assert_string_contains(code, "smoothstep(0.25, 0.5, age)) * (1.0 - indoors);")
	assert_eq(code.count("fire_cut"), 2, "all that follows the flame follows the cut")


## Regression (01/01): the smoke is born inside the light of the blast, sixteen times a lamp of the
## hall, and came out as flat yellow blots. No lamp gives it more than its share, and its own heat
## is an ember in it, not a flame.
func test_the_light_of_the_blast_does_not_paint_its_own_smoke() -> void:
	var ball: Fireball = BALL_SCENE.instantiate()
	var smoke: ShaderMaterial = ball.hall_smoke
	var light: String = smoke.shader.code.substr(smoke.shader.code.find("void light()"))

	assert_string_contains(light, "reaching *= min(most_lamp / brightest, 1.0);")
	assert_eq(light.count("LIGHT_COLOR"), 1, "nothing else adds it whole")
	assert_lt(smoke.get_shader_parameter("most_lamp"), Fireball.SPHERE_LIGHT_ENERGY * 0.1)
	assert_lt(smoke.get_shader_parameter("heat_gain"), 1.0)
	assert_lt((ball.stone_dust as ShaderMaterial).get_shader_parameter("most_lamp"), 1.0)
	ball.free()


## The shock ring of a ball that hit a wall a metre and a half above a stone floor.
func _ring_of_a_ball_on_a_wall(is_indoors: bool) -> Transform3D:
	var ball: Fireball = BALL_SCENE.instantiate()
	var ground: StaticBody3D = _slab(GroundSurface.Kind.STONE)

	add_child(ground)
	add_child_autofree(ball)
	await wait_physics_frames(2)
	ball.is_indoors = is_indoors
	ball.energy = FireballSpell.MIN_ENERGY
	ball.explode(Vector3.UP * 1.5, Vector3.RIGHT, ground)
	ground.free()

	return ball._shock.global_transform


func _burst(is_indoors: bool) -> Fireball:
	var ball: Fireball = BALL_SCENE.instantiate()

	add_child_autofree(ball)
	ball.is_indoors = is_indoors
	ball.energy = FireballSpell.MIN_ENERGY
	await wait_physics_frames(1)
	ball.explode(Vector3.ZERO, Vector3.UP, null)

	return ball


## What the dust of a burst on such a floor is drawn with, besides its own material.
func _dust_on(kind: GroundSurface.Kind) -> Material:
	var ball: Fireball = BALL_SCENE.instantiate()
	var ground: StaticBody3D = _slab(kind)

	add_child(ground)
	add_child_autofree(ball)
	await wait_physics_frames(2)
	ball.energy = FireballSpell.MIN_ENERGY
	ball.explode(Vector3.ZERO, Vector3.UP, ground)
	ground.free()

	return ball._dust.material_override


## Four metres of floor of this kind, its top at the origin.
func _slab(kind: GroundSurface.Kind) -> StaticBody3D:
	var ground: StaticBody3D = StaticBody3D.new()
	var slab: CollisionShape3D = CollisionShape3D.new()

	slab.shape = BoxShape3D.new()
	slab.shape.size = Vector3(4.0, 1.0, 4.0)
	ground.position = Vector3.DOWN * 0.5
	ground.collision_layer = Destruction.WORLD_LAYER
	ground.set_meta(GroundSurface.META_NAME, kind)
	ground.add_child(slab)

	return ground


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
	ball._play_burst(Fireball.seen_radius_for(ball.energy), Vector3.ZERO, Vector3.UP)

	assert_almost_eq(light.light_energy, expected, 0.01)
