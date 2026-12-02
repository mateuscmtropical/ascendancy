class_name BlastGroundBody
extends StaticBody3D
## Colisão de um BlastGround: o relevo fixo mais a cratera, numa célula por metro ou, com as
## amostras mais separadas que isso, numa célula por amostra.

var shape: HeightMapShape3D = HeightMapShape3D.new()

var _relief: GroundRelief
## Lado de uma célula, em metros e em amostras do chão.
var _cell: float
var _step: int
var _samples_per_side: int


func _init(size: float, vertices_per_meter: float, relief: GroundRelief) -> void:
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var cells_per_side: int = cells_per_side_for(size, vertices_per_meter)

	_relief = relief
	_cell = cell_for(vertices_per_meter)
	_step = roundi(_cell * vertices_per_meter)
	_samples_per_side = roundi(size * vertices_per_meter) + 1
	shape.map_width = cells_per_side
	shape.map_depth = cells_per_side
	shape.map_data = relief.cell_heights(cells_per_side, _cell)
	shape_node.shape = shape
	shape_node.scale = Vector3.ONE * _cell
	name = "Body"
	collision_layer = Destruction.WORLD_LAYER
	collision_mask = 0
	add_child(shape_node)


static func cell_for(vertices_per_meter: float) -> float:
	return maxf(1.0, 1.0 / vertices_per_meter)


static func cells_per_side_for(size: float, vertices_per_meter: float) -> int:
	return roundi(size / cell_for(vertices_per_meter)) + 1


## Faz as contas do relevo (guardadas nele): pode rodar numa thread antes de o chão entrar na cena.
static func warm_relief(relief: GroundRelief, size: float, vertices_per_meter: float) -> void:
	relief.cell_heights(cells_per_side_for(size, vertices_per_meter), cell_for(vertices_per_meter))
	relief.span()


## Põe na colisão a cratera de agora (uma altura por amostra do chão).
func follow(crater: PackedFloat32Array) -> void:
	var cells_per_side: int = shape.map_width
	var heights: PackedFloat32Array = _relief.cell_heights(cells_per_side, _cell).duplicate()

	for index in heights.size():
		@warning_ignore("integer_division")
		var row: int = index / cells_per_side
		var sample: int = (row * _samples_per_side + index % cells_per_side) * _step

		heights[index] += crater[sample] / _cell

	shape.map_data = heights
