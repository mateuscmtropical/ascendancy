class_name GlasshavenProps
extends Node3D
## As árvores e as miudezas da rua de Glasshaven, das peças que o jogo já tem: a feira do largo,
## bancos, barris, caixotes, lenha, varal, tinas de flor. Lugares na planta (leste, norte, altura):
## números do Claude.

const SMALL_RANGE: float = 85.0
const SMALL_MARGIN: float = 8.0
const TREE_RANGE: float = 650.0
const TREE_MARGIN: float = 40.0
const TRUNK: Vector3 = Vector3(0.7, 4.0, 0.7)
## Cena, leste, norte, altura, giro em graus, tamanho.
const TREES: Array[Array] = [
	["res://art/town/trees/tree_bloom_1.gltf", -19.0, 63.6, 13.9, 30.0, 0.72],
	["res://art/town/trees/tree_bloom_2.gltf", 13.6, 71.0, 13.9, 200.0, 0.62],
	["res://art/town/trees/old_tree_2.gltf", 28.6, 43.0, 7.5, 80.0, 0.42],
	[&"fruit_tree", 20.6, 51.0, 9.1, 0.0, 1.0],
	[&"fruit_tree", -21.0, 54.0, 8.5, 140.0, 1.15],
	[&"shade_tree", 14.0, 90.0, 13.9, 60.0, 0.95],
	["res://art/town/trees/tree_bloom_1.gltf", -22.4, 32.0, 1.6, 100.0, 0.6],
	[&"fruit_tree", 21.8, 16.0, 2.5, 20.0, 1.1],
]
## As do morro em volta e do pomar por dentro do muro: peça, leste, norte, giro, tamanho. A altura
## é a do chão do mundo.
const HILL_TREES: Array[Array] = [
	[&"fruit_tree", 28.0, 14.0, 10.0, 1.2],
	[&"fruit_tree", 33.0, 20.0, 80.0, 1.05],
	[&"fruit_tree", 27.0, 21.5, 160.0, 1.1],
	[&"umbrella_pine", 41.0, 28.0, 0.0, 1.0],
	[&"shade_tree", 46.0, 52.0, 50.0, 1.0],
	[&"shade_tree", 33.0, 64.0, 120.0, 0.9],
	[&"umbrella_pine", 28.0, 80.0, 30.0, 1.1],
	[&"shade_tree", 25.0, 99.0, 200.0, 1.0],
	[&"umbrella_pine", 6.0, 106.0, 70.0, 1.0],
	[&"shade_tree", -12.0, 105.0, 10.0, 1.1],
	[&"umbrella_pine", -33.0, 92.0, 150.0, 1.1],
	[&"shade_tree", -34.0, 74.0, 90.0, 1.0],
	[&"umbrella_pine", -35.0, 56.0, 0.0, 0.95],
	[&"fruit_tree", -32.0, 38.0, 40.0, 1.2],
	[&"shade_tree", -36.0, 22.0, 220.0, 1.0],
]
## Cena (ou peça pintada da vila, WildsPlaceShapes), leste, norte, altura, giro em graus, tamanho.
const GOODS: Array[Array] = [
	["res://art/props/Stall_Empty.gltf", -12.6, 82.6, 14.0, 55.0, 1.0],
	[&"stall_fruit", -12.6, 82.6, 14.0, 55.0, 1.0],
	["res://art/props/Stall_Empty.gltf", 5.4, 70.4, 14.0, -65.0, 1.0],
	[&"stall_cloth", 5.4, 70.4, 14.0, -65.0, 1.0],
	["res://art/town/park_bench.gltf", -5.0, 71.4, 14.0, 180.0, 1.0],
	["res://art/town/park_bench.gltf", -9.8, 76.0, 14.0, -90.0, 1.0],
	["res://art/town/park_bench.gltf", -1.0, 80.0, 14.0, 45.0, 1.0],
	["res://art/town/park_bench.gltf", 40.6, 42.6, 8.0, 90.0, 1.0],
	["res://art/props/Barrel.gltf", -16.2, 71.0, 14.0, 0.0, 1.0],
	["res://art/props/Barrel.gltf", -16.4, 71.9, 14.0, 40.0, 1.0],
	["res://art/props/Barrel_Apples.gltf", -10.6, 83.6, 14.0, 10.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", -13.8, 80.9, 14.0, 20.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", 6.8, 69.0, 14.0, -30.0, 1.0],
	["res://art/props/FarmCrate_Carrot.gltf", -11.0, 82.0, 14.0, 60.0, 1.0],
	["res://art/props/Barrel.gltf", 2.2, 24.9, 1.7, 0.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", 2.3, 23.9, 1.7, 15.0, 1.0],
	["res://art/props/FarmCrate_Apple.gltf", -8.9, 25.2, 1.7, -10.0, 1.0],
	["res://art/props/Barrel.gltf", -11.6, 2.9, 0.0, 0.0, 1.0],
	["res://art/props/Barrel.gltf", -11.5, 3.8, 0.0, 70.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", 9.6, 5.8, 0.0, 25.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", 9.3, 7.0, 0.0, -12.0, 0.8],
	["res://art/props/Bucket_Wooden_1.gltf", 20.4, 6.6, 0.0, 0.0, 1.0],
	["res://art/props/Barrel.gltf", 13.2, 38.8, 5.0, 0.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", 12.3, 38.7, 5.0, 35.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", -15.8, 28.4, 1.7, 5.0, 1.0],
	["res://art/props/Banner_2.gltf", -11.4, 91.9, 17.6, 0.0, 1.0],
	[&"flower_tub", -2.3, 25.0, 1.7, 0.0, 0.9],
	[&"flower_tub", -11.9, 9.4, 0.0, 30.0, 1.0],
	[&"flower_tub", -11.9, 4.9, 0.0, 80.0, 1.0],
	[&"flower_tub", -13.9, 24.4, 1.7, 80.0, 0.9],
	[&"flower_tub", -16.6, 73.6, 14.0, 80.0, 1.0],
	[&"flower_tub", -16.6, 78.4, 14.0, 10.0, 1.0],
	[&"flower_tub", 1.0, 87.6, 14.0, 10.0, 1.0],
	[&"flower_tub", -3.0, 87.6, 14.0, 60.0, 1.0],
	[&"flower_tub", 3.4, 36.6, 6.2, 60.0, 0.9],
	[&"flower_tub", 13.4, 45.0, 9.2, 60.0, 0.9],
	[&"flower_tub", 17.0, 45.0, 9.2, 0.0, 0.9],
	[&"flower_tub", 39.3, 46.2, 8.0, 0.0, 1.0],
	[&"flower_tub", 38.9, 38.8, 8.0, 40.0, 1.0],
	[&"flower_tub", -2.7, 64.4, 14.0, 40.0, 1.0],
	# A feira em volta do largo, fora da roda das pombas: pão, fruta, pano, a mesa e fruta.
	["res://art/props/Stall_Empty.gltf", -5.6, 86.0, 14.0, 0.0, 1.0],
	[&"stall_bread", -5.6, 86.0, 14.0, 0.0, 1.0],
	["res://art/props/FarmCrate_Carrot.gltf", -4.1, 86.0, 14.0, 15.0, 1.0],
	["res://art/props/Stall_Empty.gltf", 2.2, 85.8, 14.0, -15.0, 1.0],
	[&"stall_fruit", 2.2, 85.8, 14.0, -15.0, 1.0],
	["res://art/props/Barrel.gltf", 3.6, 86.6, 14.0, 20.0, 1.0],
	["res://art/props/Stall_Empty.gltf", -14.6, 79.2, 14.0, 80.0, 1.0],
	[&"stall_cloth", -14.6, 79.2, 14.0, 80.0, 1.0],
	["res://art/props/Table_Large.gltf", -14.6, 72.6, 14.0, 100.0, 1.0],
	["res://art/props/FarmCrate_Carrot.gltf", -14.7, 73.5, 14.82, 105.0, 1.0],
	["res://art/props/FarmCrate_Apple.gltf", -14.5, 71.7, 14.82, 85.0, 1.0],
	["res://art/props/Bucket_Wooden_1.gltf", -14.4, 72.6, 14.81, 40.0, 0.9],
	["res://art/props/Stool.gltf", -15.9, 72.35, 14.0, 10.0, 0.82],
	["res://art/props/Stall_Empty.gltf", -5.2, 65.8, 14.0, 180.0, 1.0],
	[&"stall_fruit", -5.2, 65.8, 14.0, 180.0, 1.0],
	["res://art/props/Barrel_Apples.gltf", -3.7, 65.6, 14.0, 30.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", -6.8, 65.2, 14.0, 8.0, 0.9],
	# Os cantos de trabalho rua acima: lenha do forno, roupa no varal, banco do poço, a carroça de
	# feira no pátio do portão, a placa, os caixotes da oficina e o barril do mirante.
	[&"woodpile", 2.5, 27.7, 1.7, 90.0, 1.0],
	[&"clothesline", -16.8, 31.8, 1.7, 0.0, 1.0],
	["res://art/props/Bucket_Wooden_1.gltf", -16.0, 31.0, 1.7, 25.0, 1.3],
	["res://art/town/park_bench.gltf", -13.9, 22.3, 1.7, 90.0, 1.0],
	["res://art/props/Stall_Cart_Empty.gltf", -7.2, 9.2, 0.0, 20.0, 1.0],
	["res://art/props/FarmCrate_Apple.gltf", -5.8, 10.3, 0.0, 35.0, 1.0],
	["res://art/props/Barrel.gltf", -9.9, 10.9, 0.0, 0.0, 1.0],
	["res://art/town/signpost.gltf", -4.6, 6.2, 0.0, 30.0, 1.0],
	["res://art/props/Crate_Wooden.gltf", 9.55, 5.9, 0.88, 50.0, 0.7],
	["res://art/props/Barrel.gltf", 8.4, 7.7, 0.0, 0.0, 1.0],
	["res://art/props/Barrel.gltf", 40.3, 39.5, 8.0, 0.0, 1.0],
]


## relief: (x, z do mundo) -> altura do chão do mundo acima do portão.
func _init(relief: Callable) -> void:
	name = "Props"

	for tree in TREES:
		_plant(tree)

	for tree in HILL_TREES:
		var ground: float = relief.call(GlasshavenSite.GATE + Vector2(tree[1], -tree[2]))

		_plant([tree[0], tree[1], tree[2], ground - 0.1, tree[3], tree[4]])

	for item in GOODS:
		_put(item)


func _plant(tree: Array) -> void:
	var shown: Node3D = _model_of(tree[0])
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	_stand(shown, tree)
	_hide_beyond(shown, TREE_RANGE, TREE_MARGIN)
	box.size = TRUNK
	shape.shape = box
	body.position = shown.position + Vector3.UP * TRUNK.y * 0.5
	body.add_child(shape)
	add_child(body)


func _put(item: Array) -> void:
	var shown: Node3D = _model_of(item[0])

	_stand(shown, item)
	SingleShadow.cast_from(shown)
	_hide_beyond(shown, SMALL_RANGE, SMALL_MARGIN)

	if BuiltPiece.is_solid(item[0]):
		var body: StaticBody3D = StaticBody3D.new()

		body.add_child(BuiltPiece.solid_box(shown))
		add_child(body)


func _hide_beyond(shown: Node3D, end: float, margin: float) -> void:
	for mesh: Node in [shown] + shown.find_children("*", "MeshInstance3D", true, false):
		if mesh is MeshInstance3D:
			(mesh as MeshInstance3D).visibility_range_end = end
			(mesh as MeshInstance3D).visibility_range_end_margin = margin


## Uma cena do disco ou, com nome (StringName), a peça pintada das vilas.
func _model_of(what: Variant) -> Node3D:
	var painted: MeshInstance3D

	if what is String:
		return (load(what) as PackedScene).instantiate()

	painted = MeshInstance3D.new()
	painted.mesh = WildsPlaceShapes.mesh_of(what)

	return painted


func _stand(shown: Node3D, item: Array) -> void:
	shown.position = Glasshaven.spot(item[1], item[2], item[3])
	shown.rotation.y = deg_to_rad(item[4])
	shown.scale *= item[5]
	add_child(shown)
