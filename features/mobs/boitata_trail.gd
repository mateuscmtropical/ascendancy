class_name BoitataTrail
extends RefCounted
## Caminho que o peito do Boitatá já percorreu no chão: o corpo inteiro fica deitado em cima dele,
## cada pedaço a uma distância fixa atrás do peito, então nada escorrega de lado (a onda do
## rastejar é desenhada pelo peito e fica parada no chão enquanto o corpo passa por ela).
## Fila circular de pontos a SAMPLE_SPACING um do outro, mais a ponta viva (onde o peito está
## agora); a altura de cada ponto é a do chão quando ele foi pisado. Consulta em tempo constante.

const SAMPLE_SPACING: float = 0.25

var _points: PackedVector3Array = PackedVector3Array()
var _newest: int = 0
var _front: Vector3 = Vector3.ZERO


## Caminho de `length` metros já deitado em linha reta para trás de `front` (o bicho nasce
## esticado nessa direção).
func _init(length: float, front: Vector3 = Vector3.ZERO, backward: Vector3 = Vector3.BACK) -> void:
	var capacity: int = ceili(length / SAMPLE_SPACING) + 2

	_points.resize(capacity)
	lay_along(front, func(distance: float) -> Vector3: return front + backward * distance)


## Redesenha o caminho inteiro: path(distância atrás da ponta) -> ponto no chão.
func lay_along(front: Vector3, path: Callable) -> void:
	var capacity: int = _points.size()

	_front = front
	_newest = capacity - 1

	for age in capacity:
		_points[capacity - 1 - age] = path.call(age * SAMPLE_SPACING)


## O peito andou até `front`: a ponta viva vai junto e o caminho ganha um ponto a cada
## SAMPLE_SPACING percorrido.
func advance(front: Vector3) -> void:
	var newest_point: Vector3 = _points[_newest]
	var gap: float = newest_point.distance_to(front)

	_front = front

	while gap >= SAMPLE_SPACING:
		newest_point = newest_point.lerp(front, SAMPLE_SPACING / gap)
		_newest = (_newest + 1) % _points.size()
		_points[_newest] = newest_point
		gap -= SAMPLE_SPACING


func front() -> Vector3:
	return _front


## Comprimento de caminho guardado atrás da ponta.
func length() -> float:
	return (_points.size() - 1) * SAMPLE_SPACING


## Ponto do caminho a `distance` metros atrás da ponta, medido ao longo dele.
func point_at(distance: float) -> Vector3:
	var capacity: int = _points.size()
	var newest_point: Vector3 = _points[_newest]
	var live_gap: float = newest_point.distance_to(_front)
	var behind: float = distance - live_gap
	var steps: float = minf(behind / SAMPLE_SPACING, capacity - 1.001)
	var whole_steps: int = int(steps)
	var near_index: int

	if behind <= 0.0:
		return _front.lerp(newest_point, distance / maxf(live_gap, 0.0001))

	near_index = (_newest - whole_steps + capacity) % capacity

	return _points[near_index].lerp(
		_points[(near_index - 1 + capacity) % capacity], steps - whole_steps
	)


## Para onde o caminho segue (rumo deitado, comprimento 1) a `distance` metros atrás da ponta.
func heading_at(distance: float) -> Vector3:
	var ahead: Vector3 = point_at(maxf(distance - SAMPLE_SPACING, 0.0))
	var behind: Vector3 = point_at(maxf(distance, 0.0) + SAMPLE_SPACING)
	var heading: Vector3 = ahead - behind

	heading.y = 0.0

	return heading.normalized()
