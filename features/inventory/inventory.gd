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


## Os itens da aba, da raridade maior para a menor (como o Genshin ordena por qualidade).
func items_in(tab: ItemCatalog.Tab) -> Array[StringName]:
	var items: Array[StringName] = []

	for item in _counts:
		if ItemCatalog.ITEMS[item]["tab"] == tab:
			items.append(item)

	items.sort_custom(_is_rarer)

	return items


func _is_rarer(first: StringName, second: StringName) -> bool:
	return ItemCatalog.ITEMS[first]["rarity"] > ItemCatalog.ITEMS[second]["rarity"]
