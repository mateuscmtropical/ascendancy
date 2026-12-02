class_name StrokeHand
extends RefCounted
## Mão de teste que risca o corte (CleaveSpell) enquanto ele carrega, de um ponto da tela a outro
## em alturas de tela a partir do meio (y para baixo), numa curva de leve como a da mão.

const FROM_SECONDS: float = 0.5
const DRAW_SECONDS: float = 0.9
const BEND: float = 0.04


static func draw(spell: CleaveSpell, from: Vector2, to: Vector2) -> void:
	var bend: Vector2 = (to - from).orthogonal().normalized() * BEND
	var screen_height: float = spell.get_viewport().get_visible_rect().size.y
	var pen: Vector2 = Vector2.ZERO

	while spell.is_charging:
		var share: float = smoothstep(0.0, DRAW_SECONDS, spell.charge_seconds - FROM_SECONDS)
		var next: Vector2 = from.lerp(to, share) + bend * sin(share * PI)

		spell.draw_stroke((next - pen) * screen_height)
		pen = next
		await spell.get_tree().process_frame
