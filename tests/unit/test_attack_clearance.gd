extends GutTest
## O tridente na haste de 2,08 m, inclusive os quadros de contato e de recuperação.
## Mede a malha das três pontas e o pé do cabo no espaço do esqueleto.

func test_the_spear_stays_clear() -> void:
	var boss: Boss = add_child_autofree(Boss.new(&"mini_island"))
	var body := boss._boss_body()
	var player := body._animation_player
	var rig: Skeleton3D = body._model.find_children("*", "Skeleton3D", true, false)[0]
	var piece: MeshInstance3D = body.find_child("weapon__trident", true, false)
	var tip: Node3D = piece.get_parent()
	var weapon: Node3D = tip.get_parent()
	var head := rig.find_bone("Head")
	var hand := rig.find_bone("hand_r")
	var grip: SpearGrip = rig.find_children("*", "SpearGrip", false, false)[0]
	var points := PackedVector3Array()

	boss.set_physics_process(false)
	for surface in piece.mesh.get_surface_count():
		points.append_array(piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])

	for clip: StringName in player.get_animation_list():
		if not GuardianMoves.MOVES.has(clip) and not clip.ends_with("_0"):
			continue

		var closest := INF
		var lowest := INF

		player.play(clip, 0.0)
		for sample in ceili(player.get_animation(clip).length * 60.0) + 1:
			player.seek(sample / 60.0, true)
			grip._process_modification_with_delta(0.0)

			var held := rig.get_bone_global_pose(hand) * weapon.transform
			var face := rig.get_bone_global_pose(head) * grip._face
			var end := held * (tip.position + Vector3.UP * 0.32)
			var butt := held * (Vector3.DOWN * 0.8)
			var near := Geometry3D.get_closest_point_to_segment(face, butt, end)
			var fork := held * tip.transform * piece.transform

			closest = minf(closest, near.distance_to(face))
			lowest = minf(lowest, butt.y - 0.02)
			for point in points:
				lowest = minf(lowest, (fork * point).y)

		assert_gt(lowest, 0.0, clip)
		assert_gt(closest, 0.16, clip)
