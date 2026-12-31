class_name HallsGround
extends RefCounted
## A altura do piso em qualquer ponto (x, z) da masmorra fechada (HallsPlan), por conta: os pisos,
## as escadas e os degraus do estrado do trono. As armaduras e o chefe andam por ela, sem raio nem
## malha de navegação.

## A escada larga (stairs_wide), em metros do meio dela: meia largura, onde começa em cima, onde
## acaba embaixo e quanto sobe.
const STAIR_HALF: float = 4.0
const STAIR_TOP: float = -2.8
const STAIR_FOOT: float = 3.0
const STAIR_RISE: float = 3.2
## O estrado do trono (keep_dais): o meio dele no piso, para onde desce, o fundo do primeiro degrau
## ao meio, e os degraus: fundo, altura, quantos e quanto cada um estreita de cada lado.
const DAIS: Vector3 = Vector3(-6.5, 3.2, -20.0)
const DAIS_TURN: float = 90.0
const DAIS_ROOM: String = "Throne hall"
const DAIS_FRONT: float = 5.5
const DAIS_HALF: float = 9.0
const DAIS_TREAD: float = 0.75
const DAIS_RISE: float = 0.24
const DAIS_STEPS: int = 6
const DAIS_NARROWING: float = 0.55


## NAN fora de todos os cômodos.
static func height_at(x: float, z: float) -> float:
	var spot: Vector2 = Vector2(x, z)
	var title: String = HallsPlan.room_at(Vector3(x, 0.0, z))
	var height: float = NAN

	if title.is_empty():
		return NAN

	for slab: Array in HallsPlan.floors_of(title):
		if (slab[0] as Rect2).has_point(spot):
			height = slab[1]

	for stair: Array in HallsPlan.STAIRS:
		if stair[0] == title:
			height = _on_stair(stair, spot, height)

	return height + _on_dais(spot) if title == DAIS_ROOM else height


static func _on_stair(stair: Array, spot: Vector2, height: float) -> float:
	var foot: Vector3 = stair[1]
	var place: Vector2 = _seen_from(foot, stair[2], spot)

	if absf(place.x) > STAIR_HALF or place.y < STAIR_TOP or place.y > STAIR_FOOT:
		return height

	return foot.y + STAIR_RISE * inverse_lerp(STAIR_FOOT, STAIR_TOP, place.y)


static func _on_dais(spot: Vector2) -> float:
	var place: Vector2 = _seen_from(DAIS, DAIS_TURN, spot)
	var step: int = mini(floori((DAIS_FRONT - place.y) / DAIS_TREAD), DAIS_STEPS - 1)
	var is_on_it: bool = step >= 0 and absf(place.x) < DAIS_HALF - DAIS_NARROWING * step

	return DAIS_RISE * (step + 1) if is_on_it else 0.0


## O ponto (x, z) da planta no espaço de uma peça posta em at com este giro.
static func _seen_from(at: Vector3, turn: float, spot: Vector2) -> Vector2:
	return (spot - Vector2(at.x, at.z)).rotated(deg_to_rad(turn))
