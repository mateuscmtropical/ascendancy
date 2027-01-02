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
			var piece := GearRoll.canonical(item)
			bag._counts[piece] = bag.count_of(piece) + items[item]

	for item: String in HeroLedger.pick(kept, "new", []):
		var piece := GearRoll.canonical(item)
		if bag.count_of(piece) > 0:
			bag.marks.mark_new(piece)

	for item: String in HeroLedger.pick(kept, "locked", []):
		var piece := GearRoll.canonical(item)
		if bag.count_of(piece) > 0 and not bag.marks.is_locked(piece):
			bag.marks.toggle_lock(piece)

	# equip apaga a marca de novo: quem ele veste já foi visto.
	for slot: String in worn:
		if not ItemCatalog.Slot.has(slot) or not worn[slot] is String:
			continue
		var piece := GearRoll.canonical(worn[slot])
		if bag.can_equip(piece) and WornGear.fits(piece, ItemCatalog.Slot[slot]):
			bag.equip(piece, ItemCatalog.Slot[slot])

	bag.changed.emit()
	bag.equipment_changed.emit()
	bag.coins_changed.emit(bag.coins)
