class_name Jewels
extends RefCounted
## Necklaces and rings (ItemCatalog.Slot.NECKLACE and RING): they only add to the hero and show
## nothing on his body, as the talismans of Elden Ring and the rings of Dark Souls. Each uses the
## bonuses the clothes already give (health, stamina, defense) and weighs nothing. Same cards as
## ItemCatalog, which has no room for more lines; GearRoll.info_of looks here too. They never drop
## rolled: the arcanist sells the two plain ones, two chests of the knight's keep (DungeonKeep)
## hold the rare ones and two bosses (BossCatalog "jewel") leave the best. Models of
## tools_src/build_jewels.py. Every number here is Claude's; the owner did not pick them.

const ITEMS: Dictionary[StringName, Dictionary] = {
	&"colar_presa":
	{
		"name": "Boar Tusk Cord",
		"type": "Necklace",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.NECKLACE,
		"rarity": 1,
		"value": 60,
		"model": "res://art/items/colar_presa.glb",
		"stats": {ItemCatalog.Stat.HEALTH: 15.0},
		"text": "Every village hunter wears one. The boar it came from does not.",
	},
	&"colar_lua":
	{
		"name": "Moonwater Pendant",
		"type": "Necklace",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.NECKLACE,
		"rarity": 3,
		"value": 240,
		"model": "res://art/items/colar_lua.glb",
		"stats": {ItemCatalog.Stat.STAMINA: 25.0},
		"text":
		(
			"A drop from the cistern beneath the Forsworn Keep. "
			+ "It never runs dry, and neither does your breath."
		),
	},
	&"colar_lago":
	{
		"name": "Heart of the Lake",
		"type": "Necklace",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.NECKLACE,
		"rarity": 4,
		"value": 480,
		"model": "res://art/items/colar_lago.glb",
		"stats": {ItemCatalog.Stat.HEALTH: 40.0, ItemCatalog.Stat.DEFENSE: 8.0},
		"text": "The temple sank around it. Hold it close and the water holds you.",
	},
	&"anel_corredor":
	{
		"name": "Runner's Band",
		"type": "Ring",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.RING,
		"rarity": 2,
		"value": 100,
		"model": "res://art/items/anel_corredor.glb",
		"stats": {ItemCatalog.Stat.STAMINA: 15.0},
		"text": "Two copper threads, twisted by couriers who never learned to walk.",
	},
	&"anel_vigia":
	{
		"name": "Watchman's Signet",
		"type": "Ring",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.RING,
		"rarity": 3,
		"value": 240,
		"model": "res://art/items/anel_vigia.glb",
		"stats": {ItemCatalog.Stat.DEFENSE: 12.0},
		"text":
		(
			"He sealed every watch order of the keep with it, "
			+ "until the night the gate was shut from within."
		),
	},
	&"anel_rei":
	{
		"name": "Goblin King's Ring",
		"type": "Ring",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.RING,
		"rarity": 5,
		"value": 650,
		"model": "res://art/items/anel_rei.glb",
		"stats":
		{
			ItemCatalog.Stat.HEALTH: 40.0,
			ItemCatalog.Stat.STAMINA: 20.0,
			ItemCatalog.Stat.DEFENSE: 12.0
		},
		"text": "Made for a thumb. Grashnak called it his second crown.",
	},
}
