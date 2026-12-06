extends GutTest
## Os três cortes da espada vêm de captura de vídeo de esgrima (tools_src/mocap/): o corpo todo
## corta. Pegou os cortes antigos do KayKit, só de braço: sem passo, sem o quadril descer e sem a
## lâmina passar longe. Mede no esqueleto o que o jogo usa de cada clipe: a duração
## e o acerto que o UnarmedFighter conta, a lâmina à frente no acerto, o pé no chão, o pé de trás
## parado, a volta à guarda e a mão fechada no cabo. O mandritto (corte 1) passa a lâmina longe
## para trás; o riverso (corte 2) atravessa da esquerda para a direita avançando o pé; o golpe de
## cima (corte 3) ergue a lâmina em pé sobre a cabeça e desce até embaixo, na frente.

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const SAMPLE_SECONDS: float = 1.0 / 30.0
## A lâmina da espada curta, do punho à ponta (art/weapons/espada_curta.glb).
const BLADE_LENGTH: float = 0.7
## No acerto a ponta passa à frente do corpo (no corpo do modelo, +Z é a frente).
const STRIKE_TIP_MIN_FORWARD: float = 0.45
const STRIKE_BLADE_MIN_FORWARD: float = 0.6
## Corpo todo: um pé dá o passo e o quadril desce (no golpe de cima a base abre e o pé esquerdo
## fica lá atrás; o quadril desce pouco, então ele fica fora da conta do quadril).
const STEP_MIN_METERS: float = 0.5
const HIP_DROP_MIN_METERS: float = 0.05
## O mandritto passa a lâmina longe, para trás do corpo, na continuação.
const FOLLOW_THROUGH_TIP_MIN_BEHIND: float = 0.6
## O riverso começa com a ponta à esquerda do corpo (+X do modelo) e termina longe à direita.
const CROSSING_TIP_MIN_RIGHT: float = 0.5
const GROUND_BONES: Array[StringName] = [&"foot_l", &"foot_r", &"ball_l", &"ball_r"]
const GROUNDED_FOOT_TOLERANCE: float = 0.03
## O golpe de cima ergue a ponta acima da cabeça e a leva para baixo do quadril.
const OVERHEAD_TIP_MIN_HIGH: float = 1.7
const OVERHEAD_TIP_MAX_LOW: float = 0.7
## O outro pé fica plantado da guarda até a continuação do mandritto e até o acerto dos outros
## (depois dele o pé de trás gira no calcanhar, como na estocada do vídeo).
const STEPPING_FOOT_BY_MOVE: Dictionary[UnarmedFighter.Move, StringName] = {
	UnarmedFighter.Move.SLASH_DIAGONAL: &"ball_r",
	UnarmedFighter.Move.SLASH_HORIZONTAL: &"ball_r",
	UnarmedFighter.Move.SLASH_CHOP: &"ball_l",
}
const PLANTED_FOOT_BY_MOVE: Dictionary[UnarmedFighter.Move, StringName] = {
	UnarmedFighter.Move.SLASH_DIAGONAL: &"ball_l",
	UnarmedFighter.Move.SLASH_HORIZONTAL: &"ball_l",
	UnarmedFighter.Move.SLASH_CHOP: &"ball_r",
}
const PLANTED_FOOT_MAX_SLIDE: float = 0.06
## O clipe sai da guarda e volta para ela: o fim fica perto do começo, osso a osso.
const GUARD_RETURN_TOLERANCE_DEGREES: float = 4.0
const SWORD_FINGER_BONE: StringName = &"middle_02_r"
const SWORD_FINGER_MIN_DEGREES: float = 40.0
## O pé plantado conta desde a guarda, menos no golpe de cima: lá o pé direito sai para o lado
## primeiro e só fica plantado depois de pisar.
const PLANTED_FROM_SECONDS_BY_MOVE: Dictionary[UnarmedFighter.Move, float] = {
	UnarmedFighter.Move.SLASH_DIAGONAL: 0.0,
	UnarmedFighter.Move.SLASH_HORIZONTAL: 0.0,
	UnarmedFighter.Move.SLASH_CHOP: 0.17,
}
## Tabela de tempos do UnarmedFighter até onde o pé de trás fica plantado em cada corte.
const PLANTED_TIMES_BY_MOVE: Dictionary[UnarmedFighter.Move, Dictionary] = {
	UnarmedFighter.Move.SLASH_DIAGONAL: UnarmedFighter.CHAIN_SECONDS_BY_MOVE,
	UnarmedFighter.Move.SLASH_HORIZONTAL: UnarmedFighter.STRIKE_SECONDS_BY_MOVE,
	UnarmedFighter.Move.SLASH_CHOP: UnarmedFighter.STRIKE_SECONDS_BY_MOVE,
}
const CAPTURED_SLASHES: Array[UnarmedFighter.Move] = [
	UnarmedFighter.Move.SLASH_DIAGONAL,
	UnarmedFighter.Move.SLASH_HORIZONTAL,
	UnarmedFighter.Move.SLASH_CHOP,
]
const SINKING_SLASHES: Array[UnarmedFighter.Move] = [
	UnarmedFighter.Move.SLASH_DIAGONAL,
	UnarmedFighter.Move.SLASH_HORIZONTAL,
]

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


func test_the_fighter_times_match_the_captured_clip(
	slash: UnarmedFighter.Move = use_parameters(CAPTURED_SLASHES)
) -> void:
	_play(slash)
	var length: float = _player.current_animation_length

	assert_almost_eq(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[slash], length, SAMPLE_SECONDS)
	assert_lt(
		UnarmedFighter.STRIKE_SECONDS_BY_MOVE[slash], UnarmedFighter.CHAIN_SECONDS_BY_MOVE[slash]
	)
	assert_lt(UnarmedFighter.CHAIN_SECONDS_BY_MOVE[slash], length)


func test_the_blade_is_out_in_front_at_the_strike(
	slash: UnarmedFighter.Move = use_parameters(CAPTURED_SLASHES)
) -> void:
	_play(slash)
	var blade: Vector3

	_player.seek(UnarmedFighter.STRIKE_SECONDS_BY_MOVE[slash], true)
	blade = _blade_direction()

	assert_gt(blade.z, STRIKE_BLADE_MIN_FORWARD, "blade points at the target")
	assert_gt(_blade_tip().z, STRIKE_TIP_MIN_FORWARD, "tip ahead of the body")


func test_the_whole_body_cuts_with_a_step(
	slash: UnarmedFighter.Move = use_parameters(CAPTURED_SLASHES)
) -> void:
	_play(slash)
	var stepping_foot: StringName = STEPPING_FOOT_BY_MOVE[slash]
	var start_foot: Vector3 = _bone_origin(stepping_foot)
	var longest_step: float = 0.0
	var seconds: float = 0.0

	while seconds <= _player.current_animation_length:
		_player.seek(seconds, true)
		longest_step = maxf(longest_step, _bone_origin(stepping_foot).distance_to(start_foot))
		seconds += SAMPLE_SECONDS

	assert_gt(longest_step, STEP_MIN_METERS, "%s steps" % stepping_foot)


func test_the_hips_sink_into_the_cut(
	slash: UnarmedFighter.Move = use_parameters(SINKING_SLASHES)
) -> void:
	_play(slash)
	var guard_hips: float = _bone_origin(&"pelvis").y
	var lowest_hips: float = INF
	var seconds: float = 0.0

	while seconds <= _player.current_animation_length:
		_player.seek(seconds, true)
		lowest_hips = minf(lowest_hips, _bone_origin(&"pelvis").y)
		seconds += SAMPLE_SECONDS

	assert_gt(guard_hips - lowest_hips, HIP_DROP_MIN_METERS, "the hips sink into the cut")


func test_the_overhead_cut_falls_from_above_the_head_to_below_the_hips() -> void:
	var slash: UnarmedFighter.Move = UnarmedFighter.Move.SLASH_CHOP
	_play(slash)
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[slash]
	var highest_before: float = -INF
	var lowest_after: float = INF
	var seconds: float = 0.0

	while seconds <= _player.current_animation_length:
		_player.seek(seconds, true)

		if seconds < strike:
			highest_before = maxf(highest_before, _blade_tip().y)
		else:
			lowest_after = minf(lowest_after, _blade_tip().y)

		seconds += SAMPLE_SECONDS

	assert_gt(highest_before, OVERHEAD_TIP_MIN_HIGH, "the blade rises over the head")
	assert_lt(lowest_after, OVERHEAD_TIP_MAX_LOW, "and falls low in front")


func test_the_mandritto_blade_passes_far_through() -> void:
	_play(UnarmedFighter.Move.SLASH_DIAGONAL)
	var farthest_behind: float = 0.0
	var seconds: float = 0.0

	while seconds <= _player.current_animation_length:
		_player.seek(seconds, true)
		farthest_behind = maxf(farthest_behind, -_blade_tip().z)
		seconds += SAMPLE_SECONDS

	assert_gt(farthest_behind, FOLLOW_THROUGH_TIP_MIN_BEHIND, "the blade passes far through")


func test_the_riverso_crosses_from_the_left_to_the_right() -> void:
	var slash: UnarmedFighter.Move = UnarmedFighter.Move.SLASH_HORIZONTAL
	_play(slash)
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[slash]
	var leftmost_before: float = -INF
	var rightmost_after: float = 0.0
	var seconds: float = 0.0

	while seconds <= UnarmedFighter.CHAIN_SECONDS_BY_MOVE[slash]:
		_player.seek(seconds, true)

		if seconds < strike:
			leftmost_before = maxf(leftmost_before, _blade_tip().x)
		else:
			rightmost_after = maxf(rightmost_after, -_blade_tip().x)

		seconds += SAMPLE_SECONDS

	assert_gt(leftmost_before, 0.0, "the tip starts on the left")
	assert_gt(rightmost_after, CROSSING_TIP_MIN_RIGHT, "and ends far to the right")


func test_a_foot_stays_on_the_ground_and_the_back_one_does_not_slide(
	slash: UnarmedFighter.Move = use_parameters(CAPTURED_SLASHES)
) -> void:
	_play(slash)
	var planted_until: float = PLANTED_TIMES_BY_MOVE[slash][slash]
	var planted_from: float = PLANTED_FROM_SECONDS_BY_MOVE[slash]
	var planted_foot: StringName = PLANTED_FOOT_BY_MOVE[slash]
	var planted_start: Vector3
	var seconds: float = 0.0

	_player.seek(planted_from, true)
	planted_start = _bone_origin(planted_foot)

	while seconds <= _player.current_animation_length:
		_player.seek(seconds, true)

		assert_almost_eq(_lowest_foot_lift(), 0.0, GROUNDED_FOOT_TOLERANCE, "%.2f s" % seconds)

		if seconds >= planted_from and seconds <= planted_until:
			assert_lt(
				_bone_origin(planted_foot).distance_to(planted_start),
				PLANTED_FOOT_MAX_SLIDE,
				"%s planted at %.2f s" % [planted_foot, seconds]
			)

		seconds += SAMPLE_SECONDS


func test_the_cut_ends_back_on_the_guard_it_left(
	slash: UnarmedFighter.Move = use_parameters(CAPTURED_SLASHES)
) -> void:
	var clip: String = UnarmedFighter.ANIMATION_BY_MOVE[slash]
	var animation: Animation = MELEE_LIBRARY.get_animation(clip.get_slice("/", 1))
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


func test_the_sword_hand_stays_closed_on_the_hilt(
	slash: UnarmedFighter.Move = use_parameters(CAPTURED_SLASHES)
) -> void:
	_play(slash)
	var seconds: float = 0.0
	var finger: int = _skeleton.find_bone(SWORD_FINGER_BONE)

	while seconds <= _player.current_animation_length:
		_player.seek(seconds, true)
		var curl: Quaternion = _skeleton.get_bone_pose_rotation(finger)

		assert_gt(rad_to_deg(curl.get_angle()), SWORD_FINGER_MIN_DEGREES, "%.2f s" % seconds)
		seconds += SAMPLE_SECONDS * 4.0


func _play(slash: UnarmedFighter.Move) -> void:
	_player.play(UnarmedFighter.ANIMATION_BY_MOVE[slash])
	_player.seek(0.0, true)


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
