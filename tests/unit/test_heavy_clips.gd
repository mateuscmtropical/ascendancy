extends GutTest
## Os clipes pesados de clava, machado e maça em duas mãos (tools_src/heavy_holds.py, A22): a
## arma vai no ombro direito, as duas mãos no cabo, e cada golpe dura o mesmo que o golpe de
## espada de duas mãos que ele substitui (os tempos do lutador são balanceamento).

const HILT_SPACING: float = 0.0875
const MAX_HILT_GAP: float = 0.03
const LEFT_HAND: StringName = &"hand_l"
const RIGHT_SHOULDER: StringName = &"upperarm_r"
const SWORD_GUARD: StringName = &"melee/Sword_Idle_2H"
## Golpe pesado e o golpe de espada de mesmos quadros.
const SWORD_CLIP_BY_HEAVY: Dictionary[StringName, StringName] = {
	&"melee/Heavy_Diagonal_2H": &"melee/Great_Diagonal",
	&"melee/Heavy_Sweep_2H": &"melee/Great_Horizontal",
	&"melee/Heavy_Overhead_2H": &"melee/Great_Chop",
	&"melee/Heavy_Smash_2H": &"melee/Great_Smash",
	&"melee/Heavy_Charged_2H": &"melee/Great_Heavy",
	&"melee/Heavy_Run_2H": &"melee/Great_Run_Slash",
	&"melee/Jump_Chop_Heavy_2H": &"melee/Jump_Chop_2H",
}
## Parado, andando e correndo a arma fica no ombro.
const SHOULDER_CLIPS: Array[StringName] = [
	&"melee/Guard_Heavy_2H",
	&"melee/Idle_Heavy_2H",
	&"melee/Walk_Heavy_2H",
	&"melee/Run_Heavy_2H",
	&"melee/Sprint_Heavy_2H",
	&"melee/Jump_Air_Heavy_2H",
	&"melee/Jump_Land_Heavy_2H",
]
## O cabo passa a menos disto da junta do ombro direito (o braço tem uns 6 cm de raio).
const MAX_HAFT_TO_SHOULDER: float = 0.2
const HAFT_SAMPLES: int = 8
const HAFT_LENGTH: float = 0.7

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_every_heavy_clip_named_by_weapon_styles_is_baked() -> void:
	var expected: Array[StringName] = []

	expected.append_array(WeaponStyles.HEAVY_STANCE_CLIPS.values())
	expected.append_array(WeaponStyles.HEAVY_MOVE_CLIPS.values())

	for clip in expected:
		assert_true(WeaponStyles.has_melee_clip(clip), "%s falta no melee.glb" % clip)


func test_both_hands_stay_on_the_haft_in_the_heavy_clips(
	clip: StringName = use_parameters(SHOULDER_CLIPS + SWORD_CLIP_BY_HEAVY.keys())
) -> void:
	var widest: float = 0.0

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		widest = maxf(widest, _hilt_gap())

	assert_lt(widest, MAX_HILT_GAP, "%s: mão esquerda fora do cabo" % clip)


func test_a_heavy_blow_lasts_what_the_sword_blow_lasts(
	clip: StringName = use_parameters(SWORD_CLIP_BY_HEAVY.keys())
) -> void:
	assert_almost_eq(
		_poser.length_of(clip), _poser.length_of(SWORD_CLIP_BY_HEAVY[clip]), 0.001, clip
	)


func test_the_heavy_head_rides_back_over_the_right_shoulder(
	clip: StringName = use_parameters(SHOULDER_CLIPS)
) -> void:
	var forward: Vector3 = _forward()
	var nearest: float = INF
	var most_forward: float = -INF

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		nearest = minf(nearest, _haft_to_shoulder())
		most_forward = maxf(most_forward, _poser.blade_direction().dot(forward))

	assert_lt(nearest, MAX_HAFT_TO_SHOULDER, "%s: o cabo longe do ombro" % clip)
	assert_lt(most_forward, 0.0, "%s: a cabeça da arma vai para a frente" % clip)


## A frente do corpo, pela guarda da espada de duas mãos (a ponta vai para a frente).
func _forward() -> Vector3:
	var flat: Vector3

	_poser.pose(SWORD_GUARD, 0.0)
	flat = _poser.blade_direction() * Vector3(1.0, 0.0, 1.0)

	return flat.normalized()


func _haft_to_shoulder() -> float:
	var shoulder: Vector3 = _poser.bone_origin(RIGHT_SHOULDER)
	var nearest: float = INF

	for index in HAFT_SAMPLES + 1:
		var point: Vector3 = _poser.blade_point(HAFT_LENGTH * index / HAFT_SAMPLES)
		nearest = minf(nearest, point.distance_to(shoulder))

	return nearest


## Distância da palma esquerda ao ponto dela no cabo, logo abaixo da mão direita.
func _hilt_gap() -> float:
	var right: Transform3D = Transform3D(
		_poser.bone_basis(WeaponHands.MAIN_BONE), _poser.bone_origin(WeaponHands.MAIN_BONE)
	)
	var left: Transform3D = Transform3D(_poser.bone_basis(LEFT_HAND), _poser.bone_origin(LEFT_HAND))
	var hilt: Vector3 = (
		right * WeaponHands.MAIN_GRIP_OFFSET - _poser.blade_direction() * HILT_SPACING
	)

	return hilt.distance_to(left * WeaponHands.OFF_GRIP_OFFSET)
