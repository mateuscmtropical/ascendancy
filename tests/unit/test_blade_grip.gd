extends GutTest
## A espada não vira de cabeça para baixo na mão (reclamação do dono: nos golpes 2 e 3 do combo
## a lâmina parecia invertida). Dois defeitos medidos nos clipes: a continuação do corte tinha a
## lâmina dobrada de volta para o cotovelo (até -0,87 ao longo do antebraço, como adaga de ponta
## para baixo) e, quando a lâmina cruzava a linha do antebraço, a mão girava meia volta num quadro.

const CUT_CLIPS: Array[StringName] = [
	&"melee/Slash_Diagonal",
	&"melee/Slash_Horizontal",
	&"melee/Chop",
	&"melee/Jump_Chop",
	&"melee/Slash_Windup",
]
## Um punho fechado dobra a lâmina para o cotovelo só um pouco além do esquadro (15 graus no
## gerador, sword_rig.CUT_FOLD_DEGREES; aqui com folga da amostragem).
const MIN_BLADE_ALONG_FOREARM: float = -0.35
## Giro da mão entre duas amostras de 1/60 s: o corte mais rápido passa de 60; meia volta é 180.
const MAX_HAND_TURN_DEGREES: float = 100.0

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_the_blade_never_folds_back_to_the_elbow_in_a_cut(
	clip: StringName = use_parameters(CUT_CLIPS)
) -> void:
	var worst: float = INF

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		worst = minf(worst, _poser.blade_along_forearm())

	assert_gt(worst, MIN_BLADE_ALONG_FOREARM, "%s: lâmina dobrada para o cotovelo" % clip)


func test_the_sword_hand_never_flips_within_a_frame(
	clip: StringName = use_parameters(CUT_CLIPS)
) -> void:
	var worst: float = 0.0
	var last: Basis

	_poser.pose(clip, 0.0)
	last = _poser.bone_basis(WeaponHands.MAIN_BONE)

	for seconds in _poser.moments_of(clip):
		var hand: Basis

		_poser.pose(clip, seconds)
		hand = _poser.bone_basis(WeaponHands.MAIN_BONE)
		worst = maxf(worst, rad_to_deg(last.get_rotation_quaternion().angle_to(hand)))
		last = hand

	assert_lt(worst, MAX_HAND_TURN_DEGREES, "%s: a mão gira meia volta num quadro" % clip)
