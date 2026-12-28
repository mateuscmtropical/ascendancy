extends GutTest
## O lobo comum e o cinza usam o mesmo esqueleto. O teste soma o avanço do corpo ao recuo
## de cada pata, inclusive na emenda do ciclo. Medir só a média escondia o erro do pouso.

const MODELS: Array[PackedScene] = [
	preload("res://art/creatures/wolf/wolf.glb"),
	preload("res://art/creatures/wolf_grey/wolf_grey.glb"),
]
const PAWS: Array[String] = ["hindfoot.L", "forefoot.L", "hindfoot.R", "forefoot.R"]
const STANCES: Dictionary = {
	"Walk": [1.4, 10, [0, 4, 8, 12]],
	"Trot": [3.1, 5, [0, 6, 6, 0]],
	"Run": [7.5, 2, [0, 6, 1, 5]],
}
const ARTS: AnimationLibrary = preload("res://art/creatures/arts/wolf_arts.res")

var _skeleton: Skeleton3D
var _player: AnimationPlayer


func _open(model: PackedScene) -> void:
	var wolf: Node = model.instantiate()

	add_child_autofree(wolf)
	_player = wolf.find_child("AnimationPlayer", true, false)
	_skeleton = wolf.find_child("Skeleton3D", true, false)


func test_support_paws_stay_on_the_same_spot(model: PackedScene = use_parameters(MODELS)) -> void:
	_open(model)

	for gait: String in STANCES:
		_check_stance(gait, STANCES[gait])


func _check_stance(gait: String, stance: Array) -> void:
	_player.play(gait)
	assert_eq(_player.get_animation(gait).loop_mode, Animation.LOOP_LINEAR)

	for index in PAWS.size():
		var foot: int = _skeleton.find_bone(PAWS[index])
		var start: float = stance[2][index] / 30.0
		var anchor: Vector3 = _skeleton.get_bone_global_rest(foot).origin
		var worst: float = 0.0

		anchor.z += stance[0] * stance[1] / 60.0
		for step in stance[1] * 2 + 1:
			var second: float = step / 60.0
			var advance: Vector3 = Vector3.BACK * stance[0] * second

			_player.seek(fmod(start + second, _player.current_animation_length), true)
			worst = maxf(
				worst, anchor.distance_to(_skeleton.get_bone_global_pose(foot).origin + advance)
			)

		assert_lt(worst, 0.005, "%s %s" % [gait, PAWS[index]])


func test_the_alpha_trots_at_seven_metres_per_second() -> void:
	var body: CreatureBody = CreatureBody.new()

	add_child_autofree(body)
	body.build(Creature.Species.WOLF, false)
	assert_almost_eq(body._meshes[0].lod_bias, body.wolf_lod_bias, 0.001)
	body.scale = Vector3.ONE * 2.6
	body.follow(1.0 / 60.0, 1.0, 7.0, 1.9)
	assert_eq(body._animation_player.current_animation, &"Trot")
	assert_almost_eq(body._animation_player.speed_scale * 3.1 * 2.6, 7.0, 0.001)


func test_both_wolves_keep_the_rig_and_mesh_budget(
	model: PackedScene = use_parameters(MODELS)
) -> void:
	_open(model)

	var skin: MeshInstance3D = _skeleton.find_children("*", "MeshInstance3D", true, false)[0]

	assert_eq(_skeleton.get_bone_count(), 26)
	assert_lte(skin.mesh.surface_get_array_index_len(0), 13000 * 3)
	assert_eq(skin.mesh.get_surface_count(), 1)
	assert_lte(_player.get_animation("Run").get_track_count(), 22)


func test_the_run_releases_the_howl() -> void:
	_open(MODELS[0])

	var head: int = _skeleton.find_bone("head")
	var jaw: int = _skeleton.find_bone("jaw")

	_player.play("Howl")
	_player.seek(1.3, true)
	assert_gt(_skeleton.get_bone_pose_rotation(head).get_angle(), 0.4)
	assert_gt(_skeleton.get_bone_pose_rotation(jaw).get_angle(), 0.3)
	_player.play("Run", 0.1)
	_player.advance(0.2)
	_player.advance(0.1)
	assert_lt(_skeleton.get_bone_pose_rotation(head).get_angle(), 0.01)
	assert_lt(_skeleton.get_bone_pose_rotation(jaw).get_angle(), 0.01)


func test_both_wolves_open_and_close_the_jaw(model: PackedScene = use_parameters(MODELS)) -> void:
	_open(model)

	var jaw: int = _skeleton.find_bone("jaw")

	assert_gt(jaw, -1)
	_player.play("Attack")
	_player.seek(0.3, true)
	assert_gt(rad_to_deg(_skeleton.get_bone_pose_rotation(jaw).get_angle()), 20.0)
	_player.seek(0.4, true)
	assert_lt(rad_to_deg(_skeleton.get_bone_pose_rotation(jaw).get_angle()), 4.0)


func test_the_pack_closes_its_jaws_on_each_damage_frame() -> void:
	_open(MODELS[0])
	_player.add_animation_library(&"arts", ARTS)
	_check_snap("twin_bite", 0.62, 0.75)
	_check_snap("twin_bite", 1.2, 1.35)
	_check_snap("lunge_bite", 0.3, 0.44)


func _check_snap(clip: String, warning: float, hit: float) -> void:
	var jaw: int = _skeleton.find_bone("jaw")

	_player.play("arts/" + clip)
	_player.seek(warning, true)
	assert_gt(_skeleton.get_bone_pose_rotation(jaw).get_angle(), 0.4, clip)
	_player.seek(hit, true)
	assert_lt(_skeleton.get_bone_pose_rotation(jaw).get_angle(), 0.12, clip)


func test_frostmane_keeps_her_muzzle_above_the_floor() -> void:
	_open(MODELS[0])
	# PoseClips escreve na biblioteca. Não acrescente os estados da alfa ao bando.
	_player.remove_animation_library(&"")
	_player.add_animation_library(&"", AnimationLibrary.new())
	PoseClips.add_to(_player, _skeleton, FrostmaneClips.RIG, FrostmaneClips.clips())

	for bone in FrostmaneClips.BULK:
		_skeleton.set_bone_pose_scale(
			_skeleton.find_bone(bone), Vector3.ONE * FrostmaneClips.BULK[bone]
		)

	for clip: StringName in FrostmaneClips.clips():
		_player.play(clip, 0.0)
		assert_gt(_lowest_chin(), 0.0, clip)


func _lowest_chin() -> float:
	var jaw: int = _skeleton.find_bone("jaw")
	var chin: Vector3 = (
		_skeleton.get_bone_global_rest(jaw).affine_inverse() * Vector3(0, 0.57, 0.648)
	)
	var lowest: float = INF

	for frame in ceili(_player.current_animation_length * 30.0):
		_player.seek(frame / 30.0, true)
		lowest = minf(lowest, (_skeleton.get_bone_global_pose(jaw) * chin).y)

	return lowest


func test_breathing_and_calling_do_not_drag_the_front_paws(
	model: PackedScene = use_parameters(MODELS)
) -> void:
	_open(model)
	_player.play("Idle")
	for paw in ["forefoot.L", "forefoot.R"]:
		var bone: int = _skeleton.find_bone(paw)
		var anchor: Vector3 = _skeleton.get_bone_global_rest(bone).origin
		var drift: float = 0.0

		for frame in ceili(_player.current_animation_length * 30):
			_player.seek(frame / 30.0, true)
			drift = maxf(drift, anchor.distance_to(_skeleton.get_bone_global_pose(bone).origin))

		assert_lt(drift, 0.001, paw)


func test_the_bite_lands_one_paw_first_and_braces_before_recovery() -> void:
	_open(MODELS[0])
	_player.play("Attack")

	var left: int = _skeleton.find_bone("forefoot.L")
	var right: int = _skeleton.find_bone("forefoot.R")

	_player.seek(0.4, true)
	var lead: Vector3 = _skeleton.get_bone_global_pose(left).origin
	assert_gt(_skeleton.get_bone_global_pose(right).origin.y - lead.y, 0.04)
	# No quadro do dano a pata ainda está pousando. O apoio começa no quadro seguinte.
	_player.seek(13.0 / 30.0, true)
	lead = _skeleton.get_bone_global_pose(left).origin
	_player.seek(0.5, true)
	assert_lt(lead.distance_to(_skeleton.get_bone_global_pose(left).origin), 0.005)


func test_lunge_steps_back_instead_of_dragging_both_paws() -> void:
	_open(MODELS[0])
	_player.add_animation_library(&"arts", ARTS)
	_player.play("arts/lunge_bite")

	var left: int = _skeleton.find_bone("forefoot.L")
	var right: int = _skeleton.find_bone("forefoot.R")

	_player.seek(0.82, true)
	assert_gt(_skeleton.get_bone_global_pose(right).origin.y, 0.11)
	_player.seek(1.0, true)
	assert_gt(_skeleton.get_bone_global_pose(left).origin.y, 0.11)
	_player.seek(1.1, true)
	assert_lt(_skeleton.get_bone_global_pose(left).origin.y, 0.055)
	assert_lt(_skeleton.get_bone_global_pose(right).origin.y, 0.055)


## Na queda, o chão deixa de ser o alvo das patas quando o corpo tomba de lado.
## Resolver a perna contra o chão até o fim encolhia a pata para dentro da barriga.
func test_the_legs_extend_when_the_wolf_falls(model: PackedScene = use_parameters(MODELS)) -> void:
	_open(model)

	for clip in [&"Death", &"Death_B", &"Death_C"]:
		_player.play(clip, 0.0)
		_player.seek(_player.current_animation_length, true)

		for paw in PAWS:
			var root: String = "shoulder" if paw.begins_with("fore") else "thigh"
			var joint: int = _skeleton.find_bone(root + paw.right(2))
			var foot: int = _skeleton.find_bone(paw)
			var start: Vector3 = _skeleton.get_bone_global_pose(joint).origin
			var end: Vector3 = _skeleton.get_bone_global_pose(foot).origin

			assert_gt(start.distance_to(end), 0.27, "%s %s" % [clip, paw])


func test_pounce_lifts_the_chest_and_recovers_one_paw_at_a_time(
	model: PackedScene = use_parameters(MODELS)
) -> void:
	_open(model)
	_player.add_animation_library(&"arts", ARTS)
	_player.play("arts/pounce", 0.0)
	var chest: int = _skeleton.find_bone("chest")
	var left: int = _skeleton.find_bone("forefoot.L")
	var right: int = _skeleton.find_bone("forefoot.R")

	_player.seek(1.35, true)
	var low: float = _skeleton.get_bone_global_pose(chest).origin.y
	_player.seek(1.52, true)
	assert_gt(_skeleton.get_bone_global_pose(chest).origin.y, low + 0.07)
	_player.seek(2.03, true)
	assert_gt(
		_skeleton.get_bone_global_pose(right).origin.y,
		_skeleton.get_bone_global_pose(left).origin.y + 0.04
	)
	_player.seek(2.24, true)
	assert_gt(
		_skeleton.get_bone_global_pose(left).origin.y,
		_skeleton.get_bone_global_pose(right).origin.y + 0.04
	)
