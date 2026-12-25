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
	&"shade_tree": WildsPlaceParts.Part.SHADE_TREE,
	&"fruit_tree": WildsPlaceParts.Part.FRUIT_TREE,
	&"grove": [],
}
## Eastwater (leste), a vila que vive da chuva que guarda: casas caiadas de cone de pedra seca, a
## Casa da Água no largo e fruteiras. Sem marco pintado no chão: o chafariz dela seca e enche
## (EastwaterWell).
const CONES: Dictionary[StringName, Variant] = {
	&"main":
	[
		WildsWaterParts.Part.TRULLO_PAIR,
		WildsWaterParts.Part.TRULLO_LONG,
		WildsWaterParts.Part.TRULLO_TALL,
		WildsWaterParts.Part.TRULLO_PORCH,
		WildsWaterParts.Part.TRULLO_THREE,
	],
	&"lane":
	[
		WildsWaterParts.Part.TRULLO_PORCH,
		WildsWaterParts.Part.TRULLO_PAIR,
		WildsWaterParts.Part.TRULLO_LONG,
	],
	&"square":
	{
		128.0: WildsWaterParts.Part.WATER_HOUSE,
		80.0: WildsWaterParts.Part.TRULLO_TALL,
		20.0: WildsWaterParts.Part.TRULLO_THREE,
		-31.0: WildsWaterParts.Part.TRULLO_LONG,
		-74.0: WildsWaterParts.Part.TRULLO_PAIR,
		-115.0: WildsWaterParts.Part.TRULLO_TALL,
		-153.0: WildsWaterParts.Part.TRULLO_PORCH,
	},
	&"gate": WildsPlaceParts.Part.VILLAGE_GATE,
	&"gate_side": 4.5,
	&"field": WildsPlaceParts.Part.CROP_ROW,
	&"has_beds": false,
	&"grove":
	[
		WildsFlora.Kind.BROADLEAF_ROUND,
		WildsFlora.Kind.BROADLEAF_FULL,
		WildsFlora.Kind.BROADLEAF_WIDE,
		WildsFlora.Kind.BROADLEAF_TALL,
		WildsFlora.Kind.BLOOM_TREE,
	],
}
const BY_PLACE: Dictionary[String, Dictionary] = {"West village": DOMES, "East village": CONES}
## Colisão dos marcos que não são caixa: [ponto (de lado, para o fundo da fachada), tamanho]. As
## peças de Eastwater trazem as delas (WildsWaterParts.BLOCKS).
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
	return BY_PLACE.get(place.name, CONES)
