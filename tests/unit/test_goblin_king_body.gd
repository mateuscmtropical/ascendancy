extends GutTest
## O corpo do rei goblin nos golpes (dono, 25/12): o rosto não estica com o braço do escudo, a
## cabeça não passa do que o pescoço aguenta e o escudo não entra no chão.

const EVERY: float = 1.0 / 60.0
const HEAD_FREE: float = 60.0
const CHIN_HEIGHT: float = 0.8

var _skeleton: Skeleton3D
var _body: BossBody
var _model: Node3D
var _player: AnimationPlayer


func before_each() -> void:
	var boss: Boss = Boss.new(&"floor_boss")

	boss.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(boss)
	boss.set_physics_process(false)
	await wait_process_frames(2)
	_body = boss._boss_body()
	_model = _body._model
	_player = _body._animation_player
	_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0]


func test_the_jaw_is_the_heads_and_not_the_shield_arms() -> void:
	var skin: MeshInstance3D = _model.find_children("Goblin", "MeshInstance3D", true, false)[0]
	var arrays: Array = skin.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var forearm: int = -1
	var torn: int = 0

	@warning_ignore("integer_division")
	var each: int = bones.size() / points.size()

	for bind in skin.skin.get_bind_count():
		if skin.skin.get_bind_name(bind) == &"forearm.L":
			forearm = bind

	assert_gt(forearm, -1)

	for corner in range(0, (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size(), 3):
		var pulls: Array = range(3).map(
			func(side: int) -> float:
				var point: int = arrays[Mesh.ARRAY_INDEX][corner + side]
				var pull: float = 0.0

				for slot in each:
					if bones[point * each + slot] == forearm:
						pull += weights[point * each + slot]

				return pull if points[point].y > CHIN_HEIGHT else -1.0
		)

		if pulls.min() >= 0.0 and pulls.max() - pulls.min() > 0.5:
			torn += 1

	assert_eq(torn, 0, "triângulos entre o rosto e o escudo")


func test_in_every_blow_the_shield_stays_above_the_ground_and_the_neck_holds() -> void:
	var shield: MeshInstance3D = (
		_model.find_children("forearm_L__shield", "MeshInstance3D", true, false)[0]
	)
	var points: PackedVector3Array = shield.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]

	for move: StringName in KingMoves.MOVES:
		var lowest: float = INF
		var most: float = 0.0

		_player.play(move)

		var duration: float = _player.get_animation(move).length
		for sample in ceili(duration / EVERY) + 1:
			_player.seek(minf(sample * EVERY, duration), true)
			_skeleton.force_update_all_bone_transforms()

			var held: Transform3D = _pose("forearm.L") * shield.transform

			for point in points:
				lowest = minf(lowest, (held * point).y)

			most = maxf(most, _turned("chest").angle_to(_turned("head")))

		assert_gt(lowest, 0.0, "%s: o escudo no chão" % move)
		assert_lt(rad_to_deg(most), HEAD_FREE, "%s: o pescoço" % move)


func _pose(bone: String) -> Transform3D:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone))


func _turned(bone: String) -> Quaternion:
	var rest: Basis = _skeleton.get_bone_global_rest(_skeleton.find_bone(bone)).basis

	return (_pose(bone).basis.orthonormalized() * rest.inverse()).get_rotation_quaternion()


func test_a_hit_keeps_the_face_rigid_and_the_shield_clear(
	blow: Array = use_parameters(
		[
			[&"cleaver_combo", 1.7, Vector3.BACK],
			[&"throne_leap", 1.3, Vector3.RIGHT],
		]
	)
) -> void:
	var shield: MeshInstance3D = (
		_model.find_children("forearm_L__shield", "MeshInstance3D", true, false)[0]
	)
	var points: PackedVector3Array = shield.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rest: Transform3D = _model.transform
	var lowest: float = INF

	_player.play(blow[0], 0.0)
	_player.seek(blow[1], true)
	_body.slid((_body.get_parent() as Node3D).global_basis * (blow[2] as Vector3))
	_body._flinch_tween.pause()
	_body._flinch_tween.custom_step(CreatureFlinch.OUT_SECONDS)
	assert_almost_eq(_model.scale, rest.basis.get_scale(), Vector3.ONE * 0.001)
	assert_false(_model.transform.is_equal_approx(rest))

	var held: Transform3D = _skeleton.global_transform * _pose("forearm.L") * shield.transform
	for point in points:
		lowest = minf(lowest, (held * point).y)

	assert_gt(lowest, 0.0)
	_body._flinch_tween.custom_step(CreatureFlinch.BACK_SECONDS + 0.01)
	assert_true(_model.transform.is_equal_approx(rest))


## A testa, as bochechas e as orelhas ficam à frente do plano da nuca. Mesmo
## sem triângulos presos ao escudo, o braço ainda puxava a bochecha esquerda.
func test_the_face_moves_as_one_with_the_skull() -> void:
	var skin: MeshInstance3D = _model.find_children("Goblin", "MeshInstance3D", true, false)[0]
	var arrays: Array = skin.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var checked: int = 0
	var least: float = 1.0

	@warning_ignore("integer_division")
	var slots: int = bones.size() / points.size()

	for vertex in points.size():
		var point: Vector3 = points[vertex]
		var head: float = 0.0

		if point.y < 0.9 or point.y + 0.6 * point.z < 1.07:
			continue

		for slot in slots:
			var index: int = vertex * slots + slot

			# The jaw hangs from the skull: both turn with the head and neither with the arm.
			if skin.skin.get_bind_name(bones[index]) in [&"head", &"jaw"]:
				head += weights[index]

		least = minf(least, head)
		checked += 1

	assert_gt(checked, 500)
	assert_gt(least, 0.999, "menor influência da cabeça no rosto")


func test_roaring_king_keeps_his_face_in_view() -> void:
	_player.play(&"king_roar", 0.0)
	_player.seek(0.95, true)
	assert_lt(rad_to_deg(_turned("head").get_angle()), 22.0)
	assert_gt(rad_to_deg(_turned("chest").get_angle()), 10.0)


func test_the_king_opens_his_mouth_to_roar_and_shuts_it_after() -> void:
	var jaw: int = _skeleton.find_bone("jaw")
	var rest: Quaternion = _skeleton.get_bone_rest(jaw).basis.get_rotation_quaternion()

	assert_gt(jaw, -1)

	for move: StringName in [&"king_roar", &"Vow"]:
		var widest: float = 0.0

		_player.play(move, 0.0)
		for sample in ceili(_player.get_animation(move).length / EVERY):
			_player.seek(sample * EVERY, true)
			widest = maxf(widest, rest.angle_to(_skeleton.get_bone_pose_rotation(jaw)))

		assert_gt(rad_to_deg(widest), 30.0, move)
		_player.seek(_player.get_animation(move).length, true)
		assert_lt(
			rad_to_deg(rest.angle_to(_skeleton.get_bone_pose_rotation(jaw))), 1.0, "%s fecha" % move
		)


## O punho vinha fundido à cimitarra e saía com ela: o cutelo ficava solto, com o braço cortado.
func test_the_king_holds_the_cleaver_in_a_whole_fist() -> void:
	var skin: MeshInstance3D = _model.find_children("Goblin", "MeshInstance3D", true, false)[0]
	var fists: Array = _model.find_children("*", "MeshInstance3D", true, false).filter(
		func(piece: MeshInstance3D) -> bool:
			var holder: BoneAttachment3D = piece.get_parent().get_parent() as BoneAttachment3D

			return holder != null and holder.bone_name == "hand.R" and piece.visible
	)
	var arrays: Array = skin.mesh.surface_get_arrays(0)
	var left: int = 0

	for vertex: int in arrays[Mesh.ARRAY_INDEX]:
		left += int(BossTrappings.main_bone(skin.skin, arrays, vertex) == &"hand.R")

	assert_eq(fists.size(), 1)
	assert_eq(left, 0, "cacos da mão da cimitarra")
	assert_true(_body._meshes.has(fists[0]), "pisca e some com o corpo")
	assert_almost_eq(
		(fists[0] as Node3D).global_position,
		_skeleton.global_transform * (_pose("hand.R") * _grip_in_hand()),
		Vector3.ONE * 0.01
	)


func _grip_in_hand() -> Vector3:
	var hand: Transform3D = _skeleton.get_bone_global_rest(_skeleton.find_bone("hand.R"))

	return hand.affine_inverse() * GoblinHands.RIGHT_GRIP
