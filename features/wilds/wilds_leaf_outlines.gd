class_name WildsLeafOutlines
extends RefCounted
## Contorno das folhas de cada textura de cartão, do mais fino ao mais simples: cantos por folha ->
## os cantos de todas (UV), folha por folha. Escrito por tools_src/leaf_outlines.py.

const BY_TEXTURE: Dictionary[String, Dictionary] = {
	"res://art/nature/Leaves_NormalTree_C.png":
	{
		4:
		[
			Vector2(0.537, 0.054),
			Vector2(0.608, 0.373),
			Vector2(0.461, 0.359),
			Vector2(0.422, 0.212),
			Vector2(0.846, 0.161),
			Vector2(0.722, 0.332),
			Vector2(0.666, 0.262),
			Vector2(0.720, 0.170),
			Vector2(0.139, 0.247),
			Vector2(0.294, 0.272),
			Vector2(0.422, 0.393),
			Vector2(0.317, 0.424),
			Vector2(0.915, 0.346),
			Vector2(0.715, 0.586),
			Vector2(0.627, 0.473),
			Vector2(0.704, 0.346),
			Vector2(0.025, 0.511),
			Vector2(0.271, 0.429),
			Vector2(0.280, 0.538),
			Vector2(0.172, 0.584),
			Vector2(0.539, 0.455),
			Vector2(0.490, 0.636),
			Vector2(0.322, 0.805),
			Vector2(0.333, 0.485),
			Vector2(0.928, 0.652),
			Vector2(0.800, 0.688),
			Vector2(0.665, 0.656),
			Vector2(0.730, 0.591),
			Vector2(0.616, 0.932),
			Vector2(0.493, 0.665),
			Vector2(0.626, 0.634),
			Vector2(0.702, 0.755),
			Vector2(0.068, 0.775),
			Vector2(0.217, 0.619),
			Vector2(0.265, 0.694),
			Vector2(0.201, 0.775),
			Vector2(0.505, 0.794),
			Vector2(0.448, 0.907),
			Vector2(0.409, 0.852),
			Vector2(0.415, 0.748)
		],
		3:
		[
			Vector2(0.340, 0.338),
			Vector2(0.528, 0.080),
			Vector2(0.590, 0.362),
			Vector2(0.613, 0.184),
			Vector2(0.825, 0.169),
			Vector2(0.719, 0.315),
			Vector2(0.575, 0.331),
			Vector2(0.340, 0.400),
			Vector2(0.210, 0.270),
			Vector2(0.549, 0.355),
			Vector2(0.886, 0.355),
			Vector2(0.712, 0.564),
			Vector2(0.280, 0.632),
			Vector2(0.047, 0.516),
			Vector2(0.265, 0.443),
			Vector2(0.667, 0.449),
			Vector2(0.342, 0.773),
			Vector2(0.352, 0.493),
			Vector2(0.598, 0.739),
			Vector2(0.726, 0.611),
			Vector2(0.881, 0.658),
			Vector2(0.761, 0.614),
			Vector2(0.621, 0.902),
			Vector2(0.514, 0.671),
			Vector2(0.305, 0.770),
			Vector2(0.088, 0.770),
			Vector2(0.218, 0.634),
			Vector2(0.404, 0.985),
			Vector2(0.417, 0.767),
			Vector2(0.494, 0.806)
		],
	},
	"res://art/town/trees/textures/T_LeafCluster.png":
	{
		21:
		[
			Vector2(0.640, 0.091),
			Vector2(0.582, 0.188),
			Vector2(0.328, 0.110),
			Vector2(0.379, 0.235),
			Vector2(0.266, 0.145),
			Vector2(0.087, 0.332),
			Vector2(0.145, 0.523),
			Vector2(0.064, 0.543),
			Vector2(0.165, 0.726),
			Vector2(0.321, 0.652),
			Vector2(0.200, 0.784),
			Vector2(0.344, 0.897),
			Vector2(0.593, 0.890),
			Vector2(0.648, 0.757),
			Vector2(0.757, 0.823),
			Vector2(0.644, 0.609),
			Vector2(0.710, 0.508),
			Vector2(0.917, 0.527),
			Vector2(0.901, 0.399),
			Vector2(0.800, 0.406),
			Vector2(0.839, 0.247)
		],
		6:
		[
			Vector2(0.339, 0.935),
			Vector2(0.067, 0.443),
			Vector2(0.295, 0.165),
			Vector2(0.733, 0.137),
			Vector2(0.878, 0.489),
			Vector2(0.721, 0.780)
		],
	},
}
## O menor cartão de quatro cantos (UV) em que cabe tudo o que cada textura pinta.
const CARD_BY_TEXTURE: Dictionary[String, PackedVector2Array] = {
	"res://art/nature/Leaves_NormalTree_C.png":
	[
		Vector2(0.1381, 0.9460),
		Vector2(0.0668, 0.2670),
		Vector2(0.8134, 0.0026),
		Vector2(0.9020, 0.8454)
	],
	"res://art/town/trees/textures/T_LeafCluster.png":
	[
		Vector2(0.1221, 0.9995),
		Vector2(0.0082, 0.1346),
		Vector2(0.8740, 0.0664),
		Vector2(0.9535, 0.8227)
	],
}
