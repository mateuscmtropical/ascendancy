class_name CaveFloor
extends Resource
## O chão de uma caverna para os bichos (gravado por tools_src/cave_mesh.py): a altura em que se
## anda, numa grade em volta dela; onde não há passagem, NO_FLOOR.

const NO_FLOOR: float = -1000.0

## O canto de menor x e z, nos eixos da planta.
@export var corner: Vector2
@export var step: float = 1.0
@export var columns: int = 1
@export var heights: PackedFloat32Array
## O que vai pendurado na rocha: [peça, onde, giro em graus], como em Dungeon.
@export var mounts: Array = []


## Altura em (x, z) da planta, misturada entre os quatro pontos da grade; NAN fora do chão.
func height_at(x: float, z: float) -> float:
	var spot: Vector2 = (Vector2(x, z) - corner) / step
	var cell: Vector2i = Vector2i(spot.floor())
	var share: Vector2 = spot - Vector2(cell)
	var total: float = 0.0
	var weight: float = 0.0

	for index in 4:
		var offset: Vector2i = Vector2i(index & 1, index >> 1)
		var height: float = height_of(cell + offset)
		var part: float = absf(1.0 - offset.x - share.x) * absf(1.0 - offset.y - share.y)

		if height > NO_FLOOR:
			total += height * part
			weight += part

	return total / weight if weight > 0.001 else NAN


## A altura de um quadrado da grade.
func height_of(cell: Vector2i) -> float:
	var index: int = cell.y * columns + cell.x

	if cell.x < 0 or cell.x >= columns or cell.y < 0 or index >= heights.size():
		return NO_FLOOR

	return heights[index]
