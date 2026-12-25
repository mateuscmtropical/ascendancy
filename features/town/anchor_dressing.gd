class_name AnchorDressing
extends Node3D
## As árvores e as miudezas de Anchorfoot, das peças que o jogo já tem: a feira no patamar de
## baixo, a sucata de corrente e a lenha da ferraria, bancos e tinas na praça e na varanda de
## cima. Lugares nos eixos do lugar (direita, frente): números do Claude.

const SMALL_RANGE: float = 95.0
const SMALL_MARGIN: float = 8.0
const TREE_RANGE: float = 420.0
const TREE_MARGIN: float = 40.0
const TRUNK: Vector3 = Vector3(0.7, 4.0, 0.7)
const PROPS: String = "res://art/props/%s.gltf"
const TOWN: String = "res://art/town/%s.gltf"
const CAMP: String = "res://art/outlaw_camp/%s.gltf"
const FARM: String = "res://art/westfold/%s.gltf"
## Peça pintada da vila (WildsPlaceShapes) ou cena, direita, frente, giro em graus, tamanho.
const TREES: Array[Array] = [
	["res://art/town/trees/old_tree_2.gltf", -31.0, 21.5, 20.0, 0.5],
	["res://art/town/trees/tree_bloom_1.gltf", 33.0, 21.0, 70.0, 0.62],
	[&"umbrella_pine", -39.5, 77.0, 0.0, 0.9],
	[&"umbrella_pine", 38.5, 80.0, 40.0, 0.95],
	[&"umbrella_pine", -43.0, 96.0, 80.0, 1.0],
	[&"fruit_tree", 23.5, 41.0, 0.0, 1.1],
	[&"fruit_tree", -42.0, 114.0, 10.0, 1.1],
	[&"fruit_tree", -41.0, 122.0, 130.0, 1.0],
	[&"fruit_tree", -24.0, 92.0, 50.0, 1.05],
	[&"shade_tree", 31.5, 134.0, 0.0, 0.9],
	[&"fruit_tree", 32.0, 121.0, 90.0, 1.0],
	[&"shade_tree", -38.5, 40.0, 30.0, 0.85],
]
const GOODS: Array[Array] = [
	# A feira do patamar de baixo.
	[PROPS % "Stall_Empty", -16.5, 112.5, 90.0, 1.0],
	[&"stall_fruit", -16.5, 112.5, 90.0, 1.0],
	[PROPS % "Stall_Empty", -16.5, 107.5, 90.0, 1.0],
	[&"stall_cloth", -16.5, 107.5, 90.0, 1.0],
	[PROPS % "Stall_Cart_Empty", -22.5, 114.5, 160.0, 1.0],
	[PROPS % "FarmCrate_Apple", -14.4, 114.6, 15.0, 1.0],
	[PROPS % "FarmCrate_Carrot", -14.2, 115.7, -20.0, 1.0],
	[PROPS % "Barrel_Apples", -14.6, 105.2, 0.0, 1.0],
	[PROPS % "Barrel", -24.6, 107.6, 0.0, 1.0],
	[PROPS % "Barrel", -25.3, 108.6, 30.0, 1.0],
	[TOWN % "park_bench", -26.0, 93.6, 180.0, 1.0],
	# O patamar da direita, em baixo.
	[&"clothesline", 27.0, 125.0, 0.0, 1.0],
	[PROPS % "Bucket_Wooden_1", 25.0, 123.8, 0.0, 1.0],
	[PROPS % "Crate_Wooden", 12.6, 122.6, 12.0, 1.0],
	[PROPS % "Crate_Wooden", 12.8, 121.4, -8.0, 0.8],
	[PROPS % "Barrel", 12.4, 107.2, 0.0, 1.0],
	[TOWN % "park_bench", 12.2, 98.0, 90.0, 1.0],
	[&"flower_tub", 12.0, 126.6, 0.0, 1.0],
	# A ferraria: elos partidos, lenha e barris de têmpera.
	[FARM % "shard", -24.0, 47.5, 30.0, 0.8],
	[FARM % "shard", -27.0, 44.0, 140.0, 1.0],
	[FARM % "cart", -10.8, 49.4, 8.0, 1.0],
	[CAMP % "woodpile", -25.0, 38.0, 90.0, 1.0],
	[CAMP % "weapon_rack", -11.2, 35.0, 90.0, 1.0],
	[PROPS % "Barrel", -11.0, 38.4, 0.0, 1.0],
	[PROPS % "Barrel", -11.8, 37.6, 50.0, 1.0],
	[PROPS % "Crate_Wooden", -11.2, 46.4, 20.0, 1.0],
	# A varanda de cima, de onde se vê o vale.
	[TOWN % "park_bench", 12.0, 48.0, -90.0, 1.0],
	[TOWN % "park_bench", 12.0, 40.5, -90.0, 1.0],
	[TOWN % "park_bench", 30.0, 82.4, 0.0, 1.0],
	[&"flower_tub", 12.0, 44.2, 0.0, 1.0],
	[&"flower_tub", 12.4, 65.0, 0.0, 1.0],
	[&"flower_tub", 12.4, 79.0, 0.0, 1.0],
	[&"flower_tub", 26.5, 82.2, 0.0, 1.0],
	# A praça ao pé da muralha.
	[TOWN % "park_bench", -28.0, 24.6, 180.0, 1.0],
	[TOWN % "park_bench", 30.0, 24.4, 180.0, 1.0],
	[PROPS % "Stall_Empty", 11.8, 25.4, -90.0, 1.0],
	[&"stall_bread", 11.8, 25.4, -90.0, 1.0],
	[PROPS % "Stall_Empty", -10.4, 23.6, 90.0, 1.0],
	[&"stall_cloth", -10.4, 23.6, 90.0, 1.0],
	[PROPS % "Barrel_Apples", 9.6, 22.6, 0.0, 1.0],
	[PROPS % "Crate_Wooden", -12.6, 9.4, 14.0, 1.0],
	[PROPS % "Barrel", -12.4, 8.0, 0.0, 1.0],
	[&"flower_tub", 13.6, 9.0, 0.0, 1.0],
	[&"flower_tub", 28.8, 9.0, 0.0, 1.0],
	[&"flower_tub", -27.6, 8.8, 0.0, 1.0],
]


## Outro povoado traz as árvores e as miudezas dele (Holdfast).
func _init(place: Node3D, trees: Array[Array] = TREES, goods: Array[Array] = GOODS) -> void:
	name = "Dressing"

	for tree in trees:
		_plant(tree, place)

	for item in goods:
		var shown: Node3D = _stand(item, place, SMALL_RANGE, SMALL_MARGIN)

		if BuiltPiece.is_solid(item[0]):
			var body: StaticBody3D = StaticBody3D.new()

			body.add_child(BuiltPiece.solid_box(shown))
			add_child(body)


func _plant(tree: Array, place: Node3D) -> void:
	var shown: Node3D = _stand(tree, place, TREE_RANGE, TREE_MARGIN)
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = TRUNK
	shape.shape = box
	body.position = shown.position + Vector3.UP * TRUNK.y * 0.5
	body.add_child(shape)
	add_child(body)


func _stand(item: Array, place: Node3D, end: float, margin: float) -> Node3D:
	var shown: Node3D = _model_of(item[0])

	shown.position = place.spot(item[1], item[2])
	shown.rotation.y = deg_to_rad(item[3])
	shown.scale *= item[4]
	add_child(shown)

	for mesh: Node in [shown] + shown.find_children("*", "MeshInstance3D", true, false):
		if mesh is MeshInstance3D:
			(mesh as MeshInstance3D).visibility_range_end = end
			(mesh as MeshInstance3D).visibility_range_end_margin = margin

	return shown


## Uma cena do disco ou, com nome (StringName), a peça pintada das vilas.
func _model_of(what: Variant) -> Node3D:
	var painted: MeshInstance3D

	if what is String:
		return (load(what) as PackedScene).instantiate()

	painted = MeshInstance3D.new()
	painted.mesh = WildsPlaceShapes.mesh_of(what)

	return painted
