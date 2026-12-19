extends GutTest
## Os clipes das pegadas sem escudo, medidos no esqueleto (MeleePoser). Reclamações do dono:
## "ele não ataca com as duas mãos", "na corrida e anda ele tem que segurar com as duas mãos" e
## "está correndo como se estivesse segurando o escudo, mesmo desequipado".

const TWO_HAND_CLIPS: Array[StringName] = [
	&"melee/Sword_Idle_2H",
	&"melee/Idle_Armed_2H",
	&"melee/Walk_Armed_2H",
	&"melee/Run_Armed_2H",
	&"melee/Sprint_Armed_2H",
	&"melee/Jump_Air_2H",
	&"melee/Jump_Land_2H",
	&"melee/Roll_Armed_2H",
	&"melee/Hit_2H",
	&"melee/Great_Diagonal",
	&"melee/Great_Horizontal",
	&"melee/Great_Chop",
	&"melee/Jump_Chop_2H",
]
## A palma esquerda fica no cabo HILT_SPACING abaixo da direita (tools_src/sword_rig.py). O
## gerador aceita até 2 cm de folga; aqui 3, pela amostragem. Uma mão solta fica a mais de 20.
const HILT_SPACING: float = 0.0875
const MAX_HILT_GAP: float = 0.03
const GREAT_CLIP_BY_MOVE: Dictionary[UnarmedFighter.Move, StringName] = {
	UnarmedFighter.Move.GREAT_DIAGONAL: &"melee/Great_Diagonal",
	UnarmedFighter.Move.GREAT_HORIZONTAL: &"melee/Great_Horizontal",
	UnarmedFighter.Move.GREAT_CHOP: &"melee/Great_Chop",
}
## Clipe de mão livre e o de escudo de mesmos quadros (os tempos do lutador valem para os dois).
const SHIELD_CLIP_BY_FREE_CLIP: Dictionary[StringName, StringName] = {
	&"melee/Slash_Diagonal_Free": &"melee/Slash_Diagonal",
	&"melee/Slash_Horizontal_Free": &"melee/Slash_Horizontal",
	&"melee/Chop_Free": &"melee/Chop",
	&"melee/Jump_Chop_Free": &"melee/Jump_Chop",
	&"melee/Jump_Chop_2H": &"melee/Jump_Chop",
	&"melee/Hit_Free": &"melee/Hit",
	&"melee/Draw_Free": &"melee/Draw",
	&"melee/Sheathe_Free": &"melee/Sheathe",
	&"melee/Roll_Armed_Free": &"melee/Roll_Armed",
	&"melee/Roll_Armed_2H": &"melee/Roll_Armed",
}
const FREE_STEP_CLIPS: Array[StringName] = [
	&"melee/Walk_Armed_Free", &"melee/Run_Armed_Free", &"melee/Sprint_Armed_Free"
]
const FREE_STILL_CLIPS: Array[StringName] = [&"melee/Sword_Idle_Free", &"melee/Idle_Armed_Free"]
## As espadas, a clava, o machado e a maça (cabo longo, A22) têm a segunda pegada (marcador
## grip_off) onde os clipes põem a mão esquerda. Lança e adaga têm a segunda pegada em outro lugar:
## os clipes de duas mãos ainda não são feitos para elas.
const SWORDS: Array[String] = ["espada_curta", "espada_longa", "clava", "machado", "maca"]
const MAX_GRIP_MISMATCH: float = 0.02
const CARRIED_CLIPS: Array[StringName] = [
	&"melee/Idle_Armed_2H", &"melee/Walk_Armed_2H", &"melee/Run_Armed_2H", &"melee/Sprint_Armed_2H"
]
## Sine of the blade's slope: 0.3 is about 17 degrees above level, with the trunk leaning in a run.
const MIN_CARRIED_BLADE_RISE: float = 0.3
const LEFT_HAND: StringName = &"hand_l"
const CHEST: StringName = &"spine_03"
## A mão do escudo fica a menos de 20 cm abaixo do peito; a mão solta pende bem mais baixo.
const MIN_HANG_BELOW_CHEST: float = 0.3
## Solta, a mão esquerda balança no passo (medido: 0,35 m andando, 0,76 correndo); com o broquel
## o braço segue o escudo e balança menos da metade disso.
const MIN_FREE_SWING: float = 0.3
## A mão solta balança bem mais que a do escudo (Run_Armed_Free mede 0,76 m contra 0,39 m depois
## do rebake da corrida com escudo, A21; número do Claude, dono não escolheu: era 2,0).
const MIN_FREE_TO_SHIELD_SWING: float = 1.5

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_both_hands_stay_on_the_hilt_through_the_whole_clip(
	clip: StringName = use_parameters(TWO_HAND_CLIPS)
) -> void:
	var widest: float = 0.0

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		widest = maxf(widest, _hilt_gap())

	assert_lt(widest, MAX_HILT_GAP, "%s: mão esquerda fora do cabo" % clip)


func test_the_shield_clips_do_not_pass_for_two_handed() -> void:
	_poser.pose(&"melee/Run_Armed", 0.2)

	assert_gt(_hilt_gap(), 0.2, "o teste de duas mãos tem de pegar uma mão solta")


func test_a_great_cut_lasts_what_the_fighter_counts(
	move: UnarmedFighter.Move = use_parameters(GREAT_CLIP_BY_MOVE.keys())
) -> void:
	var length: float = _poser.length_of(GREAT_CLIP_BY_MOVE[move])

	assert_eq(UnarmedFighter.ANIMATION_BY_MOVE[move], GREAT_CLIP_BY_MOVE[move])
	assert_almost_eq(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[move], length, 1.0 / 30.0)


func test_a_clip_of_another_hold_has_the_frames_of_the_shield_clip(
	clip: StringName = use_parameters(SHIELD_CLIP_BY_FREE_CLIP.keys())
) -> void:
	var shield_length: float = _poser.length_of(SHIELD_CLIP_BY_FREE_CLIP[clip])

	assert_almost_eq(_poser.length_of(clip), shield_length, 0.001, clip)


func test_the_empty_hand_hangs_instead_of_holding_a_shield_up(
	clip: StringName = use_parameters(FREE_STILL_CLIPS)
) -> void:
	_poser.pose(clip, 0.5)

	assert_gt(
		_poser.bone_origin(CHEST).y - _poser.bone_origin(LEFT_HAND).y,
		MIN_HANG_BELOW_CHEST,
		"%s: mão esquerda parada no peito" % clip
	)


func test_the_empty_hand_swings_with_the_step(
	clip: StringName = use_parameters(FREE_STEP_CLIPS)
) -> void:
	var shield_clip: StringName = StringName(String(clip).replace("_Free", ""))

	assert_gt(_left_hand_swing(clip), MIN_FREE_SWING, "%s: braço esquerdo preso" % clip)
	assert_gt(
		_left_hand_swing(clip),
		_left_hand_swing(shield_clip) * MIN_FREE_TO_SHIELD_SWING,
		"%s: o braço esquerdo balança como se levasse o escudo" % clip
	)


func test_the_sword_stays_upright_in_the_great_cuts(
	clip: StringName = use_parameters(GREAT_CLIP_BY_MOVE.values())
) -> void:
	var worst: float = INF

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		worst = minf(worst, _poser.blade_along_forearm())

	assert_gt(worst, -0.6, "%s: lâmina dobrada para o cotovelo" % clip)


## Owner, first thing in a playtest: "espada com as 2 mãos e me vem essa pose" (the point hung down
## by the boot and the hilt hid behind the hip, so it read as a sword dangling from one hand).
func test_the_sword_points_up_while_carried_in_two_hands(
	clip: StringName = use_parameters(CARRIED_CLIPS)
) -> void:
	var lowest: float = INF

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		lowest = minf(lowest, _poser.blade_direction().y)

	assert_gt(lowest, MIN_CARRIED_BLADE_RISE, "%s: the point drops" % clip)


func test_the_swords_have_their_second_grip_where_the_clips_put_the_left_hand(
	sword: String = use_parameters(SWORDS)
) -> void:
	var model: Node3D = (load(WeaponHands.WEAPON_PATH % sword) as PackedScene).instantiate()
	var main_grip: Node3D = model.find_child(WeaponHands.GRIP_MARKER, true, false)
	var off_grip: Node3D = model.find_child("grip_off", true, false)
	var below: Vector3 = main_grip.position + Vector3.DOWN * HILT_SPACING

	assert_lt(off_grip.position.distance_to(below), MAX_GRIP_MISMATCH, sword)
	model.free()


## Distância da palma esquerda ao ponto dela no cabo, logo abaixo da mão da espada.
func _hilt_gap() -> float:
	var right: Transform3D = Transform3D(
		_poser.bone_basis(WeaponHands.MAIN_BONE), _poser.bone_origin(WeaponHands.MAIN_BONE)
	)
	var left: Transform3D = Transform3D(_poser.bone_basis(LEFT_HAND), _poser.bone_origin(LEFT_HAND))
	var hilt: Vector3 = (
		right * WeaponHands.MAIN_GRIP_OFFSET - _poser.blade_direction() * HILT_SPACING
	)

	return hilt.distance_to(left * WeaponHands.OFF_GRIP_OFFSET)


## Quanto a mão esquerda vai e volta em relação ao peito ao longo do clipe.
func _left_hand_swing(clip: StringName) -> float:
	var lowest: Vector3 = Vector3.INF
	var highest: Vector3 = -Vector3.INF

	for seconds in _poser.moments_of(clip):
		var from_chest: Vector3

		_poser.pose(clip, seconds)
		from_chest = _poser.bone_origin(LEFT_HAND) - _poser.bone_origin(CHEST)
		lowest = lowest.min(from_chest)
		highest = highest.max(from_chest)

	return (highest - lowest).length()
