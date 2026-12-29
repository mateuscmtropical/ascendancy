class_name StepClimber
extends RefCounted
## O desnível que um CharacterBody3D vence andando, sem pular: meio-fio, soleira, degrau de escada,
## pedra baixa. O Godot não tem isso pronto; o caminho é o de sempre nos jogos (varrer para cima,
## para a frente e para baixo, e só aceitar chão em que se fica de pé). O dono, em 28/12: tudo o
## que fica abaixo do joelho se passa andando. O corpo encosta, sobe e entra o bastante para o pé
## dele, que é redondo, ficar em cima da quina; quem alisa o salto para o olho é o StepGlide.

## Um dedo abaixo da junta do joelho do herói (0,59 m no esqueleto dele). Até 28/12 eram 0,2 m, e o
## degrau do trono do cavaleiro tem 0,24.
const STEP_HEIGHT: float = 0.55
## Abaixo disto a normal do obstáculo é parede (degrau); acima, rampa que o move_and_slide já sobe.
const STEP_WALL_MAX_NORMAL_Y: float = 0.7
## A menos disto (m) da quina ele já conta como encostado: quem parte do lugar mal anda num quadro.
const TOUCH: float = 0.05
## Quanto o corpo entra no degrau, tentando o menos primeiro: na quina o pé redondo escorrega. O que
## falta do deslocamento conta, até o maior destes.
const TREADS: Array[float] = [0.12, 0.2, 0.3]
## Quanto mais ele anda (m) para o pé largar a quina do degrau que desce.
const CLEARS: Array[float] = [0.0, 0.04, 0.08, 0.13]
## O passo precisa ir contra o degrau, e não ao longo dele.
const LEAST_PUSH: float = 0.2


## Do lugar de agora até em cima do degrau à frente, se o deslocamento horizontal motion bate numa
## parede baixa (até step_height) com chão firme em cima; zero se não há degrau.
static func over(
	body: CharacterBody3D, motion: Vector3, step_height: float = STEP_HEIGHT
) -> Vector3:
	var flat: Vector3 = Vector3(motion.x, 0.0, motion.z)
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	var touching: Transform3D
	var inward: Vector3
	var left: float

	if flat.length_squared() <= 0.000001:
		return Vector3.ZERO

	flat = flat.normalized() * maxf(flat.length(), TOUCH)

	if not body.test_move(body.global_transform, flat, hit):
		return Vector3.ZERO

	inward = -Vector3(hit.get_normal().x, 0.0, hit.get_normal().z).normalized()

	# Em cima de gente e de bicho não se sobe.
	if (
		hit.get_normal().y > STEP_WALL_MAX_NORMAL_Y
		or hit.get_collider() is CharacterBody3D
		or inward.dot(flat.normalized()) < LEAST_PUSH
	):
		return Vector3.ZERO

	touching = body.global_transform.translated(hit.get_travel())
	left = flat.length() - hit.get_travel().length()

	for tread in TREADS:
		var deep: float = clampf(left, tread, TREADS[-1])
		var landing: Vector3 = _landing(body, touching, inward * deep, step_height)

		if landing != Vector3.ZERO:
			return hit.get_travel() + landing

	return Vector3.ZERO


## Do degrau que acabou até o chão logo abaixo (até step_height); zero no ar ou diante de um vão.
## Se o pé, que é redondo, ainda pega na quina de onde saiu, anda mais um dedo no rumo way e desce
## dali: sem isto ele escorregava da quina, um ou dois quadros no ar a cada degrau.
static func down(
	body: CharacterBody3D, way: Vector3 = Vector3.ZERO, step_height: float = STEP_HEIGHT
) -> Vector3:
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	var ahead: Vector3 = Vector3(way.x, 0.0, way.z).normalized()

	for past in CLEARS:
		var aside: Vector3 = ahead * past
		var from: Transform3D = body.global_transform.translated(aside)

		if past > 0.0 and body.test_move(body.global_transform, aside):
			break

		if not body.test_move(from, Vector3.DOWN * step_height, hit):
			return Vector3.ZERO

		if _is_floor(body, hit):
			return aside + hit.get_travel()

		if ahead == Vector3.ZERO:
			break

	return Vector3.ZERO


static func _landing(
	body: CharacterBody3D, from: Transform3D, forward: Vector3, step_height: float
) -> Vector3:
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	var lift: Vector3 = Vector3.UP * step_height

	# Teto baixo: sobe o que couber.
	if body.test_move(from, lift, hit):
		lift = hit.get_travel()

	if body.test_move(from.translated(lift), forward):
		return Vector3.ZERO

	if not body.test_move(from.translated(lift + forward), -lift, hit) or not _is_floor(body, hit):
		return Vector3.ZERO

	lift += hit.get_travel()

	return lift + forward if lift.y > body.safe_margin else Vector3.ZERO


static func _is_floor(body: CharacterBody3D, hit: KinematicCollision3D) -> bool:
	return hit.get_normal().y >= cos(body.floor_max_angle)
