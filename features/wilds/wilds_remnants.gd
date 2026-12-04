class_name WildsRemnants
extends Node3D
## O que ficou parado das plantas quebradas de um pedaço do mundo gerado (toco, tronco queimado, a
## metade em pé de um corte e o poste dela), nas coordenadas do pedaço. Cada resto lembra onde
## nasceu: acompanha o chão que afunda ou sobe e volta com ele.

## Resto -> onde ele fica no chão ainda inteiro, e a planta (chave, índice) de onde veio.
var _rest_by_node: Dictionary[Node3D, Vector3] = {}
var _plant_by_node: Dictionary[Node3D, Vector2i] = {}
## Planta -> os restos dela: cada uma que quebra passa por shift_plant.
var _nodes_by_plant: Dictionary[Vector2i, Array] = {}


## A malha do resto da planta em placed; overlay escurece (fuligem), se vier.
func add(plant: Vector2i, mesh: Mesh, placed: Transform3D, overlay: Material) -> void:
	var remnant: MeshInstance3D = MeshInstance3D.new()

	remnant.mesh = mesh
	remnant.transform = placed
	remnant.material_overlay = overlay
	remnant.visibility_range_end = WildsChunkContent.RANGE_BY_REACH[WildsChunkContent.Reach.TREE]
	_keep(remnant, plant)

	if overlay:
		remnant.set_instance_shader_parameter(&"scorch", 1.0)


## Poste que barra quem anda no pé spot, para o que um corte deixou do tronco.
func add_post(plant: Vector2i, spot: Vector3, radius: float, height: float) -> void:
	var post: StaticBody3D = StaticBody3D.new()
	var collision: CollisionShape3D = CollisionShape3D.new()
	var cylinder: CylinderShape3D = CylinderShape3D.new()

	cylinder.radius = radius
	cylinder.height = height
	collision.shape = cylinder
	post.add_child(collision)
	post.position = spot + Vector3.UP * height / 2.0
	_keep(post, plant)


## O chão embaixo da planta subiu shift metros (negativo, desceu).
func shift_plant(plant: Vector2i, shift: float) -> void:
	for node: Node3D in _nodes_by_plant.get(plant, []):
		node.position.y = _rest_by_node[node].y + shift


## Põe os restos dentro de area (x, z do mundo) no chão; shift_at(ponto) é quanto ele subiu ali.
func settle(area: Rect2, shift_at: Callable) -> void:
	for node in _rest_by_node:
		var world: Vector3 = global_position + _rest_by_node[node]

		if area.has_point(Vector2(world.x, world.z)):
			node.position.y = _rest_by_node[node].y + shift_at.call(world)


## Some com os restos que o golpe evapora ou leva com a terra. Devolve as plantas deles e onde
## ficavam no pedaço.
func take_out(hit: WildsFloraHit) -> Dictionary[Vector2i, Vector3]:
	var taken: Dictionary[Vector2i, Vector3] = {}

	for node: Node3D in _rest_by_node.keys():
		var point: Vector3 = global_position + _rest_by_node[node]

		if hit.vaporizes(point) or hit.undermines(point):
			taken[_plant_by_node[node]] = _rest_by_node[node]
			_nodes_by_plant[_plant_by_node[node]].erase(node)
			_rest_by_node.erase(node)
			_plant_by_node.erase(node)
			node.queue_free()

	return taken


func clear() -> void:
	_rest_by_node.keys().map(func(node: Node3D) -> void: node.queue_free())
	_rest_by_node.clear()
	_plant_by_node.clear()
	_nodes_by_plant.clear()


func _keep(node: Node3D, plant: Vector2i) -> void:
	_rest_by_node[node] = node.position
	_plant_by_node[node] = plant
	_nodes_by_plant.get_or_add(plant, []).append(node)
	add_child(node)
