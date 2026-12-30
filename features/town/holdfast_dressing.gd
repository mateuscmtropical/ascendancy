class_name HoldfastDressing
extends RefCounted
## As árvores e as miudezas de Holdfast, das peças que o jogo já tem (AnchorDressing as põe): os
## pomares da volta da vila, lenha, bancos virados para a vista, barris à porta. Direita = leste,
## frente = sul, a partir do pé da árvore. Números do Claude.

const TOWN_TREES: String = "res://art/town/trees/%s.gltf"
const PROPS: String = AnchorDressing.PROPS
const TOWN: String = AnchorDressing.TOWN
const CAMP: String = AnchorDressing.CAMP
const FARM: String = AnchorDressing.FARM
const TREES: Array[Array] = [
	[&"fruit_tree", -30.0, -72.0, 0.0, 1.1],
	[&"fruit_tree", -38.0, -78.0, 80.0, 1.0],
	[&"fruit_tree", -46.0, -70.0, 160.0, 1.15],
	[&"fruit_tree", -55.0, -62.0, 40.0, 1.0],
	[&"shade_tree", 24.0, -76.0, 0.0, 1.0],
	[&"shade_tree", -76.0, -18.0, 60.0, 1.05],
	[&"fruit_tree", -78.0, 6.0, 20.0, 1.1],
	[&"fruit_tree", -74.0, 20.0, 140.0, 1.0],
	[&"shade_tree", -58.0, 56.0, 200.0, 1.0],
	[&"shade_tree", -8.0, 80.0, 30.0, 1.1],
	[&"umbrella_pine", 104.0, -98.0, 0.0, 1.0],
	[&"umbrella_pine", 98.0, -104.0, 70.0, 0.9],
	[&"umbrella_pine", 196.0, -91.0, 0.0, 0.95],
	[&"fruit_tree", 201.0, -84.0, 0.0, 0.9],
	[&"umbrella_pine", 150.0, -97.0, 120.0, 0.7],
	[&"shade_tree", 148.0, 46.0, 0.0, 1.1],
	[&"shade_tree", 166.0, 40.0, 90.0, 0.95],
	[&"fruit_tree", 158.0, 14.0, 10.0, 1.0],
]
const GOODS: Array[Array] = [
	# A praça.
	[TOWN % "park_bench", -10.6, -49.0, 60.0, 1.0],
	[TOWN % "park_bench", 11.0, -50.0, -65.0, 1.0],
	[&"flower_tub", -5.4, -43.6, 0.0, 1.0],
	[&"flower_tub", 5.4, -43.4, 0.0, 1.0],
	[PROPS % "Barrel_Apples", 13.4, -58.0, 0.0, 1.0],
	[PROPS % "Crate_Wooden", 14.0, -59.4, 14.0, 1.0],
	[PROPS % "Barrel", -14.2, -58.6, 0.0, 1.0],
	# À porta das casas.
	[CAMP % "woodpile", -45.5, -52.0, 40.0, 1.0],
	[PROPS % "Barrel", -30.6, -47.4, 0.0, 1.0],
	[PROPS % "Bucket_Wooden_1", -57.2, -24.0, 0.0, 1.0],
	[&"clothesline", -66.0, 24.0, 70.0, 1.0],
	[PROPS % "Crate_Wooden", -53.8, 23.6, 20.0, 1.0],
	[CAMP % "woodpile", -40.0, 50.0, -50.0, 1.0],
	[&"flower_tub", -30.0, 48.0, 0.0, 1.0],
	[PROPS % "Barrel", 6.6, 61.0, 0.0, 1.0],
	[PROPS % "FarmCrate_Carrot", 25.0, 57.6, 30.0, 1.0],
	[&"flower_tub", 30.0, -52.4, 0.0, 1.0],
	[FARM % "cart", 9.0, -74.0, 24.0, 1.0],
	# Onde se para para olhar a queda e a lagoa.
	[TOWN % "park_bench", 66.0, 14.0, -110.0, 1.0],
	[TOWN % "park_bench", 60.0, -48.0, -140.0, 1.0],
	[TOWN % "park_bench", 134.0, 22.0, 150.0, 1.0],
	# O píer.
	[PROPS % "Barrel", 113.4, -83.4, 0.0, 1.0],
	[PROPS % "Crate_Wooden", 112.0, -84.2, 30.0, 1.0],
	[PROPS % "Crate_Wooden", 113.2, -76.4, -12.0, 0.8],
]
