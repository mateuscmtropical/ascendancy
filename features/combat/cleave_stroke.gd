class_name CleaveStroke
extends RefCounted
## O risco que o jogador desenha com o mouse enquanto carrega o corte: as pontas dele (ends) dão o
## plano da lâmina (CleaveSight) e o meio, para onde ela vai (middle). As medidas são em alturas de
## tela a partir do meio dela (x para a direita, y para baixo): o mesmo gesto corta igual em toda
## resolução. Só conta; quem desenha na tela é o CleaveDrawing.

## Até onde a ponta do risco anda, para os lados e para cima e para baixo do meio da tela.
const REACH: Vector2 = Vector2(0.8, 0.44)
## Movimento menor que isso não vira ponto novo.
const STEP: float = 0.006
const MAX_POINTS: int = 160
## Risco mais curto que isso é um clique: a lâmina sai deitada, como sempre.
const MIN_LENGTH: float = 0.08

## Onde a ponta está agora.
var tip: Vector2 = Vector2.ZERO
var points: PackedVector2Array = PackedVector2Array()


func clear() -> void:
	tip = Vector2.ZERO
	points.clear()


## O mouse andou relative pixels numa tela de screen_height pixels de altura.
func extend(relative: Vector2, screen_height: float) -> void:
	tip = (tip + relative / screen_height).clamp(-REACH, REACH)

	if points.is_empty() or points[points.size() - 1].distance_to(tip) >= STEP:
		points.append(tip)

	if points.size() > MAX_POINTS:
		points.remove_at(0)


func length() -> float:
	return _chord().length()


func is_drawn() -> bool:
	return length() >= MIN_LENGTH


## O meio do risco: para lá a lâmina vai (o meio da tela, se nada foi desenhado).
func middle() -> Vector2:
	if not is_drawn():
		return Vector2.ZERO

	return (points[0] + points[points.size() - 1]) / 2.0


## As duas pontas do risco, a da esquerda primeiro.
func ends() -> Array[Vector2]:
	var first: Vector2 = points[0] if not points.is_empty() else Vector2.ZERO
	var last: Vector2 = first + _chord()
	var ordered: Array[Vector2] = [first, last]

	if first.x > last.x:
		ordered.reverse()

	return ordered


func _chord() -> Vector2:
	if points.size() < 2:
		return Vector2.ZERO

	return points[points.size() - 1] - points[0]
