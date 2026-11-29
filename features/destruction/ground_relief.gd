class_name GroundRelief
extends RefCounted
## Relevo fixo por baixo de um BlastGround: a altura do chão em volta (relativa ao nó) numa grade
## de spacing metros, com os cantos nos do quadrado. A cratera soma por cima; sem relevo, o chão
## é plano.

var heights: PackedFloat32Array
var spacing: float
var samples_per_side: int


func _init(grid_heights: PackedFloat32Array, grid_spacing: float, per_side: int) -> void:
	heights = grid_heights
	spacing = grid_spacing
	samples_per_side = per_side


## Altura no ponto (metros a partir do canto do quadrado), interpolada entre os vizinhos.
func height_at(meters: Vector2) -> float:
	var limit: float = samples_per_side - 1.001
	var grid: Vector2 = (meters / spacing).clamp(Vector2.ZERO, Vector2(limit, limit))
	var corner: Vector2i = Vector2i(grid.floor())
	var blend: Vector2 = grid - Vector2(corner)
	var index: int = corner.y * samples_per_side + corner.x
	var far: int = index + samples_per_side

	return lerpf(
		lerpf(heights[index], heights[index + 1], blend.x),
		lerpf(heights[far], heights[far + 1], blend.x),
		blend.y
	)


## Altura mais baixa (x) e mais alta (y), contando o zero do nó.
func span() -> Vector2:
	var lowest_and_highest: Vector2 = Vector2.ZERO

	for height in heights:
		lowest_and_highest = Vector2(
			minf(lowest_and_highest.x, height), maxf(lowest_and_highest.y, height)
		)

	return lowest_and_highest


func texture() -> ImageTexture:
	var image: Image = Image.create_from_data(
		samples_per_side, samples_per_side, false, Image.FORMAT_RF, heights.to_byte_array()
	)

	return ImageTexture.create_from_image(image)
