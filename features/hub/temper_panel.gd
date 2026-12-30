class_name TemperPanel
extends RefCounted
## A aba Temper da loja do ferreiro (ShopScreen): as armas da bolsa que ainda se reforçam e, no
## painel, a arma como ela vai ficar, comparada com a que se tem, com o preço em ferro da Corrente e
## moedas (Temper).


static func workable(inventory: Inventory) -> Array[StringName]:
	return inventory.items_in(ItemCatalog.Tab.WEAPONS).filter(
		func(item: StringName) -> bool: return Temper.next(item) != &""
	)


static func show_on(
	detail: InventoryDetail, item: StringName, inventory: Inventory, icons: ItemIcons
) -> void:
	var better: StringName = Temper.next(item)
	var cost: Vector2i = Temper.cost_of(item)
	var hero: Node = inventory.get_parent()

	detail.show_item(better, 1, icons.icon_for(better), hero)
	detail.show_compare(
		ItemStats.compare_lines(better, item, hero), ItemCatalog.info(item).get("name", "")
	)
	detail.set_amount_text(
		"Chain iron: %d of %d   Coins: %d" % [inventory.count_of(Temper.IRON), cost.x, cost.y]
	)
	detail.set_action(
		"Temper  ·  %d iron + %d coins" % [cost.x, cost.y], Temper.can_pay(inventory, item)
	)
