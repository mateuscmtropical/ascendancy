class_name KeptBag
extends RefCounted
## A bolsa do herói (Inventory) em palavras simples, para o disco (HeroLedger), e de volta: moedas,
## itens, o que está vestido em cada lugar e as marcas de novo e de trancado.


static func of(bag: Inventory) -> Dictionary:
	var items: Dictionary = {}
	var worn: Dictionary = {}

	for item in bag._counts:
		items[String(item)] = bag._counts[item]

	for slot: String in ItemCatalog.Slot:
		var item: StringName = bag.equipped_in(ItemCatalog.Slot[slot])
		if item != &"":
			worn[slot] = String(item)

	var ids: Array = items.keys()
	return {
		"coins": bag.coins,
		"items": items,
		"worn": worn,
		"new": ids.filter(bag.marks.is_new),
		"locked": ids.filter(bag.marks.is_locked),
	}


## Troca tudo o que ele tem pelo que ficou guardado. Item que o jogo não conhece (mais) fica de
## fora.
static func bring_back(bag: Inventory, kept: Dictionary) -> void:
	var items: Dictionary = HeroLedger.pick(kept, "items", {})
	var worn: Dictionary = HeroLedger.pick(kept, "worn", {})

	bag._counts.clear()
	bag._worn = WornGear.new()
	bag.marks.clear()
	bag.coins = maxi(HeroLedger.pick(kept, "coins", 0), 0)

	for item: String in items:
		if items[item] is int and items[item] > 0 and not ItemCatalog.info(item).is_empty():
			bag._counts[StringName(item)] = items[item]

	for item: String in HeroLedger.pick(kept, "new", []):
		if bag.count_of(item) > 0:
			bag.marks.mark_new(item)

	for item: String in HeroLedger.pick(kept, "locked", []):
		if bag.count_of(item) > 0:
			bag.marks.toggle_lock(item)

	# equip apaga a marca de novo: quem ele veste já foi visto.
	for slot: String in worn:
		if ItemCatalog.Slot.has(slot) and bag.can_equip(worn[slot]):
			bag.equip(worn[slot], ItemCatalog.Slot[slot])

	bag.changed.emit()
	bag.equipment_changed.emit()
	bag.coins_changed.emit(bag.coins)
