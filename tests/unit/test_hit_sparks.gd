extends GutTest
## The burst at the point where a blow lands: sparks back toward the striker, dust on flesh only.


func test_a_blow_on_flesh_throws_sparks_back_and_a_puff_of_dust() -> void:
	var sparks: HitSparks = HitSparks.burst(self, Vector3(0.0, 1.0, 0.0), Vector3.FORWARD, false)
	var emitters: Array[Node] = sparks.find_children("*", "CPUParticles3D", false, false)

	assert_eq(emitters.size(), 3, "sparks, dust and the star")
	assert_gt((emitters[0] as CPUParticles3D).direction.z, 0.0, "back toward the striker")
	assert_true((emitters[0] as CPUParticles3D).emitting)
	sparks.free()


func test_the_burst_leaves_the_tree_once_it_is_over() -> void:
	var sparks: HitSparks = HitSparks.burst(self, Vector3(0.0, 1.0, 0.0), Vector3.FORWARD, false)

	await wait_seconds(HitSparks.LIFE_SECONDS + 0.1)

	assert_false(is_instance_valid(sparks), "no burst piles up in the scene")


func test_a_blow_on_a_shield_throws_more_sparks_and_no_dust() -> void:
	var sparks: HitSparks = HitSparks.build(Vector3.FORWARD, true)
	var emitters: Array[Node] = sparks.find_children("*", "CPUParticles3D", false, false)

	assert_eq(emitters.size(), 2, "sparks and the star")
	assert_eq((emitters[0] as CPUParticles3D).amount, HitSparks.SPARKS_ON_SHIELD)
	sparks.free()


## 20/12: the burst left at the origin of the world, set in place a moment too late.
func test_the_sparks_come_out_where_the_blow_landed() -> void:
	var point: Vector3 = Vector3(60.0, 2.0, -30.0)
	var places: Array[Vector3] = []

	# The engine gives off the first burst as the node enters the tree.
	child_entered_tree.connect(
		func(node: Node) -> void: places.append((node as Node3D).global_position), CONNECT_ONE_SHOT
	)
	HitSparks.burst(self, point, Vector3.FORWARD, false).queue_free()

	assert_eq(places, [point] as Array[Vector3])


func after_all() -> void:
	CombatStep.clear_effects(self)
