class_name BossPrizes
extends RefCounted
## Os cartões do que só os chefes do andar 1 dão (BossCatalog): uma arma com nome próprio de cada
## um, rara (azul) em sete e épica (roxa) no da ilha, e a chave do andar. Mesmo formato do
## ItemCatalog, que não comporta mais linhas; GearRoll.info_of olha aqui também. Cada arma é de um
## tipo do catálogo, melhor que a da loja: 15 a 25% mais força pelo mesmo peso. Números do Claude,
## o dono não escolheu. Sete ainda usam o modelo da arma comum do tipo; a do cavaleiro tem modelo
## próprio.

const ITEMS: Dictionary[StringName, Dictionary] = {
	&"crownsplitter":
	{
		"name": "Crownsplitter",
		"type": "One-handed axe",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 3,
		"value": 420,
		"model": "res://art/weapons/machado.glb",
		"moveset": FighterMoves.Moveset.SMASH,
		"stats":
		{
			ItemCatalog.Stat.POWER: 1.6,
			ItemCatalog.Stat.REACH: 0.1,
			ItemCatalog.Stat.SPEED: 0.85,
			ItemCatalog.Stat.WEIGHT: 5.0,
		},
		"text": "The axe Grashnak used to settle who would be king. Nobody asked twice.",
	},
	&"oathbreaker":
	{
		"name": "Oathbreaker",
		"type": "Greatsword",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 3,
		"value": 400,
		"model": "res://art/weapons/espada_renegada.glb",
		"stats":
		{
			ItemCatalog.Stat.POWER: 1.5,
			ItemCatalog.Stat.REACH: 0.45,
			ItemCatalog.Stat.SPEED: 0.85,
			ItemCatalog.Stat.WEIGHT: 7.0,
		},
		"text": "Aldric swore on this blade, and it still remembers every word.",
	},
	&"mireglass":
	{
		"name": "Mireglass",
		"type": "One-handed sword",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 3,
		"value": 360,
		"model": "res://art/weapons/espada_curta.glb",
		"stats":
		{
			ItemCatalog.Stat.POWER: 1.25,
			ItemCatalog.Stat.REACH: 0.1,
			ItemCatalog.Stat.SPEED: 1.1,
			ItemCatalog.Stat.WEIGHT: 3.0,
		},
		"text": "Years inside the slime ate the rust and left only the edge.",
	},
	&"tidewarden":
	{
		"name": "Tidewarden",
		"type": "Spear",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 4,
		"value": 620,
		"model": "res://art/weapons/lanca.glb",
		"moveset": FighterMoves.Moveset.THRUST,
		"stats":
		{
			ItemCatalog.Stat.POWER: 1.4,
			ItemCatalog.Stat.REACH: 0.7,
			ItemCatalog.Stat.SPEED: 1.0,
			ItemCatalog.Stat.WEIGHT: 4.0,
		},
		"text": "It kept the temple when the lake took everyone else.",
	},
	&"captains_warrant":
	{
		"name": "Captain's Warrant",
		"type": "Longsword",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 3,
		"value": 320,
		"model": "res://art/weapons/espada_longa.glb",
		"stats":
		{
			ItemCatalog.Stat.POWER: 1.4,
			ItemCatalog.Stat.REACH: 0.3,
			ItemCatalog.Stat.SPEED: 0.9,
			ItemCatalog.Stat.WEIGHT: 5.0,
		},
		"text": "The only papers Varric ever showed at a gate.",
	},
	&"alphas_fang":
	{
		"name": "Alpha's Fang",
		"type": "Dagger",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 3,
		"value": 300,
		"model": "res://art/weapons/adaga.glb",
		"moveset": FighterMoves.Moveset.THRUST,
		"one_hand_only": true,
		"stats":
		{
			ItemCatalog.Stat.POWER: 0.85,
			ItemCatalog.Stat.REACH: -0.1,
			ItemCatalog.Stat.SPEED: 1.35,
			ItemCatalog.Stat.WEIGHT: 1.0,
		},
		"text": "Still cold to the touch, whatever the season.",
	},
	&"tuskbreaker":
	{
		"name": "Tuskbreaker",
		"type": "One-handed club",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 3,
		"value": 280,
		"model": "res://art/weapons/clava.glb",
		"stats":
		{
			ItemCatalog.Stat.POWER: 1.35,
			ItemCatalog.Stat.REACH: 0.0,
			ItemCatalog.Stat.SPEED: 0.9,
			ItemCatalog.Stat.WEIGHT: 4.0,
		},
		"text": "Found wedged between two rocks, beside the half of a tusk that lost.",
	},
	&"foremans_maul":
	{
		"name": "Foreman's Maul",
		"type": "One-handed mace",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 3,
		"value": 260,
		"model": "res://art/weapons/maca.glb",
		"moveset": FighterMoves.Moveset.SMASH,
		"stats":
		{
			ItemCatalog.Stat.POWER: 1.5,
			ItemCatalog.Stat.REACH: 0.0,
			ItemCatalog.Stat.SPEED: 0.8,
			ItemCatalog.Stat.WEIGHT: 6.0,
		},
		"text": "Grubnik counted the hours with it, mostly on other people's helmets.",
	},
	&"floor_key_1":
	{
		"name": "First Floor Key",
		"type": "Key item",
		"tab": ItemCatalog.Tab.MATERIALS,
		"rarity": 5,
		"value": 0,
		"model": "res://art/bosses/floor_key.glb",
		"text":
		"Cold iron and gold, too heavy for its size. Somewhere above, a door knows its shape.",
	},
}
