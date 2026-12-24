class_name ItemCatalog
## Os itens que existem no andar 1: o nome, a aba do inventário, a raridade (1 a 5 estrelas, a cor
## do cartão como no Genshin), o modelo que vira o ícone, o texto do painel e o valor em moedas
## (o preço na loja; a loja paga SELL_SHARE dele na venda, como o NPC do Ragnarok). Os consumíveis
## dizem quanto devolvem de cada barra; o que se veste ou se empunha traz os status (stats). Na
## roupa, a defesa vem das estrelas, não do tipo da peça: a da loja é a do tipo comprado (alfaiate
## 1 estrela, armeiro 3), e a que cai de bicho sai sorteada (GearRoll). Textos em inglês.
## Porquês dos números em docs/review/economia_referencias.md e equipamento_referencias.md.

enum Tab { WEAPONS, MATERIALS, CONSUMABLES, APPAREL }
## Onde o item se equipa: a espada na mão principal, o escudo na outra e uma peça de roupa em
## cada lugar do corpo (NONE: não se equipa).
enum Slot { NONE, MAIN_HAND, OFF_HAND, HEAD, BODY, HANDS, LEGS, NECKLACE, RING }
## Status de uma peça. Roupa: defesa, vida e estamina a mais e peso. Arma: força do corte (1 =
## espada curta), alcance a mais em metros, velocidade do golpe (1 = a dos clipes) e peso.
enum Stat { DEFENSE, HEALTH, STAMINA, WEIGHT, POWER, REACH, SPEED }

## A loja paga esta parte do valor (arredondada para baixo) por um item vendido.
const SELL_SHARE: float = 0.5
const ITEMS: Dictionary[StringName, Dictionary] = {
	&"espada_curta":
	{
		"name": "Worn Shortsword",
		"type": "One-handed sword",
		"tab": Tab.WEAPONS,
		"slot": Slot.MAIN_HAND,
		"rarity": 2,
		"value": 80,
		"model": "res://art/weapons/espada_curta.glb",
		"stats": {Stat.POWER: 1.0, Stat.REACH: 0.0, Stat.SPEED: 1.0, Stat.WEIGHT: 3.0},
		"text": "A beginner's blade, its edge worn down by practice. It still cuts.",
	},
	&"broquel":
	{
		"name": "Plank Buckler",
		"type": "Shield",
		"tab": Tab.WEAPONS,
		"slot": Slot.OFF_HAND,
		"rarity": 2,
		"value": 60,
		"model": "res://art/weapons/broquel.glb",
		"stats": {Stat.WEIGHT: 2.0},
		"text": "Planks held together by an iron boss. It stops one blow at a time.",
	},
	&"clava":
	{
		"name": "Banded Club",
		"type": "One-handed club",
		"tab": Tab.WEAPONS,
		"slot": Slot.MAIN_HAND,
		"rarity": 1,
		"value": 45,
		"model": "res://art/weapons/clava.glb",
		"moveset": FighterMoves.Moveset.CLUB,
		"stats": {Stat.POWER: 1.1, Stat.REACH: -0.1, Stat.SPEED: 0.9, Stat.WEIGHT: 4.0},
		"text": "Hard oak with an iron band. Crude, cheap and honest.",
	},
	&"lanca":
	{
		"name": "Iron-tipped Spear",
		"type": "Spear",
		"tab": Tab.WEAPONS,
		"slot": Slot.MAIN_HAND,
		"rarity": 3,
		"value": 120,
		"model": "res://art/weapons/lanca.glb",
		"moveset": FighterMoves.Moveset.THRUST,
		"stats": {Stat.POWER: 0.95, Stat.REACH: 0.6, Stat.SPEED: 0.95, Stat.WEIGHT: 4.0},
		"text": "A long ash shaft with a plain iron point. Keeps teeth and claws at bay.",
	},
	&"adaga":
	{
		"name": "Hunting Dagger",
		"type": "Dagger",
		"tab": Tab.WEAPONS,
		"slot": Slot.MAIN_HAND,
		"rarity": 2,
		"value": 60,
		"model": "res://art/weapons/adaga.glb",
		"moveset": FighterMoves.Moveset.STAB,
		"one_hand_only": true,
		"stats": {Stat.POWER: 0.7, Stat.REACH: -0.2, Stat.SPEED: 1.3, Stat.WEIGHT: 1.0},
		"text": "Short and quick. Weak against hide, but it never leaves you open for long.",
	},
	&"machado":
	{
		"name": "Woodsman's Axe",
		"type": "One-handed axe",
		"tab": Tab.WEAPONS,
		"slot": Slot.MAIN_HAND,
		"rarity": 3,
		"value": 130,
		"model": "res://art/weapons/machado.glb",
		"moveset": FighterMoves.Moveset.SMASH,
		"stats": {Stat.POWER: 1.3, Stat.REACH: 0.0, Stat.SPEED: 0.85, Stat.WEIGHT: 5.0},
		"text": "A bearded iron head on a hickory haft. Slower than a sword, and it bites deeper.",
	},
	&"maca":
	{
		"name": "Flanged Mace",
		"type": "One-handed mace",
		"tab": Tab.WEAPONS,
		"slot": Slot.MAIN_HAND,
		"rarity": 3,
		"value": 140,
		"model": "res://art/weapons/maca.glb",
		"moveset": FighterMoves.Moveset.SMASH,
		"stats": {Stat.POWER: 1.35, Stat.REACH: -0.05, Stat.SPEED: 0.8, Stat.WEIGHT: 6.0},
		"text": "Six iron flanges on a short haft. Heavy, slow, and it cracks what blades can't.",
	},
	&"espada_longa":
	{
		"name": "Knight's Longsword",
		"type": "Longsword",
		"tab": Tab.WEAPONS,
		"slot": Slot.MAIN_HAND,
		"rarity": 3,
		"value": 180,
		"model": "res://art/weapons/espada_longa.glb",
		"stats": {Stat.POWER: 1.2, Stat.REACH: 0.3, Stat.SPEED: 0.9, Stat.WEIGHT: 5.0},
		"text": "A long, straight blade with a cross guard. Reaches further than the shortsword.",
	},
	&"elmo_ferro":
	{
		"name": "Iron Kettle Helm",
		"type": "Helm",
		"tab": Tab.APPAREL,
		"slot": Slot.HEAD,
		"rarity": 3,
		"value": 150,
		"model": "res://art/apparel/elmo_ferro_male.glb",
		"stats": {Stat.DEFENSE: 16.0, Stat.WEIGHT: 5.0},
		"text": "A wide-brimmed iron helm. Rain and blows run off the brim.",
	},
	&"peitoral_ferro":
	{
		"name": "Iron Breastplate",
		"type": "Chest armor",
		"tab": Tab.APPAREL,
		"slot": Slot.BODY,
		"rarity": 3,
		"value": 240,
		"model": "res://art/apparel/peitoral_ferro_male.glb",
		"stats": {Stat.DEFENSE: 20.0, Stat.WEIGHT: 10.0},
		"text": "Hammered iron over a padded shirt. Heavy, and worth it.",
	},
	&"manoplas_ferro":
	{
		"name": "Iron Gauntlets",
		"type": "Gauntlets",
		"tab": Tab.APPAREL,
		"slot": Slot.HANDS,
		"rarity": 3,
		"value": 130,
		"model": "res://art/apparel/manoplas_ferro_male.glb",
		"stats": {Stat.DEFENSE: 14.0, Stat.WEIGHT: 3.0},
		"text": "Riveted plates over leather gloves.",
	},
	&"grevas_ferro":
	{
		"name": "Iron Greaves",
		"type": "Greaves",
		"tab": Tab.APPAREL,
		"slot": Slot.LEGS,
		"rarity": 3,
		"value": 150,
		"model": "res://art/apparel/grevas_ferro_male.glb",
		"stats": {Stat.DEFENSE: 16.0, Stat.WEIGHT: 5.0},
		"text": "Iron shin plates strapped over tall boots.",
	},
	&"capuz":
	{
		"name": "Ranger's Hood",
		"type": "Hood",
		"tab": Tab.APPAREL,
		"slot": Slot.HEAD,
		"rarity": 1,
		"value": 40,
		"model": "res://art/apparel/capuz_male.glb",
		"stats": {Stat.DEFENSE: 3.0, Stat.STAMINA: 10.0, Stat.WEIGHT: 1.0},
		"text": "Green wool that keeps the rain out of your eyes.",
	},
	&"gibao":
	{
		"name": "Padded Gambeson",
		"type": "Chest garment",
		"tab": Tab.APPAREL,
		"slot": Slot.BODY,
		"rarity": 1,
		"value": 110,
		"model": "res://art/apparel/gibao_male.glb",
		"cape": &"capa_viagem",
		"stats": {Stat.DEFENSE: 6.0, Stat.HEALTH: 20.0, Stat.WEIGHT: 6.0},
		"text": "Quilted linen under a heavy wool cloak, red as the village roofs.",
	},
	&"luvas_couro":
	{
		"name": "Leather Gloves",
		"type": "Gloves",
		"tab": Tab.APPAREL,
		"slot": Slot.HANDS,
		"rarity": 1,
		"value": 30,
		"model": "res://art/apparel/luvas_couro_male.glb",
		"stats": {Stat.DEFENSE: 3.0, Stat.STAMINA: 5.0, Stat.WEIGHT: 1.0},
		"text": "Supple gloves for a sure grip.",
	},
	&"botas_couro":
	{
		"name": "Leather Boots",
		"type": "Boots",
		"tab": Tab.APPAREL,
		"slot": Slot.LEGS,
		"rarity": 1,
		"value": 40,
		"model": "res://art/apparel/botas_couro_male.glb",
		"stats": {Stat.DEFENSE: 4.0, Stat.STAMINA: 10.0, Stat.WEIGHT: 2.0},
		"text": "Broken-in boots for long roads.",
	},
	&"sobretudo_couro":
	{
		"name": "Leather Long Coat",
		"type": "Overcoat",
		"tab": Tab.APPAREL,
		"slot": Slot.BODY,
		"rarity": 1,
		"value": 70,
		"model": "res://art/apparel/sobretudo_couro_male.glb",
		"stats": {Stat.DEFENSE: 6.0, Stat.HEALTH: 10.0, Stat.WEIGHT: 4.0},
		"text": "Thick brown leather down to the knees. It turns a claw like armor would.",
	},
	&"sobretudo_preto":
	{
		"name": "Nightwatch Overcoat",
		"type": "Overcoat",
		"tab": Tab.APPAREL,
		"slot": Slot.BODY,
		"rarity": 5,
		"value": 650,
		"model": "res://art/apparel/sobretudo_preto_male.glb",
		"stats": {Stat.DEFENSE: 36.0, Stat.HEALTH: 30.0, Stat.STAMINA: 20.0, Stat.WEIGHT: 3.0},
		"text":
		"Black leather lined with steel thread. It guards like plate and weighs like cloth.",
	},
	&"boar_tusk":
	{
		"name": "Boar Tusk",
		"type": "Material",
		"tab": Tab.MATERIALS,
		"rarity": 1,
		"value": 12,
		"model": "res://art/items/boar_tusk.glb",
		"text": "Left behind by the boars that roam near the village.",
	},
	&"slime_jelly":
	{
		"name": "Slime Jelly",
		"type": "Material",
		"tab": Tab.MATERIALS,
		"rarity": 2,
		"value": 16,
		"model": "res://art/items/slime_jelly.glb",
		"text": "It still wobbles in your hand. Field slimes leave a little when they fall.",
	},
	&"wolf_pelt":
	{
		"name": "Wolf Pelt",
		"type": "Material",
		"tab": Tab.MATERIALS,
		"rarity": 3,
		"value": 30,
		"model": "res://art/items/wolf_pelt.glb",
		"text": "Thick grey fur from the wolves of the woods.",
	},
	&"goblin_charm":
	{
		"name": "Goblin Charm",
		"type": "Material",
		"tab": Tab.MATERIALS,
		"rarity": 4,
		"value": 50,
		"model": "res://art/items/goblin_charm.glb",
		"text": "A fang and a green stone on a cord. Goblins wear it to war, far from the village.",
	},
	&"chain_iron":
	{
		"name": "Chain Iron",
		"type": "Material",
		"tab": Tab.MATERIALS,
		"rarity": 4,
		"value": 70,
		"model": "res://art/road/splinter.gltf",
		"text": "A splinter of the great chain, still warm. Linkmites love it.",
	},
	&"bread":
	{
		"name": "Country Bread",
		"type": "Food",
		"tab": Tab.CONSUMABLES,
		"rarity": 1,
		"value": 8,
		"restores": {Vitals.Pool.HEALTH: 40.0},
		"model": "res://art/items/bread.glb",
		"text": "A crusty loaf, still warm. Restores 40 health, more at higher levels.",
	},
	&"roast_meat":
	{
		"name": "Roast Meat",
		"type": "Food",
		"tab": Tab.CONSUMABLES,
		"rarity": 2,
		"value": 24,
		"restores": {Vitals.Pool.HEALTH: 100.0},
		"model": "res://art/items/roast_meat.glb",
		"text": "A thick cut from the inn's spit. Restores 100 health, more at higher levels.",
	},
	&"boar_meat":
	{
		"name": "Raw Boar Meat",
		"type": "Food",
		"tab": Tab.CONSUMABLES,
		"rarity": 1,
		"value": 10,
		"restores": {Vitals.Pool.HEALTH: 20.0},
		"model": "res://art/items/boar_meat.glb",
		"text":
		"A fresh cut from a boar. Better roasted. Restores 20 health, more at higher levels.",
	},
	&"roasted_boar_meat":
	{
		"name": "Roasted Boar Meat",
		"type": "Food",
		"tab": Tab.CONSUMABLES,
		"rarity": 2,
		"value": 30,
		"restores": {Vitals.Pool.HEALTH: 80.0},
		"model": "res://art/items/roasted_boar_meat.glb",
		"text":
		"Cooked where it fell, by your own fire. Restores 80 health, more at higher levels.",
	},
	&"bandage":
	{
		"name": "Linen Bandage",
		"type": "Medicine",
		"tab": Tab.CONSUMABLES,
		"rarity": 1,
		"value": 12,
		"restores": {Vitals.Pool.HEALTH: 25.0},
		"model": "res://art/items/bandage.glb",
		"text":
		"A clean roll of linen for scrapes and bites. Restores 25 health, more at higher levels.",
	},
	&"stew":
	{
		"name": "Hunter's Stew",
		"type": "Food",
		"tab": Tab.CONSUMABLES,
		"rarity": 2,
		"value": 20,
		"restores": {Vitals.Pool.HEALTH: 70.0},
		"model": "res://art/items/stew.glb",
		"text":
		"A wooden bowl of meat and roots from the inn. Restores 70 health, more at higher levels.",
	},
	&"stamina_potion":
	{
		"name": "Stamina Tonic",
		"type": "Potion",
		"tab": Tab.CONSUMABLES,
		"rarity": 2,
		"value": 28,
		"restores": {Vitals.Pool.STAMINA: 100.0},
		"model": "res://art/items/stamina_potion.glb",
		"text": "Green and fizzing. Restores 100 stamina at once, more at higher levels.",
	},
	&"health_potion":
	{
		"name": "Health Potion",
		"type": "Potion",
		"tab": Tab.CONSUMABLES,
		"rarity": 2,
		"value": 30,
		"restores": {Vitals.Pool.HEALTH: 120.0},
		"model": "res://art/items/health_potion.glb",
		"text": "Red and bitter. Restores 120 health, more at higher levels.",
	},
	&"mana_potion":
	{
		"name": "Mana Potion",
		"type": "Potion",
		"tab": Tab.CONSUMABLES,
		"rarity": 3,
		"value": 35,
		"restores": {Vitals.Pool.MANA: 60.0},
		"model": "res://art/items/mana_potion.glb",
		"text": "Cold and faintly glowing. Restores 60 mana, more at higher levels.",
	},
	&"mana_crystal":
	{
		"name": "Mana Crystal",
		"type": "Crystal",
		"tab": Tab.CONSUMABLES,
		"rarity": 4,
		"value": 70,
		"restores": {Vitals.Pool.MANA: 100.0},
		"model": "res://art/items/mana_crystal.glb",
		"text":
		"Crush it in your fist and the power flows back. Restores 100 mana, more at higher levels.",
	},
}
## As abas na ordem do trilho.
const TAB_NAMES: Dictionary[Tab, String] = {
	Tab.WEAPONS: "Weapons",
	Tab.APPAREL: "Apparel",
	Tab.MATERIALS: "Materials",
	Tab.CONSUMABLES: "Consumables",
}
## Os lugares do corpo, com o nome escrito no boneco da mochila.
const SLOT_NAMES: Dictionary[Slot, String] = {
	Slot.MAIN_HAND: "Right hand",
	Slot.OFF_HAND: "Left hand",
	Slot.HEAD: "Head",
	Slot.BODY: "Body",
	Slot.HANDS: "Hands",
	Slot.LEGS: "Legs",
	Slot.NECKLACE: "Necklace",
	Slot.RING: "Ring",
}
## The word for each number of stars, as Diablo 4 writes it beside the colour.
const RARITY_NAMES: Dictionary[int, String] = {
	1: "Common", 2: "Uncommon", 3: "Rare", 4: "Epic", 5: "Legendary"
}
## How each stat reads in the panel, in real values (shown_value): the damage of the weapon's
## first blow, the seconds until it lands and how far from the body it reaches.
const STAT_FORMATS: Dictionary[Stat, String] = {
	Stat.DEFENSE: "Defense  +%d",
	Stat.HEALTH: "Max Health  +%d",
	Stat.STAMINA: "Max Stamina  +%d",
	Stat.POWER: "Damage  %d",
	Stat.SPEED: "Strikes in  %.2f s",
	Stat.REACH: "Reach  %.1f m",
	Stat.WEIGHT: "Weight  %d",
}


## O cartão do item (nome, aba, estrelas, status...), também o da roupa sorteada; vazio se não
## existe.
static func info(item: StringName) -> Dictionary:
	return GearRoll.info_of(item)


## Onde o item se equipa (Slot.NONE para o que não se equipa, como os materiais).
static func slot_of(item: StringName) -> Slot:
	return info(item).get("slot", Slot.NONE)


## Quanto o item devolve de cada barra ao ser usado (vazio se não se usa).
static func restores_of(item: StringName) -> Dictionary:
	return info(item).get("restores", {})


## Os status da peça (vazio no que não se veste nem se empunha).
static func stats_of(item: StringName) -> Dictionary:
	return info(item).get("stats", {})


## Falso na arma curta demais para a segunda mão (a adaga: lâmina de um palmo, cabo de um punho).
static func allows_two_hands(item: StringName) -> bool:
	return not info(item).get("one_hand_only", false)


## What the weapon does with the cut button; a sword, or no weapon, cuts.
static func moveset_of(item: StringName) -> FighterMoves.Moveset:
	return info(item).get("moveset", FighterMoves.Moveset.CUT)


## One panel line from a shown value: "Defense  +30", "Damage  60".
static func stat_text(stat: Stat, value: float) -> String:
	return STAT_FORMATS[stat] % value


## As linhas de status da peça, na ordem de STAT_FORMATS; o dano é o de hero com ela.
static func stat_lines(item: StringName, hero: Node = null) -> PackedStringArray:
	var stats: Dictionary = stats_of(item)
	var lines: PackedStringArray = []

	for stat in STAT_FORMATS:
		if stats.has(stat):
			lines.append(stat_text(stat, ItemStats.shown_value_of(item, stat, hero)))

	return lines


## Preço de compra na loja.
static func buy_price(item: StringName) -> int:
	return info(item)["value"]


## Quanto a loja paga por um.
static func sell_price(item: StringName) -> int:
	return floori(buy_price(item) * SELL_SHARE)
