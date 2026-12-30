class_name StepClimber
extends RefCounted
## Degrau que um CharacterBody3D sobe andando, sem pular: meio-fio, soleira, borda do terreiro.

const STEP_HEIGHT: float = 0.2
## Abaixo disto a normal do obstáculo é parede (degrau); acima, rampa que o move_and_slide já sobe.
const STEP_WALL_MAX_NORMAL_Y: float = 0.7


## Quanto o corpo tem de subir para o topo do degrau à frente, se o deslocamento horizontal motion
## bate numa parede baixa (até step_height) com chão firme em cima; 0 se não há degrau.
static func step_top_ahead(
	body: CharacterBody3D, motion: Vector3, step_height: float = STEP_HEIGHT
) -> float:
	if motion.length_squared() <= 0.000001:
		return 0.0

	var standing: Transform3D = body.global_transform
	var blocking_hit: KinematicCollision3D = KinematicCollision3D.new()

	if (
		not body.test_move(standing, motion, blocking_hit)
		or blocking_hit.get_normal().y > STEP_WALL_MAX_NORMAL_Y
	):
		return 0.0

	var lift: Vector3 = Vector3.UP * step_height
	var raised: Transform3D = standing.translated(lift)

	if body.test_move(standing, lift) or body.test_move(raised, motion):
		return 0.0

	var landing_hit: KinematicCollision3D = KinematicCollision3D.new()

	if (
		not body.test_move(raised.translated(motion), -lift, landing_hit)
		or landing_hit.get_normal().y < cos(body.floor_max_angle)
	):
		return 0.0

	return step_height - landing_hit.get_travel().length()
