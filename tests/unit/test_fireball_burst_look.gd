extends GutTest

const BALL_SCENE: PackedScene = preload("res://features/combat/fireball.tscn")


func test_the_full_charge_burst_is_a_ball_9_m_across() -> void:
	var full_radius: float = Fireball.sphere_radius_for(Fireball.radius_for(FireballSpell.MAX_ENERGY))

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
