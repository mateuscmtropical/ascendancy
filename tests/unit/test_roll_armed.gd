extends GutTest
## A rolagem armada mergulha pelo ombro com os joelhos no peito. Em 20/12 as coxas passaram a
## esperar o tronco virar (THIGH_TURN em tools_src/build_melee_animations.py): o herói despencava de
## barriga com as pernas esticadas e dobrava tudo de uma vez num tranco. O dono, 21/12: "a esquiva
## está muito estranha… a animação mesmo". Volta ao que era em 19/12.

const MELEE_LIBRARY: AnimationLibrary = preload("res://art/animations/melee.glb")
## Até 0,3 s do clipe o quadril (altura = Z no esqueleto) não passa de 0,51 m para baixo em 19/12;
## com o defeito afundava a 0,31 m.
const HIPS_FLOOR: float = 0.45
## Os clipes seguem na biblioteca (a prova da armadura do cavaleiro); o herói agora dá o dash
## (test_hero_dash.gd).
const ROLLS: Array[StringName] = [
	&"melee/Roll_Armed", &"melee/Roll_Armed_Free", &"melee/Roll_Armed_2H"
]
const EARLY_SECONDS: float = 0.3
const SAMPLE_SECONDS: float = 0.05


func test_the_armed_rolls_dive_with_the_hips_up() -> void:
	for clip: StringName in ROLLS:
		assert_gt(_lowest_hips(_roll(clip)), HIPS_FLOOR, "%s: quadril alto no começo" % clip)


func _roll(clip: StringName) -> Animation:
	return MELEE_LIBRARY.get_animation(String(clip).get_file())


func _lowest_hips(roll: Animation) -> float:
	var hips: int = _track(roll, "pelvis", Animation.TYPE_POSITION_3D)
	var lowest: float = INF

	for step in range(1, int(EARLY_SECONDS / SAMPLE_SECONDS) + 1):
		lowest = minf(lowest, roll.position_track_interpolate(hips, step * SAMPLE_SECONDS).z)

	return lowest


func _track(roll: Animation, bone: String, kind: Animation.TrackType) -> int:
	var paths: Array = range(roll.get_track_count()).map(roll.track_get_path)

	paths = paths.filter(func(path: NodePath) -> bool: return str(path).ends_with(":" + bone))

	return roll.find_track(paths[0], kind)
