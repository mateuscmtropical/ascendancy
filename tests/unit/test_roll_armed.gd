extends GutTest
## A rolagem armada mergulha pelo ombro com os joelhos no peito. Em 20/12 as coxas passaram a
## esperar o tronco virar (THIGH_TURN em tools_src/build_melee_animations.py): o herói despencava de
## barriga com as pernas esticadas e dobrava tudo de uma vez num tranco. O dono, 21/12: "a esquiva
## está muito estranha… a animação mesmo". Volta ao que era em 19/12.

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
## No começo do mergulho o quadril fica alto: em 19/12 subia a 0,86-0,90 m; com o defeito caía a
## 0,31 m aos 0,2 s do clipe.
const HIPS_FLOOR: float = 0.6
const EARLY_SECONDS: float = 0.3
## Giro máximo da coxa numa janela de 0,1 s: em 19/12 era 47°, com o defeito 140°.
const THIGH_STEP_SECONDS: float = 0.1
const MAX_THIGH_STEP: float = deg_to_rad(65.0)
const SAMPLE_SECONDS: float = 0.05


func test_the_armed_rolls_dive_with_the_hips_up() -> void:
	for clip: StringName in WeaponPoses.ROLL_BY_HOLD.values():
		assert_gt(_lowest_hips(_roll(clip)), HIPS_FLOOR, "%s: quadril alto no começo" % clip)


func test_the_armed_rolls_fold_the_legs_without_a_jerk() -> void:
	for clip: StringName in WeaponPoses.ROLL_BY_HOLD.values():
		assert_lt(_largest_thigh_step(_roll(clip)), MAX_THIGH_STEP, "%s: coxa sem tranco" % clip)


func _roll(clip: StringName) -> Animation:
	return MELEE_LIBRARY.get_animation(String(clip).get_file())


func _lowest_hips(roll: Animation) -> float:
	var hips: int = _track(roll, "pelvis", Animation.TYPE_POSITION_3D)
	var lowest: float = INF

	for step in range(1, int(EARLY_SECONDS / SAMPLE_SECONDS) + 1):
		lowest = minf(lowest, roll.position_track_interpolate(hips, step * SAMPLE_SECONDS).y)

	return lowest


func _largest_thigh_step(roll: Animation) -> float:
	var thigh: int = _track(roll, "thigh_l", Animation.TYPE_ROTATION_3D)
	var largest: float = 0.0

	for step in int((roll.length - THIGH_STEP_SECONDS) / SAMPLE_SECONDS):
		var seconds: float = step * SAMPLE_SECONDS
		var before: Quaternion = roll.rotation_track_interpolate(thigh, seconds)
		var after: Quaternion = roll.rotation_track_interpolate(thigh, seconds + THIGH_STEP_SECONDS)

		largest = maxf(largest, before.angle_to(after))

	return largest


func _track(roll: Animation, bone: String, kind: Animation.TrackType) -> int:
	var paths: Array = range(roll.get_track_count()).map(roll.track_get_path)

	paths = paths.filter(func(path: NodePath) -> bool: return str(path).ends_with(":" + bone))

	return roll.find_track(paths[0], kind)
