extends GutTest
## As peças inteiras, inclusive as pontas da picareta e a barriga do cutelo.
## Mede no esqueleto já com o peito ampliado.


func test_the_weapon_clears_the_floor_and_face(
	id: StringName = use_parameters([&"floor_boss", &"mini_south"])
) -> void:
	var boss: Boss = add_child_autofree(Boss.new(id))
	var body := boss._boss_body()
	var player := body._animation_player
	var rig: Skeleton3D = body._model.find_children("*", "Skeleton3D", true, false)[0]
	var pattern := "*__cleaver" if id == &"floor_boss" else "*__pickaxe"
	var piece: MeshInstance3D = body.find_child(pattern, true, false)
	var points := PackedVector3Array()
	var hand := rig.find_bone("hand.R")
	var head := rig.find_bone("head")
	var guard := rig.find_bone("forearm.L")

	boss.set_physics_process(false)
	for surface in piece.mesh.get_surface_count():
		points.append_array(piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])

	for clip: StringName in BossCatalog.of(id)["moves"]:
		var lowest := INF
		var closest := INF
		var shield_gap := INF

		player.play(clip, 0.0)
		for sample in ceili(player.get_animation(clip).length * 60.0) + 1:
			player.seek(sample / 60.0, true)

			var held := rig.get_bone_global_pose(hand) * piece.transform
			var face := rig.get_bone_global_pose(head).origin + Vector3.UP * 0.11
			var shield := (
				rig.get_bone_global_rest(guard) * rig.get_bone_global_pose(guard).affine_inverse()
			)

			for point in points:
				var tip := held * point

				lowest = minf(lowest, tip.y)
				closest = minf(closest, tip.distance_to(face))
				if id == &"floor_boss":
					var offset := shield * tip - BossTrappings.SHIELD_CENTER
					var depth := offset.dot(BossTrappings.SHIELD_WAY)
					var radius := (offset - depth * BossTrappings.SHIELD_WAY).length()

					if radius < 0.235:
						shield_gap = minf(shield_gap, absf(depth))

		assert_gt(lowest, 0.0, clip)
		assert_gt(closest, 0.15, clip)
		if id == &"floor_boss":
			assert_gt(shield_gap, 0.05, clip)
