class_name ForemanSpot
extends RefCounted
## Onde está o X do mapa do Capataz (ForemanDig), no pé da serra da mina, e o chão moldado em volta
## dele. Separado da cena para o chão do mundo não depender dela. Números do Claude.

const SPOT: Vector3 = Vector3(440.0, 31.2, 1100.0)
## Meia largura do chão plano e quanto ele se mistura em volta.
const PAD: Vector2 = Vector2(4.5, 9.0)


## O lugar como os que moldam o chão (BossGround.Site).
static func ground() -> Dictionary:
	return {
		"origin": Vector2(SPOT.x, SPOT.z),
		"level": SPOT.y,
		"reach": PAD.x + PAD.y + 4.0,
		"pads": [[Rect2(-Vector2.ONE * PAD.x, Vector2.ONE * PAD.x * 2.0), 0.0, PAD.y]],
		"yards": [Rect2(-4.5, -4.5, 9.0, 9.0)],
	}
