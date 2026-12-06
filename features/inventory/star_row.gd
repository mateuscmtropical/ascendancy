class_name StarRow
extends Control
## As estrelas de raridade de um item: douradas, com contorno escuro, centradas na largura.

const GOLD: Color = Color(1.0, 0.8, 0.2)
const OUTLINE: Color = Color(0.45, 0.28, 0.08)
const POINTS: int = 5

## Fora do centro (painel do item): as estrelas começam na esquerda.
var is_centered: bool = true
var rarity: int = 1:
	set(value):
		rarity = value
		queue_redraw()


func _draw() -> void:
	var radius: float = size.y * 0.5
	var step: float = radius * 1.8
	var start: float = size.x * 0.5 - step * (rarity - 1) * 0.5 if is_centered else radius

	for index in rarity:
		_draw_star(Vector2(start + step * index, radius), radius)


func _draw_star(center: Vector2, radius: float) -> void:
	var outline: PackedVector2Array = PackedVector2Array()

	for corner in POINTS * 2:
		var reach: float = radius if corner % 2 == 0 else radius * 0.45
		var angle: float = -PI * 0.5 + PI * corner / POINTS

		outline.append(center + Vector2.from_angle(angle) * reach)

	draw_colored_polygon(outline, GOLD)
	outline.append(outline[0])
	draw_polyline(outline, OUTLINE, maxf(1.0, radius * 0.12), true)
