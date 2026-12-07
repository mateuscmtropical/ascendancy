extends GutTest
## A corrida (W) e o sprint (Shift+W), sem arma e com espada e broquel (tools_src/run_moves.py),
## medidos no esqueleto contra o estudo de Elden Ring e Devil May Cry
## (docs/review/corrida_referencias.md). Os clipes de antes falham: punhos altos no peito como um
## boxeador, joelhos agachados, a espada em pé na frente do rosto e o broquel colado no peito.
## Os clipes saem das constantes do jogo (PlayerController e WeaponHands), então o teste mede o
## que o jogo toca.

const CHARACTER_SCENE: PackedScene = preload("res://art/characters/adventurer_male.gltf")
const LIBRARIES: Dictionary[StringName, AnimationLibrary] = {
	&"ual1": preload("res://art/animations/ual1.glb"),
	&"combat": preload("res://art/animations/combat.glb"),
	&"melee": preload("res://art/animations/melee.glb"),
}
const RUN: PlayerController.Stance = PlayerController.Stance.RUN
const SPRINT: PlayerController.Stance = PlayerController.Stance.SPRINT
const SAMPLE_SECONDS: float = 1.0 / 120.0
const BLADE_LENGTH: float = 0.7
## Correndo, os punhos ficam em média este tanto abaixo da linha dos ombros (m): balançam do
## quadril ao peito baixo, não ficam em guarda no peito.
const RUN_HANDS_BELOW_SHOULDERS: float = 0.3
## Joelhos soltos, não agachados: o quadril desce em média no máximo isto (m) do de pé.
const RUN_MAX_HIP_DROP: float = 0.09
## No sprint o tronco (quadril ao pescoço) pende para a frente pelo menos isto (graus) e mais que
## na corrida por SPRINT_EXTRA_LEAN_DEGREES.
const SPRINT_MIN_LEAN_DEGREES: float = 20.0
const SPRINT_EXTRA_LEAN_DEGREES: float = 8.0
## Sprint sem arma: o punho vai de trás do quadril à frente do peito, pelo menos isto (m).
const SPRINT_MIN_FIST_SWING: float = 0.45
## O pé plantado corre para trás na velocidade do corpo no ritmo do jogo (tolerância relativa), e
## sem trancos: do décimo ao nonagésimo percentil, longe da mediana no máximo PLANTED_STEADY.
const FOOT_SPEED_TOLERANCE: float = 0.06
const PLANTED_STEADY: float = 0.15
const PLANTED_HEIGHT: float = 0.02
## Armado: a ponta da espada fica atrás da mão e abaixo do quadril; o broquel solto ao lado.
const BUCKLER_MIN_SIDE: float = 0.2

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

	for library: StringName in LIBRARIES:
		_player.add_animation_library(library, LIBRARIES[library])

	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0]


func test_the_run_swings_the_fists_low(is_armed: bool = use_parameters([false, true])) -> void:
	var clip: StringName = _clip(RUN, is_armed)
	var below: float = 0.0
	var moments: Array[float] = _moments(clip)

	for seconds in moments:
		_pose(clip, seconds)

		for side: String in ["l", "r"]:
			below += _origin(&"upperarm_" + side).y - _origin(&"hand_" + side).y

	below /= moments.size() * 2.0
	gut.p("%s: hands %.3f m below the shoulders" % [clip, below])
	assert_gt(below, RUN_HANDS_BELOW_SHOULDERS, "%s: fists swing low, not a boxer's guard" % clip)


func test_the_run_stands_on_springy_knees() -> void:
	var clip: StringName = _clip(RUN, false)
	var rest_height: float = _skeleton.get_bone_global_rest(_skeleton.find_bone(&"pelvis")).origin.y
	var drop: float = 0.0
	var moments: Array[float] = _moments(clip)

	for seconds in moments:
		_pose(clip, seconds)
		drop += rest_height - _origin(&"pelvis").y

	drop /= moments.size()
	gut.p("%s: hips %.3f m below standing" % [clip, drop])
	assert_lt(drop, RUN_MAX_HIP_DROP, "%s: not crouched" % clip)


func test_the_sprint_leans_into_it(is_armed: bool = use_parameters([false, true])) -> void:
	var sprint_lean: float = _mean_lean(_clip(SPRINT, is_armed))
	var run_lean: float = _mean_lean(_clip(RUN, is_armed))

	gut.p("lean: run %.1f, sprint %.1f degrees" % [run_lean, sprint_lean])
	assert_gt(sprint_lean, SPRINT_MIN_LEAN_DEGREES, "the sprint leans the trunk forward")
	assert_gt(sprint_lean, run_lean + SPRINT_EXTRA_LEAN_DEGREES, "more than the run")


func test_the_sprint_pumps_the_arms() -> void:
	var clip: StringName = _clip(SPRINT, false)
	var nearest: float = INF
	var farthest: float = -INF

	for seconds in _moments(clip):
		_pose(clip, seconds)
		var ahead: float = _origin(&"hand_r").z - _origin(&"pelvis").z

		nearest = minf(nearest, ahead)
		farthest = maxf(farthest, ahead)

	gut.p("%s: fist swings %.3f m" % [clip, farthest - nearest])
	assert_gt(farthest - nearest, SPRINT_MIN_FIST_SWING, "%s: the fists pump" % clip)


func test_the_planted_foot_moves_with_the_ground(
	case: Array = use_parameters([[RUN, false], [RUN, true], [SPRINT, false], [SPRINT, true]])
) -> void:
	var clip: StringName = _clip(case[0], case[1])
	var speeds: Array[float] = _planted_speeds(clip)
	var pace: float = PlayerController.ANIMATION_SPEED_BY_STANCE[case[0]]
	var body_speed: float = PlayerController.SPEED_BY_STANCE[case[0]]
	var median: float
	var worst: float

	if speeds.is_empty():
		fail_test("%s: the left foot never rests flat on the ground" % clip)

		return

	median = speeds[speeds.size() / 2]
	worst = (
		maxf(
			absf(speeds[speeds.size() / 10] - median),
			absf(speeds[-1 - speeds.size() / 10] - median)
		)
		/ median
	)

	gut.p(
		"%s: foot %.2f m/s x %.2f = %.2f, worst %.2f" % [clip, median, pace, median * pace, worst]
	)
	assert_almost_eq(median * pace, body_speed, body_speed * FOOT_SPEED_TOLERANCE, "%s" % clip)
	assert_lt(worst, PLANTED_STEADY, "%s: the planted foot does not jerk" % clip)


func test_the_armed_run_trails_the_blade_low(stance: int = use_parameters([RUN, SPRINT])) -> void:
	var clip: StringName = _clip(stance, true)
	var behind: float = 0.0
	var below: float = 0.0
	var moments: Array[float] = _moments(clip)

	for seconds in moments:
		_pose(clip, seconds)
		var hand: Vector3 = _origin(WeaponHands.MAIN_BONE)
		var tip: Vector3 = hand + _blade_direction() * BLADE_LENGTH

		behind += hand.z - tip.z
		below += _origin(&"pelvis").y - tip.y

	gut.p("%s: tip %.3f m behind the hand, %.3f m below the hips" % [clip, behind, below])
	assert_gt(behind / moments.size(), 0.3, "%s: the blade trails back" % clip)
	assert_gt(below / moments.size(), 0.0, "%s: the tip is low" % clip)


func test_the_buckler_swings_loose_at_the_side() -> void:
	var clip: StringName = _clip(RUN, true)
	var side: float = 0.0
	var moments: Array[float] = _moments(clip)

	for seconds in moments:
		_pose(clip, seconds)
		side += absf(_origin(WeaponHands.OFF_BONE).x - _origin(&"spine_03").x)

	gut.p("%s: buckler hand %.3f m to the side of the chest" % [clip, side / moments.size()])
	assert_gt(side / moments.size(), BUCKLER_MIN_SIDE, "%s: not held over the chest" % clip)


func _clip(stance: PlayerController.Stance, is_armed: bool) -> StringName:
	var clip: StringName = PlayerController.ANIMATION_BY_STANCE[stance]

	return WeaponHands.ARMED_ANIMATION_BY_ANIMATION[clip] if is_armed else clip


func _moments(clip: StringName) -> Array[float]:
	var moments: Array[float] = []
	var length: float = _player.get_animation(clip).length

	for sample in int(length / SAMPLE_SECONDS):
		moments.append(sample * SAMPLE_SECONDS)

	return moments


func _pose(clip: StringName, seconds: float) -> void:
	_player.play(clip)
	_player.seek(seconds, true)


func _origin(bone: StringName) -> Vector3:
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(bone)).origin


## Quanto o tronco, do quadril ao pescoço, pende para a frente (graus), na média do ciclo.
func _mean_lean(clip: StringName) -> float:
	var lean: float = 0.0
	var moments: Array[float] = _moments(clip)

	for seconds in moments:
		_pose(clip, seconds)
		var trunk: Vector3 = _origin(&"neck_01") - _origin(&"pelvis")

		lean += rad_to_deg(atan2(trunk.z, trunk.y))

	return lean / moments.size()


## Velocidades (m/s, em ordem) do pé esquerdo plantado correndo para trás, quadro a quadro.
func _planted_speeds(clip: StringName) -> Array[float]:
	var spots: Array[Vector3] = []
	var speeds: Array[float] = []
	var floor_height: float = INF

	for seconds in _moments(clip):
		_pose(clip, seconds)
		spots.append(_origin(&"ball_l"))
		floor_height = minf(floor_height, spots[-1].y)

	for index in spots.size() - 1:
		if maxf(spots[index].y, spots[index + 1].y) < floor_height + PLANTED_HEIGHT:
			speeds.append((spots[index].z - spots[index + 1].z) / SAMPLE_SECONDS)

	speeds.sort()

	return speeds


## A lâmina sai do osso da mão pela pegada da espada (WeaponHands.MAIN_GRIP_BASIS, +Y da arma).
func _blade_direction() -> Vector3:
	var hand: Transform3D = _skeleton.get_bone_global_pose(
		_skeleton.find_bone(WeaponHands.MAIN_BONE)
	)

	return (hand.basis * WeaponHands.MAIN_GRIP_BASIS * Vector3.UP).normalized()
