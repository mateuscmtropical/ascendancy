class_name SimChecks
extends RefCounted
## Conferências de posição sem nó nem cena: dentro de obstáculo, fora do pasto, abaixo do chão,
## espalhamento de rebanho.


## Índice do primeiro círculo (x, z, raio) que contém a posição (no plano), ou -1.
static func obstacle_index(
	position: Vector3, blockers: PackedVector3Array, shrink: float = 0.0
) -> int:
	var ground_position: Vector2 = Vector2(position.x, position.z)

	for index in blockers.size():
		var center: Vector2 = Vector2(blockers[index].x, blockers[index].y)

		if ground_position.distance_to(center) < blockers[index].z - shrink:
			return index

	return -1


## Verdadeiro se a posição está mais de `margin` fora do retângulo do pasto (x, z).
static func is_outside_pen(position: Vector3, pen: Rect2, margin: float) -> bool:
	return not pen.grow(margin).has_point(Vector2(position.x, position.z))


## Verdadeiro se o corpo está `tolerance` abaixo do chão; chão NAN (não carregado) nunca conta.
static func is_below_ground(height: float, ground_height: float, tolerance: float) -> bool:
	return not is_nan(ground_height) and height < ground_height - tolerance


## Maior distância de um membro ao centro do grupo (0 com menos de dois).
static func herd_spread(positions: Array[Vector3]) -> float:
	var center: Vector3 = Vector3.ZERO
	var widest: float = 0.0

	if positions.size() < 2:
		return 0.0

	for position in positions:
		center += position

	center /= float(positions.size())

	for position in positions:
		widest = maxf(widest, position.distance_to(center))

	return widest
