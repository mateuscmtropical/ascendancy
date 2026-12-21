class_name BossPrizes
extends RefCounted
## Os cartões do que só os chefes do andar 1 dão (BossCatalog): uma arma com nome próprio de cada
## um, rara (azul) em sete e épica (roxa) no da ilha, e a chave do andar. Mesmo formato do
## ItemCatalog, que não comporta mais linhas; GearRoll.info_of olha aqui também. Cada arma é de um
## tipo do catálogo, melhor que a da loja: 15 a 25% mais força pelo mesmo peso. Números do Claude,
## o dono não escolheu. Sete ainda usam o modelo da arma comum do tipo; a do cavaleiro tem modelo
## próprio. O cavaleiro deixa também o set dele (KNIGHT_SET): rara (azul) como a espada, 20% mais
## defesa que a peça de ferro da loja pelo mesmo peso.

## As peças do set do cavaleiro (BossCatalog "set"); o id é o nome do modelo vestido,
## art/apparel/<id>_<male|female>.glb, como o elmo_ferro.
const KNIGHT_SET: Array[StringName] = [
	&"elmo_cavaleiro",
	&"peitoral_cavaleiro",
	&"manoplas_cavaleiro",
	&"grevas_cavaleiro",
	&"capa_cavaleiro",
]
## Ponto único da troca de modelo: enquanto o modelo próprio da peça não existe, ela veste e mostra
## no ícone o da peça comum daqui. Chegou o .glb próprio, o corpo já o usa (PlayerOutfit); o ícone
## muda trocando o "model" da ficha.
const STAND_IN_BY_PIECE: Dictionary[StringName, StringName] = {
	&"elmo_cavaleiro": &"elmo_ferro",
	&"peitoral_cavaleiro": &"peitoral_ferro",
	&"manoplas_cavaleiro": &"manoplas_ferro",
	&"grevas_cavaleiro": &"grevas_ferro",
	&"capa_cavaleiro": &"capa_viagem",
}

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
	&"elmo_cavaleiro":
	{
		"name": "Forsworn Helm",
		"type": "Helm",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.HEAD,
		"rarity": 3,
		"value": 210,
		"model": "res://art/apparel/elmo_ferro_male.glb",
		"stats": {ItemCatalog.Stat.DEFENSE: 19.0, ItemCatalog.Stat.WEIGHT: 5.0},
		"text": "A blue crest still rises from it, the one colour Aldric never betrayed.",
	},
	&"peitoral_cavaleiro":
	{
		"name": "Forsworn Cuirass",
		"type": "Chest armor",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.BODY,
		"rarity": 3,
		"value": 340,
		"model": "res://art/apparel/peitoral_ferro_male.glb",
		"stats":
		{
			ItemCatalog.Stat.DEFENSE: 24.0,
			ItemCatalog.Stat.HEALTH: 20.0,
			ItemCatalog.Stat.WEIGHT: 10.0,
		},
		"text": "Dark steel veined with a cold blue light that beats like a second heart.",
	},
	&"manoplas_cavaleiro":
	{
		"name": "Forsworn Gauntlets",
		"type": "Gauntlets",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.HANDS,
		"rarity": 3,
		"value": 180,
		"model": "res://art/apparel/manoplas_ferro_male.glb",
		"stats": {ItemCatalog.Stat.DEFENSE: 17.0, ItemCatalog.Stat.WEIGHT: 3.0},
		"text": "The fingers close on their own around any hilt, out of old habit.",
	},
	&"grevas_cavaleiro":
	{
		"name": "Forsworn Greaves",
		"type": "Greaves",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.LEGS,
		"rarity": 3,
		"value": 210,
		"model": "res://art/apparel/grevas_ferro_male.glb",
		"stats":
		{
			ItemCatalog.Stat.DEFENSE: 19.0,
			ItemCatalog.Stat.STAMINA: 10.0,
			ItemCatalog.Stat.WEIGHT: 5.0,
		},
		"text": "Spiked at the knee. They walked away from an oath and never slowed down.",
	},
	&"capa_cavaleiro":
	{
		"name": "Forsworn Tattered Cape",
		"type": "Cloak",
		"tab": ItemCatalog.Tab.APPAREL,
		"slot": ItemCatalog.Slot.CLOAK,
		"rarity": 3,
		"value": 160,
		"model": "res://art/apparel/capa_viagem_male.glb",
		"stats":
		{
			ItemCatalog.Stat.DEFENSE: 12.0,
			ItemCatalog.Stat.HEALTH: 20.0,
			ItemCatalog.Stat.WEIGHT: 2.0,
		},
		"text": "Torn by every battle since the vow broke. Nobody has dared to mend it.",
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
