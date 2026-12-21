class_name WornGear
extends RefCounted
## What the hero wears and holds, an item per place (ItemCatalog.Slot). A weapon of the right hand
## also goes in the left one, as in Elden Ring; the same weapon is in both only with two copies.

var _item_by_slot: Dictionary[ItemCatalog.Slot, StringName] = {}


## Whether the item goes in that place: its own, or the left hand for any weapon.
static func fits(item: StringName, slot: ItemCatalog.Slot) -> bool:
	var own: ItemCatalog.Slot = ItemCatalog.slot_of(item)

	return slot == own or (slot == ItemCatalog.Slot.OFF_HAND and own == ItemCatalog.Slot.MAIN_HAND)


## With no copy left over (`owned` of them) the item changes places instead of being in both.
func put(item: StringName, slot: ItemCatalog.Slot, owned: int) -> void:
	if item_in(slot) != item and count_of(item) >= owned:
		_item_by_slot.erase(_item_by_slot.find_key(item))

	_item_by_slot[slot] = item


func clear(slot: ItemCatalog.Slot) -> void:
	_item_by_slot.erase(slot)


func item_in(slot: ItemCatalog.Slot) -> StringName:
	return _item_by_slot.get(slot, &"")


## How many copies are worn: the same sword in each hand is two.
func count_of(item: StringName) -> int:
	return _item_by_slot.values().count(item) if item != &"" else 0


func items() -> Array[StringName]:
	return _item_by_slot.values()
