class_name Inventory
extends Node
## O que o jogador carrega: quantos de cada item (ItemCatalog). Os bichos mortos pelo jogador
## chamam add_item pelo grupo, como o XP.

signal changed

const GROUP: StringName = &"player_inventory"

@export var starting_items: Dictionary[StringName, int] = {&"espada_curta": 1, &"broquel": 1}

var _counts: Dictionary[StringName, int] = {}


func _ready() -> void:
	add_to_group(GROUP)
	_counts.merge(starting_items)


func add_item(item: StringName, count: int) -> void:
	_counts[item] = _counts.get(item, 0) + count
	changed.emit()


func count_of(item: StringName) -> int:
	return _counts.get(item, 0)


## Os itens da aba pela qualidade, como o Genshin ordena: a raridade maior primeiro (ou a menor, com
## rarest_first falso); na mesma raridade vale a ordem do catálogo.
func items_in(tab: ItemCatalog.Tab, rarest_first: bool = true) -> Array[StringName]:
	var items: Array[StringName] = []
	var catalog_order: Dictionary[StringName, int] = {}

	for item in ItemCatalog.ITEMS:
		catalog_order[item] = catalog_order.size()

	for item in _counts:
		if ItemCatalog.ITEMS[item]["tab"] == tab:
			items.append(item)

	items.sort_custom(_comes_first.bind(rarest_first, catalog_order))

	return items


func _comes_first(
	first: StringName,
	second: StringName,
	rarest_first: bool,
	catalog_order: Dictionary[StringName, int],
) -> bool:
	var first_rarity: int = ItemCatalog.ITEMS[first]["rarity"]
	var second_rarity: int = ItemCatalog.ITEMS[second]["rarity"]

	if first_rarity == second_rarity:
		return catalog_order[first] < catalog_order[second]

	return first_rarity > second_rarity if rarest_first else first_rarity < second_rarity
