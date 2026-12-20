class_name WildsVillageTheme
extends RefCounted
## O que muda de uma vila para a outra em cima da mesma planta (WildsVillagePlan): as casas, o que
## fica em roda do largo, o marco no meio dele, o pórtico e as árvores. Só dados. Cada vila tem o
## próprio conjunto de casas; trocar só a cor não faz outra vila.

## Vila das cúpulas (oeste): igreja de madeira de cúpula em pera com sino à parte, casas de tábua
## pintada com varanda e lambrequim, portal com cúpula, ovo pintado, trigo e pinheiros de copa alta.
const DOMES: Dictionary[StringName, Variant] = {
	&"main":
	[
		WildsPlaceParts.Part.DOME_PORCH_A,
		WildsPlaceParts.Part.DOME_TALL_A,
		WildsPlaceParts.Part.DOME_SMALL_A,
		WildsPlaceParts.Part.DOME_LONG_A,
		WildsPlaceParts.Part.DOME_TALL_B,
		WildsPlaceParts.Part.DOME_PORCH_B,
	],
	&"lane":
	[
		WildsPlaceParts.Part.DOME_SMALL_B,
		WildsPlaceParts.Part.DOME_LONG_B,
		WildsPlaceParts.Part.DOME_PORCH_A,
		WildsPlaceParts.Part.DOME_SMALL_A,
		WildsPlaceParts.Part.DOME_LONG_A,
	],
	&"square":
	{
		128.0: WildsPlaceParts.Part.DOME_CHURCH,
		80.0: WildsPlaceParts.Part.DOME_BELL_TOWER,
		20.0: WildsPlaceParts.Part.DOME_SMALL_B,
		-31.0: WildsPlaceParts.Part.DOME_LONG_A,
		-74.0: WildsPlaceParts.Part.DOME_TALL_A,
		-115.0: WildsPlaceParts.Part.DOME_PORCH_A,
		-153.0: WildsPlaceParts.Part.DOME_SMALL_A,
	},
	&"monument": WildsPlaceParts.Part.DOME_EGG,
	&"gate": WildsPlaceParts.Part.DOME_PORTAL,
	&"gate_side": 5.7,
	&"field": WildsPlaceParts.Part.WHEAT,
	&"tall_tree": WildsPlaceParts.Part.UMBRELLA_PINE,
	&"has_beds": true,
	&"has_blank_walls": false,
	&"grove":
	[
		WildsFlora.Kind.BROADLEAF_ROUND,
		WildsFlora.Kind.BROADLEAF_FULL,
		WildsFlora.Kind.BROADLEAF_WIDE,
		WildsFlora.Kind.BROADLEAF_TALL,
	],
}
## Vila ainda com as casas da vila inicial (leste), até ganhar as dela.
const PLAIN: Dictionary[StringName, Variant] = {
	&"main":
	[
		WildsPlaceParts.Part.HOUSE_PEDRA,
		WildsPlaceParts.Part.HOUSE_CHALE,
		WildsPlaceParts.Part.HOUSE_TERREA,
		WildsPlaceParts.Part.HOUSE_TUDOR,
		WildsPlaceParts.Part.HOUSE_TERREA_B,
	],
	&"lane":
	[
		WildsPlaceParts.Part.HOUSE_TERREA,
		WildsPlaceParts.Part.HOUSE_PEDRA,
		WildsPlaceParts.Part.HOUSE_TERREA_B,
	],
	&"square":
	{
		157.0: WildsPlaceParts.Part.TOWER_STONE,
		20.0: WildsPlaceParts.Part.HOUSE_CHALE,
		80.0: WildsPlaceParts.Part.HOUSE_TUDOR,
		118.0: WildsPlaceParts.Part.HOUSE_PEDRA,
		-31.0: WildsPlaceParts.Part.HOUSE_PEDRA,
		-66.0: WildsPlaceParts.Part.HOUSE_TERREA,
		-120.0: WildsPlaceParts.Part.HOUSE_CHALE,
		-154.0: WildsPlaceParts.Part.HOUSE_TERREA_B,
	},
	&"monument": WildsPlaceParts.Part.FOUNTAIN_SMALL,
	&"gate": WildsPlaceParts.Part.VILLAGE_GATE,
	&"gate_side": 4.5,
	&"field": WildsPlaceParts.Part.CROP_ROW,
	&"has_beds": false,
	&"has_blank_walls": true,
	&"grove":
	[
		WildsFlora.Kind.BROADLEAF_ROUND,
		WildsFlora.Kind.BROADLEAF_FULL,
		WildsFlora.Kind.BROADLEAF_WIDE,
		WildsFlora.Kind.BROADLEAF_TALL,
		WildsFlora.Kind.BLOOM_TREE,
	],
}
const BY_PLACE: Dictionary[String, Dictionary] = {"West village": DOMES}
## Colisão dos marcos que não são caixa: [ponto (de lado, para o fundo da fachada), tamanho].
const BLOCKS: Dictionary[int, Array] = {
	WildsPlaceParts.Part.DOME_CHURCH:
	[
		[Vector2(0.0, 10.2), Vector3(7.2, 9.0, 16.6)],
		[Vector2(0.0, 10.2), Vector3(14.9, 9.0, 7.2)],
		[Vector2(0.0, 1.1), Vector3(3.6, 5.0, 1.9)],
	],
	WildsPlaceParts.Part.DOME_BELL_TOWER: [[Vector2(0.0, 3.0), Vector3(4.2, 3.4, 4.2)]],
}


static func of(place: WildsPlace) -> Dictionary:
	return BY_PLACE.get(place.name, PLAIN)
