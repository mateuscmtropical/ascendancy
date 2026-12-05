class_name StrokeHand
extends RefCounted
## Mão de teste que risca o corte (CleaveSpell) enquanto ele carrega, passando pelos pontos da tela
## dados, em alturas de tela a partir do meio (y para baixo), no mesmo passo ao longo do caminho.
## Com só duas pontas, numa curva de leve como a da mão; com mais, a linha quebrada que eles dão
## (zigue-zague, ou uma curva de muitos pontos).

const FROM_SECONDS: float = 0.5
const DRAW_SECONDS: float = 0.9
const BEND: float = 0.04


static func draw(spell: CleaveSpell, from: Vector2, to: Vector2) -> void:
	await draw_through(spell, PackedVector2Array([from, to]))


static func draw_through(spell: CleaveSpell, corners: PackedVector2Array) -> void:
	var bend: Vector2 = Vector2.ZERO
	var screen_height: float = spell.get_viewport().get_visible_rect().size.y
	var curve: Curve2D = Curve2D.new()
	var pen: Vector2 = Vector2.ZERO

	curve.bake_interval = 0.005

	if corners.size() == 2:
		bend = (corners[1] - corners[0]).orthogonal().normalized() * BEND

	for corner in corners:
		curve.add_point(corner)

	while spell.is_charging:
		var share: float = smoothstep(0.0, DRAW_SECONDS, spell.charge_seconds - FROM_SECONDS)
		var next: Vector2 = (
			curve.sample_baked(share * curve.get_baked_length(), false) + bend * sin(share * PI)
		)

		spell.draw_stroke((next - pen) * screen_height)
		pen = next
		await spell.get_tree().process_frame
