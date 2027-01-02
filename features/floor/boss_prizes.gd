class_name BossPrizes
extends RefCounted
## Os cartões do que só os chefes do andar 1 dão (BossCatalog): uma arma com nome próprio de cada
## um, rara (azul) em sete e épica (roxa) no da ilha, e a chave do andar. Mesmo formato do
## ItemCatalog, que não comporta mais linhas; GearRoll.info_of olha aqui também. Cada arma é de um
## tipo do catálogo, melhor que a da loja: 15 a 25% mais força pelo mesmo peso. Números do Claude,
## o dono não escolheu. Cada uma tem modelo próprio, com a cara de quem a usava
## (tools_src/build_prize_weapons.py; a do cavaleiro, build_boss_knight.py). O cavaleiro deixa
## também o set dele (KNIGHT_SET): rara (azul) como a espada, 20% mais defesa que a peça de ferro da
## loja pelo mesmo peso. A capa dele é parte do peitoral ("cape", a malha a mais que PlayerOutfit
## veste com a peça), com a defesa, a vida e o peso dela somados, como nas armaduras com capa do
## Elden Ring.

## As peças do set do cavaleiro (BossCatalog "set"); o id é o nome do modelo vestido,
## art/apparel/<id>_<male|female>.glb, como o elmo_ferro.
const KNIGHT_SET: Array[StringName] = [
	&"elmo_cavaleiro",
	&"peitoral_cavaleiro",
	&"manoplas_cavaleiro",
	&"grevas_cavaleiro",
]

const ITEMS: Dictionary[StringName, Dictionary] = {
	&"crownsplitter":
	{
		"name": "Crownsplitter",
		"type": "One-handed axe",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 3,
		"value": 420,
		"model": "res://art/weapons/machado_do_rei.glb",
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
		"text":
		"Aldric swore the First Oath upon this blade. The steel still remembers every word.",
	},
	&"mireglass":
	{
		"name": "Mireglass",
		"type": "One-handed sword",
		"tab": ItemCatalog.Tab.WEAPONS,
		"slot": ItemCatalog.Slot.MAIN_HAND,
		"rarity": 3,
		"value": 360,
		"model": "res://art/weapons/espada_do_brejo.glb",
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
		"model": "res://art/weapons/lanca_do_guardiao.glb",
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
		"model": "res://art/weapons/espada_do_capitao.glb",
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
		"model": "res://art/weapons/adaga_do_alfa.glb",
		"moveset": FighterMoves.Moveset.STAB,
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
		"model": "res://art/weapons/clava_da_presa.glb",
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
		"model": "res://art/weapons/marreta_do_capataz.glb",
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
	&"elmo_cavaleiro":
	{
		"name": "Forsworn Helm",
		"type": "Helm",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.HEAD,
		"rarity": 3,
		"value": 210,
		"model": "res://art/apparel/elmo_cavaleiro_male.glb",
		"stats": {ItemCatalog.Stat.DEFENSE: 19.0, ItemCatalog.Stat.WEIGHT: 5.0},
		"text":
		"A crimson crest still burns above the visor, the one fire Aldric never let go out.",
	},
	&"peitoral_cavaleiro":
	{
		"name": "Forsworn Cuirass",
		"type": "Chest armor",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.BODY,
		"rarity": 3,
		"value": 500,
		"model": "res://art/apparel/peitoral_cavaleiro_male.glb",
		"cape": &"capa_cavaleiro",
		"stats":
		{
			ItemCatalog.Stat.DEFENSE: 36.0,
			ItemCatalog.Stat.HEALTH: 40.0,
			ItemCatalog.Stat.WEIGHT: 12.0,
		},
		"text":
		"Blue fire beats within the steel like a second heart. None dare mend the tattered cape.",
	},
	&"manoplas_cavaleiro":
	{
		"name": "Forsworn Gauntlets",
		"type": "Gauntlets",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.HANDS,
		"rarity": 3,
		"value": 180,
		"model": "res://art/apparel/manoplas_cavaleiro_male.glb",
		"stats": {ItemCatalog.Stat.DEFENSE: 17.0, ItemCatalog.Stat.WEIGHT: 3.0},
		"text":
		"The gauntleted fingers close around any hilt on their own, bound to an oath long broken.",
	},
	&"grevas_cavaleiro":
	{
		"name": "Forsworn Greaves",
		"type": "Greaves",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.LEGS,
		"rarity": 3,
		"value": 210,
		"model": "res://art/apparel/grevas_cavaleiro_male.glb",
		"stats":
		{
			ItemCatalog.Stat.DEFENSE: 19.0,
			ItemCatalog.Stat.STAMINA: 10.0,
			ItemCatalog.Stat.WEIGHT: 5.0,
		},
		"text":
		"Spiked at the knee. They bore the Fourteenth behind a shut gate and never turned back.",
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
