class_name CleaveStroke
extends RefCounted
## O risco que o jogador desenha com o mouse enquanto carrega o corte: decide a inclinação da lâmina
## (roll), para onde ela vai (middle) e quão larga ela sai (width_share). As medidas são em alturas
## de tela a partir do meio dela (x para a direita, y para baixo): o mesmo gesto corta igual em
## qualquer resolução. Só conta; quem desenha na tela é o CleaveDrawing.

## Até onde a ponta do risco anda, para os lados e para cima e para baixo do meio da tela.
const REACH: Vector2 = Vector2(0.8, 0.44)
## Movimento menor que isso não vira ponto novo.
const STEP: float = 0.006
const MAX_POINTS: int = 160
## Risco mais curto que isso é um clique: a lâmina sai deitada, como sempre.
const MIN_LENGTH: float = 0.08
## Risco deste comprimento para cima abre a lâmina toda.
const FULL_LENGTH: float = 0.9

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


## 0 a 1: quanto o risco abre a lâmina.
func width_share() -> float:
	return clampf(length() / FULL_LENGTH, 0.0, 1.0) if is_drawn() else 0.0


## Inclinação da lâmina em radianos, de -PI/2 a PI/2: 0 deitada, positiva com o lado direito para
## cima. Riscar da esquerda para a direita ou ao contrário dá o mesmo corte.
func roll() -> float:
	var chord: Vector2 = _chord()

	if not is_drawn():
		return 0.0

	if chord.x < 0.0:
		chord = -chord

	return atan2(-chord.y, chord.x)


## O meio do risco: para lá a lâmina vai (o meio da tela, se nada foi desenhado).
func middle() -> Vector2:
	if not is_drawn():
		return Vector2.ZERO

	return (points[0] + points[points.size() - 1]) / 2.0


func _chord() -> Vector2:
	if points.size() < 2:
		return Vector2.ZERO

	return points[points.size() - 1] - points[0]
