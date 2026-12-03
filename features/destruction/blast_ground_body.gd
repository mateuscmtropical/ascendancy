class_name BlastGroundBody
extends StaticBody3D
## Colisão de um BlastGround: o relevo fixo mais a cratera, numa célula por metro ou, com as
## amostras mais separadas que isso, numa célula por amostra. Quem está em cima (RIDER_GROUP) sobe
## com o chão que se levanta: a borda da cratera ou a cova que sara o deixariam embaixo do mundo.

const RIDER_GROUP: StringName = &"rides_the_ground"
## Quem está até isto abaixo da quina mais alta da célula ainda está em cima do chão.
const STANDING_SLACK: float = 2.0
const CORNERS: Array[Vector2i] = [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]

var shape: HeightMapShape3D = HeightMapShape3D.new()

var _relief: GroundRelief
## Lado de uma célula, em metros.
var _cell: float
var _vertices_per_meter: float


func _init(size: float, vertices_per_meter: float, relief: GroundRelief) -> void:
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var cells_per_side: int = cells_per_side_for(size, vertices_per_meter)

	_relief = relief
	_cell = cell_for(vertices_per_meter)
	_vertices_per_meter = vertices_per_meter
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
	settle(cells_over(_relief, crater, _vertices_per_meter))


## Põe na colisão as alturas já contadas por cells_over.
func settle(heights: PackedFloat32Array) -> void:
	_lift_riders(shape.map_data, heights)
	shape.map_data = heights


## Altura de cada célula com a cratera (uma altura por amostra) por cima do relevo. Só conta: pode
## rodar numa thread.
static func cells_over(
	relief: GroundRelief, crater: PackedFloat32Array, vertices_per_meter: float
) -> PackedFloat32Array:
	var cell: float = cell_for(vertices_per_meter)
	var step: int = roundi(cell * vertices_per_meter)
	var samples_per_side: int = roundi(sqrt(crater.size()))
	@warning_ignore("integer_division")
	var cells_per_side: int = (samples_per_side - 1) / step + 1
	var heights: PackedFloat32Array = relief.cell_heights(cells_per_side, cell).duplicate()

	for index in heights.size():
		@warning_ignore("integer_division")
		var row: int = index / cells_per_side
		var sample: int = (row * samples_per_side + index % cells_per_side) * step

		heights[index] += crater[sample] / cell

	return heights


func _lift_riders(before: PackedFloat32Array, after: PackedFloat32Array) -> void:
	if not is_inside_tree():
		return

	for rider: Node3D in get_tree().get_nodes_in_group(RIDER_GROUP):
		var old_top: float = _top_under(rider, before)
		var new_top: float = _top_under(rider, after)
		var height: float = rider.global_position.y

		if height > old_top - STANDING_SLACK and height < new_top and new_top > old_top:
			rider.global_position.y = new_top


## A quina mais alta (y do mundo) da célula embaixo de rider; -INF fora do chão.
func _top_under(rider: Node3D, heights: PackedFloat32Array) -> float:
	var cells_per_side: int = shape.map_width
	var local: Vector3 = to_local(rider.global_position) / _cell
	var middle: float = (cells_per_side - 1) / 2.0
	var cell: Vector2i = Vector2i((Vector2(local.x, local.z) + Vector2.ONE * middle).floor())
	var inside: Rect2i = Rect2i(Vector2i.ZERO, Vector2i.ONE * (cells_per_side - 1))
	var top: float = -INF

	if not inside.has_point(cell):
		return top

	for corner in CORNERS:
		var spot: Vector2i = cell + corner

		top = maxf(top, heights[spot.y * cells_per_side + spot.x])

	return global_position.y + top * _cell
