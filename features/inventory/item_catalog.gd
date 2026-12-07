class_name ItemCatalog
## Os itens que existem no andar 1: o nome, a aba do inventário, a raridade (1 a 5 estrelas, a cor
## do cartão como no Genshin), o modelo que vira o ícone e o texto do painel.

enum Tab { WEAPONS, MATERIALS }
## Onde o item se equipa: a espada na mão principal, o escudo na outra (NONE: não se equipa).
enum Slot { NONE, MAIN_HAND, OFF_HAND }

const ITEMS: Dictionary[StringName, Dictionary] = {
	&"espada_curta":
	{
		"name": "Espada Curta Gasta",
		"type": "Espada de uma mão",
		"tab": Tab.WEAPONS,
		"slot": Slot.MAIN_HAND,
		"rarity": 2,
		"model": "res://art/weapons/espada_curta.glb",
		"text": "Lâmina de começo, com o fio gasto de tanto treino. Ainda corta.",
	},
	&"broquel":
	{
		"name": "Broquel de Tábuas",
		"type": "Escudo",
		"tab": Tab.WEAPONS,
		"slot": Slot.OFF_HAND,
		"rarity": 2,
		"model": "res://art/weapons/broquel.glb",
		"text": "Tábuas presas por uma bossa de ferro. Segura um golpe de cada vez.",
	},
	&"boar_tusk":
	{
		"name": "Presa de Javali",
		"type": "Material",
		"tab": Tab.MATERIALS,
		"rarity": 1,
		"model": "res://art/items/boar_tusk.glb",
		"text": "Deixada pelos javalis que rondam a vila.",
	},
	&"slime_jelly":
	{
		"name": "Geleia de Slime",
		"type": "Material",
		"tab": Tab.MATERIALS,
		"rarity": 2,
		"model": "res://art/items/slime_jelly.glb",
		"text": "Ainda treme na mão. Os slimes dos campos deixam um pouco ao morrer.",
	},
	&"wolf_pelt":
	{
		"name": "Pele de Lobo",
		"type": "Material",
		"tab": Tab.MATERIALS,
		"rarity": 3,
		"model": "res://art/items/wolf_pelt.glb",
		"text": "Pelo cinza e grosso dos lobos da mata.",
	},
	&"goblin_charm":
	{
		"name": "Amuleto Goblin",
		"type": "Material",
		"tab": Tab.MATERIALS,
		"rarity": 4,
		"model": "res://art/items/goblin_charm.glb",
		"text": "Presa e pedra verde num cordão. Os goblins, longe da vila, o levam para a guerra.",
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
const TAB_NAMES: Dictionary[Tab, String] = {Tab.WEAPONS: "Armas", Tab.MATERIALS: "Materiais"}


## Onde o item se equipa (Slot.NONE para o que não se equipa, como os materiais).
static func slot_of(item: StringName) -> Slot:
	return ITEMS.get(item, {}).get("slot", Slot.NONE)
