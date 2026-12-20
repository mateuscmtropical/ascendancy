class_name WildsPlaceLot
extends RefCounted
## Um retângulo de chão de cidade ou vila, em qualquer giro: o terreno de uma casa, um quintal, uma
## plantação. Serve para nada cair em cima de nada. Em metros do mundo (x, z).

var center: Vector2
## Para onde a frente dele dá (a rua).
var facing: Vector2
## Metade da largura (ao longo da rua) e metade da profundidade.
var half: Vector2


func _init(of_center: Vector2, of_facing: Vector2, of_half: Vector2) -> void:
	center = of_center
	facing = of_facing
	half = of_half


## Ponto do terreno: `across` metros ao longo da frente e `back` metros da frente para os fundos.
func at(across: float, back: float) -> Vector2:
	return center + facing.orthogonal() * across + facing * (half.y - back)


func grown(margin: float) -> WildsPlaceLot:
	return WildsPlaceLot.new(center, facing, half + Vector2.ONE * margin)


## Metros do ponto até o terreno (0 dentro).
func distance_to(point: Vector2) -> float:
	var away: Vector2 = point - center
	var across: float = absf(away.dot(facing.orthogonal())) - half.x
	var along: float = absf(away.dot(facing)) - half.y

	return Vector2(maxf(across, 0.0), maxf(along, 0.0)).length()


## Cantos, meios dos lados e o centro.
func outline() -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()

	for index in 9:
		@warning_ignore("integer_division")
		var step: Vector2 = Vector2(index % 3 - 1, index / 3 - 1) * half

		points.append(center + facing.orthogonal() * step.x + facing * step.y)

	return points


## Os dois se cobrem em algum ponto (eixos separadores).
func overlaps(other: WildsPlaceLot) -> bool:
	var axes: Array[Vector2] = [
		facing, facing.orthogonal(), other.facing, other.facing.orthogonal()
	]

	return axes.all(
		func(axis: Vector2) -> bool:
			return absf((other.center - center).dot(axis)) < _reach(axis) + other._reach(axis)
	)


func _reach(axis: Vector2) -> float:
	return absf(facing.orthogonal().dot(axis)) * half.x + absf(facing.dot(axis)) * half.y
