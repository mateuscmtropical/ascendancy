class_name ExploredMap
extends RefCounted
## O que o jogador já viu do andar: uma imagem cinza do mundo inteiro (WildsTerrain.WORLD_HALF_SIZE)
## em casas de CELL metros, preta onde ele não passou. Como no Valheim, andar abre um círculo em
## volta dele, e o que abriu fica aberto. Só conhece posições; quem desenha é o WorldMapScreen.

## Casa pequena o bastante para a borda do círculo sair redonda. Números do Claude, dono não
## escolheu.
const CELL: float = 20.0
## Até onde se abre à volta do jogador, e quanto da beira desbota (parte do raio).
const REVEAL_RADIUS: float = 240.0
const EDGE_SHARE: float = 0.35
const SIDE: int = int(WildsTerrain.WORLD_HALF_SIZE * 2.0 / CELL)

var image: Image = Image.create(SIDE, SIDE, false, Image.FORMAT_L8)
var texture: ImageTexture = ImageTexture.create_from_image(image)

var _last_cell: Vector2i = Vector2i(-1, -1)


## Onde o ponto (x, z) do mundo cai no mapa, de 0 a 1 nos dois eixos.
static func uv_of(point: Vector2) -> Vector2:
	return point / (WildsTerrain.WORLD_HALF_SIZE * 2.0) + Vector2(0.5, 0.5)


## Abre o mapa em volta de point. Só trabalha quando ele muda de casa; devolve se trabalhou.
func reveal_around(point: Vector2, radius: float = REVEAL_RADIUS) -> bool:
	var cell: Vector2i = Vector2i(uv_of(point) * SIDE)
	var reach: int = ceili(radius / CELL)
	var width: int = reach * 2 + 1

	if cell == _last_cell:
		return false

	_last_cell = cell

	for index in width * width:
		@warning_ignore("integer_division")
		_brighten(cell + Vector2i(index % width - reach, index / width - reach), point, radius)

	texture.update(image)

	return true


func reveal_all() -> void:
	image.fill(Color.WHITE)
	texture.update(image)


## Quanto se vê do ponto: 0 nunca passou perto, 1 aberto.
func share_at(point: Vector2) -> float:
	var cell: Vector2i = Vector2i(uv_of(point) * SIDE)

	return image.get_pixelv(cell).r if _is_inside(cell) else 0.0


func _brighten(cell: Vector2i, point: Vector2, radius: float) -> void:
	var middle: Vector2 = (
		(Vector2(cell) + Vector2(0.5, 0.5)) * CELL - Vector2.ONE * WildsTerrain.WORLD_HALF_SIZE
	)
	var light: float = 1.0 - smoothstep(1.0 - EDGE_SHARE, 1.0, middle.distance_to(point) / radius)

	if _is_inside(cell) and light > image.get_pixelv(cell).r:
		image.set_pixelv(cell, Color(light, light, light))


static func _is_inside(cell: Vector2i) -> bool:
	return Rect2i(0, 0, SIDE, SIDE).has_point(cell)
