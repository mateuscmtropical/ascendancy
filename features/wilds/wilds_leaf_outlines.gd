class_name WildsLeafOutlines
extends RefCounted
## Contorno das folhas de cada textura de cartão, do mais fino ao mais simples: cantos por folha ->
## os cantos de todas (UV), folha por folha. Escrito por tools_src/leaf_outlines.py.

const BY_TEXTURE: Dictionary[String, Dictionary] = {
	"res://art/nature/Leaves_NormalTree_C.png":
	{
		4: [Vector2(0.572, 1.122), Vector2(0.081, 0.454), Vector2(0.517, 0.138), Vector2(0.862, 0.427), Vector2(0.820, 0.693), Vector2(0.847, 0.677), Vector2(0.870, 0.722), Vector2(0.830, 0.748), Vector2(0.125, 0.763), Vector2(0.169, 0.705), Vector2(0.231, 0.721), Vector2(0.254, 0.752)],
		3: [Vector2(1.124, -0.266), Vector2(0.617, 0.944), Vector2(0.212, 0.393), Vector2(0.808, 0.607), Vector2(0.860, 0.709), Vector2(0.830, 0.729), Vector2(0.313, 0.745), Vector2(0.136, 0.760), Vector2(0.175, 0.708)],
	},
	"res://art/town/trees/textures/T_LeafCluster.png":
	{
		21: [Vector2(0.603, 0.090), Vector2(0.369, 0.151), Vector2(0.468, 0.458), Vector2(0.366, 0.190), Vector2(0.311, 0.324), Vector2(0.160, 0.276), Vector2(0.071, 0.505), Vector2(0.223, 0.592), Vector2(0.148, 0.676), Vector2(0.325, 0.628), Vector2(0.287, 0.865), Vector2(0.423, 0.729), Vector2(0.400, 0.871), Vector2(0.735, 0.833), Vector2(0.772, 0.702), Vector2(0.662, 0.676), Vector2(0.889, 0.573), Vector2(0.921, 0.381), Vector2(0.748, 0.402), Vector2(0.849, 0.310), Vector2(0.602, 0.213)],
		6: [Vector2(0.520, 0.079), Vector2(0.921, 0.414), Vector2(0.664, 0.847), Vector2(0.318, 0.811), Vector2(0.119, 0.539), Vector2(0.213, 0.300)],
	},
}
## O menor cartão de quatro cantos (UV) em que cabe tudo o que cada textura pinta.
const CARD_BY_TEXTURE: Dictionary[String, Array] = {
	"res://art/nature/Leaves_NormalTree_C.png": [Vector2(0.8582, 0.9401), Vector2(0.0020, 0.8501), Vector2(0.1207, 0.1007), Vector2(0.9985, 0.0546)],
	"res://art/town/trees/textures/T_LeafCluster.png": [Vector2(0.8573, 0.9397), Vector2(0.0020, 0.8498), Vector2(0.1205, 0.1016), Vector2(0.9973, 0.0556)],
}
