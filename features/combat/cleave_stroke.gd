class_name CleaveStroke
extends RefCounted
## O risco que o jogador desenha com o mouse enquanto carrega o corte. A forma dele, simplificada
## numa linha quebrada de poucos trechos (outline), é o que corta: cada trecho vira uma lâmina no
## plano que passa pela câmera e por ele (CleaveSight). As pontas (ends) e o meio delas (middle)
## dão a mira e o quadro de impacto. As medidas são em alturas de tela a partir do meio dela (x para
## a direita, y para baixo): o mesmo gesto corta igual em toda resolução. Só conta; quem desenha na
## tela é o CleaveDrawing.

## Até onde a ponta do risco anda, para os lados e para cima e para baixo do meio da tela.
const REACH: Vector2 = Vector2(0.8, 0.44)
## Movimento menor que isso não vira ponto novo.
const STEP: float = 0.006
## Com 160 um zigue-zague pela tela perdia o começo; isto cobre umas seis voltas na tela inteira.
const MAX_POINTS: int = 1200
## Risco que cabe num quadrado menor que isso é um clique: a lâmina sai deitada, como sempre.
const MIN_LENGTH: float = 0.08
## O quanto a linha quebrada do corte pode se afastar do risco (alturas de tela) e quantos trechos
## ela tem no máximo (cada trecho é uma lâmina): rabisco demais vai ficando mais grosso.
const OUTLINE_TOLERANCE: float = 0.012
const MAX_PARTS: int = 6
const TOLERANCE_GROWTH: float = 1.5
## Antes de simplificar o risco fica com no máximo isto de pontos (um a cada tantos): a conta
## não cresce com o tamanho do rabisco.
const OUTLINE_SOURCE_POINTS: int = 200

## Onde a ponta está agora.
var tip: Vector2 = Vector2.ZERO
var points: PackedVector2Array = PackedVector2Array()

## O quadrado que cobre o risco, crescido a cada ponto (medir os pontos todo quadro custava).
var _area: Rect2 = Rect2()


func clear() -> void:
	tip = Vector2.ZERO
	points.clear()
	_area = Rect2()


## Recomeça o risco onde a ponta está (a faísca que o jogador levou até ali antes de apertar).
func restart() -> void:
	points = PackedVector2Array([tip])
	_area = Rect2(tip, Vector2.ZERO)


## Leva a ponta sem riscar (corte escolhido, botão ainda solto): a faísca segue o mouse.
func move_tip(relative: Vector2, screen_height: float) -> void:
	tip = (tip + relative / screen_height).clamp(-REACH, REACH)


## O mouse andou relative pixels numa tela de screen_height pixels de altura.
func extend(relative: Vector2, screen_height: float) -> void:
	tip = (tip + relative / screen_height).clamp(-REACH, REACH)

	if points.is_empty():
		_area = Rect2(tip, Vector2.ZERO)

	if points.is_empty() or points[points.size() - 1].distance_to(tip) >= STEP:
		points.append(tip)
		_area = _area.expand(tip)

	if points.size() > MAX_POINTS:
		points.remove_at(0)


## Tamanho do risco: a diagonal do quadrado que o cobre (um círculo fechado também conta).
func length() -> float:
	return _area.size.length()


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


## A forma do risco em linha quebrada, do começo ao fim, com até MAX_PARTS trechos; vazia se nada
## foi desenhado.
func outline() -> PackedVector2Array:
	var every: int = ceili(float(points.size()) / OUTLINE_SOURCE_POINTS)
	var source: PackedVector2Array = PackedVector2Array()
	var tolerance: float = OUTLINE_TOLERANCE
	var line: PackedVector2Array

	if not is_drawn():
		return PackedVector2Array()

	for index in range(0, points.size(), every):
		source.append(points[index])

	if (points.size() - 1) % every != 0:
		source.append(points[points.size() - 1])

	line = simplified(source, tolerance)

	while line.size() - 1 > MAX_PARTS:
		tolerance *= TOLERANCE_GROWTH
		line = simplified(source, tolerance)

	return line


## Ramer-Douglas-Peucker: só ficam os pontos que se afastam mais que tolerance da reta entre os
## vizinhos que ficaram.
static func simplified(line: PackedVector2Array, tolerance: float) -> PackedVector2Array:
	var last: int = line.size() - 1
	var farthest: int = 0
	var farthest_distance: float = 0.0
	var kept: PackedVector2Array

	if last < 2:
		return line

	for index in range(1, last):
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(
			line[index], line[0], line[last]
		)
		var distance: float = closest.distance_to(line[index])

		if distance > farthest_distance:
			farthest = index
			farthest_distance = distance

	if farthest_distance <= tolerance:
		return PackedVector2Array([line[0], line[last]])

	kept = simplified(line.slice(0, farthest + 1), tolerance)
	kept.resize(kept.size() - 1)
	kept.append_array(simplified(line.slice(farthest), tolerance))

	return kept


func _chord() -> Vector2:
	if points.size() < 2:
		return Vector2.ZERO

	return points[points.size() - 1] - points[0]
