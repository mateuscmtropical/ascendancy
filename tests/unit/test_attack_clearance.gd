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


## Os punhos e o quadril batem exatamente na pose de cada acerto, mesmo em
## golpes ligados. A emenda não pode mudar os clipes do jogador.
func test_the_whole_sequence_hits_its_marks() -> void:
	for id: StringName in [&"mini_island", &"mini_east"]:
		var boss: Boss = add_child_autofree(Boss.new(id))
		var player := boss._boss_body()._animation_player
		var info := BossCatalog.of(id)
		var clips: Dictionary = info["outfit"]["clips"]

		boss.set_physics_process(false)
		for move: StringName in info["moves"]:
			var strikes: Array = info["moves"][move]["strikes"]

			if strikes[0].y == 0.0:
				continue

			var sequence := player.get_animation(move)

			for index in strikes.size():
				var entry: Array = clips[move][index]
				var path: String = entry[0]
				var source: Animation = (
					ArtBook
					. LIBRARIES[StringName(path.get_slice("/", 0))]
					. get_animation(path.get_slice("/", 1))
				)

				assert_ne(source, sequence)
				for track in source.get_track_count():
					var bone := source.track_get_path(track)
					var kind := source.track_get_type(track)
					var target := sequence.find_track(bone, kind)

					if kind != Animation.TYPE_ROTATION_3D:
						continue

					var expected := source.rotation_track_interpolate(track, entry[1])
					var actual := sequence.rotation_track_interpolate(target, strikes[index].x)

					assert_lt(
						actual.normalized().angle_to(expected.normalized()),
						0.003,
						"%s %s %s" % [move, index, bone]
					)


func test_ironhides_tusk_caps_stay_above_ground() -> void:
	var boss: Boss = add_child_autofree(Boss.new(&"mini_southwest"))
	var body := boss._boss_body()
	var player := body._animation_player
	var rig: Skeleton3D = body._model.find_children("*", "Skeleton3D", true, false)[0]
	var piece: MeshInstance3D = body.find_child("head__face", true, false)
	var head := rig.find_bone("head")
	var points := PackedVector3Array()

	boss.set_physics_process(false)
	for surface in piece.mesh.get_surface_count():
		points.append_array(piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])

	for move: StringName in IronhideMoves.MOVES:
		var clip: StringName = IronhideMoves.MOVES[move].get("clip", move)
		var lowest := INF
		var when := 0.0

		player.play(clip, 0.0)
		for sample in ceili(player.get_animation(clip).length * 60.0) + 1:
			player.seek(sample / 60.0, true)

			var jaw := rig.get_bone_global_pose(head) * piece.transform
			for point in points:
				if (jaw * point).y < lowest:
					lowest = (jaw * point).y
					when = sample / 60.0

		assert_gt(lowest, 0.0, clip)
