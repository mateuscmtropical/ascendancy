extends GutTest
## O primeiro corte da espada vem de captura de vídeo de esgrima (tools_src/mocap/): o corpo todo
## corta. Pegou o corte antigo do KayKit, só de braço: sem passo, sem o quadril descer e sem a
## lâmina passar longe. Mede no esqueleto o que o jogo usa do clipe: a duração e o acerto que o
## UnarmedFighter conta, a lâmina à frente no acerto, o pé no chão, o pé da frente parado, a
## volta à guarda e a mão fechada no cabo.

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const SLASH: UnarmedFighter.Move = UnarmedFighter.Move.SLASH_DIAGONAL
const SAMPLE_SECONDS: float = 1.0 / 30.0
## A lâmina da espada curta, do punho à ponta (art/weapons/espada_curta.glb).
const BLADE_LENGTH: float = 0.7
## No acerto a ponta passa à frente do corpo (no corpo do modelo, +Z é a frente).
const STRIKE_TIP_MIN_FORWARD: float = 0.45
const STRIKE_BLADE_MIN_FORWARD: float = 0.6
## Corpo todo: o pé de trás dá o passo e o quadril desce.
const STEP_MIN_METERS: float = 0.5
const HIP_DROP_MIN_METERS: float = 0.05
## E a lâmina passa longe, para trás do corpo, na continuação.
const FOLLOW_THROUGH_TIP_MIN_BEHIND: float = 0.6
const GROUND_BONES: Array[StringName] = [&"foot_l", &"foot_r", &"ball_l", &"ball_r"]
const GROUNDED_FOOT_TOLERANCE: float = 0.03
## O pé da frente fica plantado da guarda até a continuação.
const PLANTED_FOOT: StringName = &"ball_l"
const PLANTED_FOOT_MAX_SLIDE: float = 0.06
## O clipe sai da guarda e volta para ela: o fim fica perto do começo, osso a osso.
const GUARD_RETURN_TOLERANCE_DEGREES: float = 4.0
const SWORD_FINGER_BONE: StringName = &"middle_02_r"
const SWORD_FINGER_MIN_DEGREES: float = 40.0

var _skeleton: Skeleton3D
var _player: AnimationPlayer


func before_each() -> void:
	var holder: Node3D = Node3D.new()
	var body: Node3D = CHARACTER_SCENE.instantiate()

	_player = AnimationPlayer.new()
	body.name = &"Body"
	holder.add_child(body)
	holder.add_child(_player)
	add_child_autofree(holder)
	_player.root_node = NodePath("../Body")
	_player.add_animation_library(&"melee", MELEE_LIBRARY)
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	_player.play(UnarmedFighter.ANIMATION_BY_MOVE[SLASH])
	_player.seek(0.0, true)


func test_the_fighter_times_match_the_captured_clip() -> void:
	var length: float = _player.current_animation_length

	assert_almost_eq(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[SLASH], length, SAMPLE_SECONDS)
	assert_lt(
		UnarmedFighter.STRIKE_SECONDS_BY_MOVE[SLASH], UnarmedFighter.CHAIN_SECONDS_BY_MOVE[SLASH]
	)
	assert_lt(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[SLASH], length)


func test_the_blade_is_out_in_front_at_the_strike() -> void:
	var blade: Vector3

	_player.seek(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[SLASH], true)
	blade = _blade_direction()

	assert_gt(blade.z, STRIKE_BLADE_MIN_FORWARD, "blade points at the target")
	assert_gt(_blade_tip().z, STRIKE_TIP_MIN_FORWARD, "tip ahead of the body")


func test_the_whole_body_cuts_step_hips_down_and_blade_far_through() -> void:
	var guard_hips: float = _bone_origin(&"pelvis").y
	var start_foot: Vector3 = _bone_origin(&"ball_r")
	var lowest_hips: float = INF
	var longest_step: float = 0.0
	var farthest_behind: float = 0.0
	var seconds: float = 0.0

	while seconds <= _player.current_animation_length:
		_player.seek(seconds, true)
		lowest_hips = minf(lowest_hips, _bone_origin(&"pelvis").y)
		longest_step = maxf(longest_step, _bone_origin(&"ball_r").distance_to(start_foot))
		farthest_behind = maxf(farthest_behind, -_blade_tip().z)
		seconds += SAMPLE_SECONDS

	assert_gt(longest_step, STEP_MIN_METERS, "the back foot steps")
	assert_gt(guard_hips - lowest_hips, HIP_DROP_MIN_METERS, "the hips sink into the cut")
	assert_gt(farthest_behind, FOLLOW_THROUGH_TIP_MIN_BEHIND, "the blade passes far through")


func test_a_foot_stays_on_the_ground_and_the_front_one_does_not_slide() -> void:
	var planted_start: Vector3 = _bone_origin(PLANTED_FOOT)
	var seconds: float = 0.0

	while seconds <= _player.current_animation_length:
		_player.seek(seconds, true)

		assert_almost_eq(_lowest_foot_lift(), 0.0, GROUNDED_FOOT_TOLERANCE, "%.2f s" % seconds)

		if seconds <= UnarmedFighter.CHAIN_SECONDS_BY_MOVE[SLASH]:
			assert_lt(
				_bone_origin(PLANTED_FOOT).distance_to(planted_start),
				PLANTED_FOOT_MAX_SLIDE,
				"front foot planted at %.2f s" % seconds
			)

		seconds += SAMPLE_SECONDS


func test_the_cut_ends_back_on_the_guard_it_left() -> void:
	var animation: Animation = MELEE_LIBRARY.get_animation(&"Slash_Diagonal")
	var rotation_tracks: Array = range(animation.get_track_count()).filter(
		func(track: int) -> bool:
			return animation.track_get_type(track) == Animation.TYPE_ROTATION_3D
	)

	for track in rotation_tracks:
		var start: Quaternion = animation.rotation_track_interpolate(track, 0.0)
		var end: Quaternion = animation.rotation_track_interpolate(track, animation.length)
		var apart_degrees: float = rad_to_deg(start.angle_to(end))

		assert_lt(
			apart_degrees,
			GUARD_RETURN_TOLERANCE_DEGREES,
			"%s back to the guard" % animation.track_get_path(track)
		)


func test_the_sword_hand_stays_closed_on_the_hilt() -> void:
	var seconds: float = 0.0
	var finger: int = _skeleton.find_bone(SWORD_FINGER_BONE)

	while seconds <= _player.current_animation_length:
		_player.seek(seconds, true)
		var curl: Quaternion = _skeleton.get_bone_pose_rotation(finger)

		assert_gt(rad_to_deg(curl.get_angle()), SWORD_FINGER_MIN_DEGREES, "%.2f s" % seconds)
		seconds += SAMPLE_SECONDS * 4.0


## A lâmina sai do osso da mão pela pegada da espada (WeaponHands.MAIN_GRIP_BASIS, +Y da arma).
func _blade_direction() -> Vector3:
	var hand: Transform3D = _skeleton.get_bone_global_pose(
		_skeleton.find_bone(WeaponHands.MAIN_BONE)
	)
	var blade: Vector3 = hand.basis * WeaponHands.MAIN_GRIP_BASIS * Vector3.UP

	return blade.normalized()


func _blade_tip() -> Vector3:
	var hand: Vector3 = _bone_origin(WeaponHands.MAIN_BONE)
	var blade: Vector3 = _blade_direction()

	return hand + blade * BLADE_LENGTH


func _bone_origin(bone: StringName) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin


func _lowest_foot_lift() -> float:
	var lowest: float = INF

	for bone in GROUND_BONES:
		var index: int = _skeleton.find_bone(bone)
		var lift: float = (
			_skeleton.get_bone_global_pose(index).origin.y
			- _skeleton.get_bone_global_rest(index).origin.y
		)

		lowest = minf(lowest, lift)

	return lowest
