class_name GatheredItems
## O que o jogador junta do mundo gerado: madeira e pedra que sobram das árvores e pedras que ele
## destrói (WildsHarvest) e as flores que ele colhe a pé (WildsFlowerPicker). Cartões no mesmo
## formato do ItemCatalog, que não comporta mais linhas; ItemCatalog.info e GearRoll.info_of olham
## aqui também. Textos em inglês.

## Flor de cada espécie do mundo gerado.
const FLOWER_BY_KIND: Dictionary[WildsFlora.Kind, StringName] = {
	WildsFlora.Kind.FLOWER_SMALL: &"meadow_flower",
	WildsFlora.Kind.FLOWER_TALL: &"tall_flower",
}
const ITEMS: Dictionary[StringName, Dictionary] = {
	&"wood":
	{
		"name": "Wood",
		"type": "Material",
		"tab": ItemCatalog.Tab.MATERIALS,
		"rarity": 1,
		"value": 4,
		# O modelo é provisório: falta um tronco (art/items/wood.glb).
		"model": "res://art/props/Crate_Wooden.gltf",
		"text": "Good timber from the trees of the wild. Chop them down with a sword.",
	},
	&"stone":
	{
		"name": "Stone",
		"type": "Material",
		"tab": ItemCatalog.Tab.MATERIALS,
		"rarity": 1,
		"value": 4,
		"model": "res://art/nature/Rock_Medium_1.gltf",
		"text": "A rough chunk of rock left behind when a boulder breaks.",
	},
	&"meadow_flower":
	{
		"name": "Meadow Flower",
		"type": "Material",
		"tab": ItemCatalog.Tab.MATERIALS,
		"rarity": 1,
		"value": 2,
		"model": "res://art/nature/Flower_3_Group.gltf",
		"text": "A little bunch of wildflowers, picked by hand in the meadows.",
	},
	&"tall_flower":
	{
		"name": "Tall Flower",
		"type": "Material",
		"tab": ItemCatalog.Tab.MATERIALS,
		"rarity": 1,
		"value": 3,
		"model": "res://art/nature/Flower_4_Group.gltf",
		"text": "Long-stemmed blooms that stand above the grass. Picked by hand.",
	},
}
