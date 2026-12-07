class_name Inventory
extends Node
## O que o jogador carrega: quantos de cada item (ItemCatalog) e o que está equipado em cada mão.
## Os bichos mortos pelo jogador chamam add_item pelo grupo, como o XP. WeaponHands só mostra no
## corpo o que está equipado aqui; o jogador começa com a espada e o broquel equipados.

signal changed
signal equipment_changed

const GROUP: StringName = &"player_inventory"

@export var starting_items: Dictionary[StringName, int] = {&"espada_curta": 1, &"broquel": 1}

var _counts: Dictionary[StringName, int] = {}
var _equipped: Dictionary[ItemCatalog.Slot, StringName] = {}


func _ready() -> void:
	add_to_group(GROUP)
	_counts.merge(starting_items)

	for item in starting_items:
		equip(item)


func add_item(item: StringName, count: int) -> void:
	_counts[item] = _counts.get(item, 0) + count
	changed.emit()


func count_of(item: StringName) -> int:
	return _counts.get(item, 0)


## Equipa o item no lugar dele, trocando o que já estava lá. Não faz nada se não se equipa ou se
## o jogador não o tem.
func equip(item: StringName) -> void:
	if not can_equip(item):
		return

	_equipped[ItemCatalog.slot_of(item)] = item
	equipment_changed.emit()


func unequip(item: StringName) -> void:
	if not is_equipped(item):
		return

	_equipped.erase(ItemCatalog.slot_of(item))
	equipment_changed.emit()


## Equipa o item, ou o tira se já está equipado.
func toggle_equip(item: StringName) -> void:
	if is_equipped(item):
		unequip(item)
	else:
		equip(item)


func can_equip(item: StringName) -> bool:
	return ItemCatalog.slot_of(item) != ItemCatalog.Slot.NONE and count_of(item) > 0


func is_equipped(item: StringName) -> bool:
	return item != &"" and _equipped.get(ItemCatalog.slot_of(item), &"") == item


## O item equipado no lugar, ou vazio se não há nenhum.
func equipped_in(slot: ItemCatalog.Slot) -> StringName:
	return _equipped.get(slot, &"")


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
