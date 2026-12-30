class_name LinkTowers
extends RefCounted
## As três elo-torres do andar 1, de onde se vigiava a grande corrente: em morros vazios do leste, a
## pé da Watch Road, cada uma à vista da seguinte. São o ninho da Tower Roc. O chão em volta delas é
## moldado pelo BossGround. Números do Claude.

## (x, z) no mundo, de norte a sul; as alturas são as do topo do morro ali.
const SPOTS: Array[Vector3] = [
	Vector3(3508.0, 154.0, -2092.0),
	Vector3(3924.0, 172.0, -900.0),
	Vector3(4364.0, 107.0, 340.0),
]
## Do terreiro da torre: meia largura do chão plano e quanto ele se mistura em volta.
const PAD: Vector2 = Vector2(9.0, 16.0)


## As torres como os lugares que moldam o chão (BossGround.Site).
static func grounds() -> Array[Dictionary]:
	var made: Array[Dictionary] = []

	for spot in SPOTS:
		(
			made
			. append(
				{
					"origin": Vector2(spot.x, spot.z),
					"level": spot.y,
					"reach": PAD.x + PAD.y + 4.0,
					"pads": [[Rect2(-Vector2.ONE * PAD.x, Vector2.ONE * PAD.x * 2.0), 0.0, PAD.y]],
					"yards": [Rect2(-6.0, -6.0, 12.0, 12.0)],
				}
			)
		)

	return made
