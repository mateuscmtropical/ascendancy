extends RefCounted
## Categorias, unidades e rótulos comuns aos itens da mochila.

enum Tab { WEAPONS, MATERIALS, CONSUMABLES, APPAREL }
## Onde o item se equipa: a espada na mão principal, o escudo na outra e uma peça de roupa em
## cada lugar do corpo (NONE: não se equipa).
enum Slot { NONE, MAIN_HAND, OFF_HAND, HEAD, BODY, HANDS, LEGS, NECKLACE, RING }
## Status de uma peça. Roupa: defesa, vida e estamina a mais e peso. Arma: força do corte (1 =
## espada curta), alcance a mais em metros, velocidade do golpe (1 = a dos clipes) e peso.
enum Stat {
	DEFENSE, HEALTH, STAMINA, WEIGHT, POWER, REACH, SPEED, MANA, INTELLIGENCE, POISE, RECOVERY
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
	Stat.MANA: "Max Mana  +%d",
	Stat.INTELLIGENCE: "Intelligence  +%d",
	Stat.POISE: "Stagger threshold  +%d",
	Stat.RECOVERY: "Stamina regen  +%d%%",
	Stat.WEIGHT: "Weight  %d",
}
