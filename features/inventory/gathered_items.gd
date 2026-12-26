class_name GatheredItems
## O que o jogador junta do mundo gerado: madeira e pedra que sobram das árvores e pedras que ele
## destrói (WildsHarvest), as flores que ele colhe a pé (WildsFlowerPicker) e a carne e o couro dos
## bichos de rebanho (CreatureHerd), e o mel das roças. Cartões no mesmo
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
		"model": "res://art/wilds/boulder.gltf",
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
	# A chave da casa do líder dos bandidos (CampHouse): cai com ele e fica na fechadura.
	&"camp_key":
	{
		"name": "Bandit Leader's Key",
		"type": "Key",
		"tab": ItemCatalog.Tab.MATERIALS,
		"rarity": 3,
		"value": 0,
		"model": "res://art/outlaw_camp/camp_key.gltf",
		"text": "Taken from the leader of a bandit camp. It opens the house he kept locked there.",
	},
	# Modelos provisórios: a carne e a pele do javali e do lobo, até haver próprios.
	&"raw_beef":
	{
		"name": "Raw Beef",
		"type": "Food",
		"tab": ItemCatalog.Tab.CONSUMABLES,
		"rarity": 1,
		"value": 10,
		"restores": {Vitals.Pool.HEALTH: 20.0},
		"model": "res://art/items/boar_meat.glb",
		"text": "A heavy cut of beef. Better roasted. Restores 20 health, more at higher levels.",
	},
	&"raw_pork":
	{
		"name": "Raw Pork",
		"type": "Food",
		"tab": ItemCatalog.Tab.CONSUMABLES,
		"rarity": 1,
		"value": 8,
		"restores": {Vitals.Pool.HEALTH: 15.0},
		"model": "res://art/items/boar_meat.glb",
		"text": "Fatty and pink. Better roasted. Restores 15 health, more at higher levels.",
	},
	# Dos cortiços e da casa das abelhas na lavanda (FarmBees, FieldCache).
	&"honey":
	{
		"name": "Lavender Honey",
		"type": "Food",
		"tab": ItemCatalog.Tab.CONSUMABLES,
		"rarity": 2,
		"value": 14,
		"restores": {Vitals.Pool.HEALTH: 60.0},
		"model": "res://art/items/honey.glb",
		"text": "Still warm from the hive. Restores 60 health, more at higher levels.",
	},
	&"hide":
	{
		"name": "Thick Hide",
		"type": "Material",
		"tab": ItemCatalog.Tab.MATERIALS,
		"rarity": 1,
		"value": 12,
		"model": "res://art/items/wolf_pelt.glb",
		"text": "A tough hide from a grazing animal. Any tanner would take it.",
	},
	&"zebra_hide":
	{
		"name": "Zebra Hide",
		"type": "Material",
		"tab": ItemCatalog.Tab.MATERIALS,
		"rarity": 2,
		"value": 18,
		"model": "res://art/items/wolf_pelt.glb",
		"text": "Striped black and white. No two are the same.",
	},
}
