

func test_the_sparks_really_fly_a_few_frames_later() -> void:
	var sparks: HitSparks = HitSparks.burst(self, Vector3(0.0, 1.0, 0.0), Vector3.FORWARD, false)
	var emitter: CPUParticles3D = sparks.get_child(0) as CPUParticles3D

	await wait_process_frames(3)

	assert_true(emitter.emitting, "still emitting")
	assert_gt(emitter.capture_aabb().size.length(), 0.01, "particles out")
	sparks.free()
ze(), 3, "sparks, dust and the star")
	assert_gt((emitters[0] as CPUParticles3D).direction.z, 0.0, "back toward the striker")
	assert_true((emitters[0] as CPUParticles3D).emitting)
	sparks.free()


func test_a_blow_on_a_shield_throws_more_sparks_and_no_dust() -> void:
	var sparks: HitSparks = HitSparks.build(Vector3.FORWARD, true)
	var emitters: Array[Node] = sparks.find_children("*", "CPUParticles3D", false, false)

	assert_eq(emitters.size(), 2, "sparks and the star")
	assert_eq((emitters[0] as CPUParticles3D).amount, HitSparks.SPARKS_ON_SHIELD)
	sparks.free()
