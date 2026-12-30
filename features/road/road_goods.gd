class_name RoadGoods
extends RefCounted
## As peças de art/road postas no mundo, com a caixa em que o herói esbarra.

const PATH: String = "res://art/road/%s.gltf"
const WORLD_LAYER: int = 1


static func piece(goods: String, at: Transform3D = Transform3D.IDENTITY) -> Node3D:
	var model: Node3D = (load(PATH % goods) as PackedScene).instantiate()

	model.name = goods.to_pascal_case()
	model.transform = at

	return model


static func solid(size: Vector3, middle: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = size
	shape.shape = box
	shape.position = middle
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	body.add_child(shape)

	return body
