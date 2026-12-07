class_name ItemCatalog
## Os itens que existem no andar 1: o nome, a aba do inventário, a raridade (1 a 5 estrelas, a cor
## do cartão como no Genshin), o modelo que vira o ícone, o texto do painel e o valor em moedas
## (o preço na loja; a loja paga SELL_SHARE dele na venda, como o NPC do Ragnarok). Os consumíveis
## dizem quanto devolvem de cada barra. Textos em inglês: o jogo sai primeiro em inglês.
## Porquês dos números em docs/review/economia_referencias.md.

enum Tab { WEAPONS, MATERIALS, CONSUMABLES }
## Onde o item se equipa: a espada na mão principal, o escudo na outra (NONE: não se equipa).
enum Slot { NONE, MAIN_HAND, OFF_HAND }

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
		"text": "A long ash shaft with a plain iron point. Keeps teeth and claws at bay.",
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
	&"bread":
	{
		"name": "Country Bread",
		"type": "Food",
		"tab": Tab.CONSUMABLES,
		"rarity": 1,
		"value": 8,
		"restores": {Vitals.Pool.HEALTH: 40.0},
		"model": "res://art/items/bread.glb",
		"text": "A crusty loaf, still warm. Restores 40 health.",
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
		"text": "A thick cut from the inn's spit. Restores 100 health.",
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
		"text": "Red and bitter. Restores 120 health.",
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
		"text": "Cold and faintly glowing. Restores 60 mana.",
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
		"text": "Crush it in your fist and the power flows back. Restores 100 mana.",
	},
}
const LOOT_BY_SPECIES: Dictionary[Creature.Species, StringName] = {
	Creature.Species.BOAR: &"boar_tusk",
	Creature.Species.SLIME: &"slime_jelly",
	Creature.Species.SLIME_BRUTE: &"slime_jelly",
	Creature.Species.WOLF: &"wolf_pelt",
	Creature.Species.GOBLIN_RAGGED: &"goblin_charm",
	Creature.Species.GOBLIN: &"goblin_charm",
	Creature.Species.BANDIT: &"espada_curta",
}
const TAB_NAMES: Dictionary[Tab, String] = {
	Tab.WEAPONS: "Weapons",
	Tab.MATERIALS: "Materials",
	Tab.CONSUMABLES: "Consumables",
}


## Onde o item se equipa (Slot.NONE para o que não se equipa, como os materiais).
static func slot_of(item: StringName) -> Slot:
	return ITEMS.get(item, {}).get("slot", Slot.NONE)


## Quanto o item devolve de cada barra ao ser usado (vazio se não se usa).
static func restores_of(item: StringName) -> Dictionary:
	return ITEMS.get(item, {}).get("restores", {})


## Preço de compra na loja.
static func buy_price(item: StringName) -> int:
	return ITEMS[item]["value"]


## Quanto a loja paga por um.
static func sell_price(item: StringName) -> int:
	return floori(buy_price(item) * SELL_SHARE)
