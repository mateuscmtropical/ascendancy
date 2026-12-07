extends "res://tests/shots/inventory_shots.gd"
## A economia no palco leve do inventário: a loja, o selo e o quadro da subida de nível, o aviso
## do que os bichos deixam e a aba de consumíveis.
## Argumentos (depois de --): --shot-out=<png>
## [--view=shop|shop_sell|badge|level_up|loot|badge_loot|consumables] [--shop=0..4]
## (ShopCatalog.Shop) [--shot-delay=s]

const CONSUMABLES: Array[StringName] = [
	&"bread", &"roast_meat", &"health_potion", &"mana_potion", &"mana_crystal"
]

var _views: Dictionary[String, Callable] = {
	"shop": _show_shop.bind(ShopScreen.Mode.BUY),
	"shop_sell": _show_shop.bind(ShopScreen.Mode.SELL),
	"badge": _level_up.bind(false),
	"level_up": _level_up.bind(true),
	"loot": _pick_up_loot,
	"badge_loot": _badge_and_loot,
	"consumables": _show_consumables,
}


func _show_view() -> void:
	var view: Callable = _views.get(_arguments.get("--view", "shop"), _show_shop)

	view.call()


func _show_shop(mode: ShopScreen.Mode = ShopScreen.Mode.BUY) -> void:
	var screen: ShopScreen = ShopScreen.new()
	var inventory: Inventory = _player.get_node("Inventory")
	var shop: ShopCatalog.Shop = _arguments.get("--shop", "0").to_int() as ShopCatalog.Shop

	inventory.add_item(&"wolf_pelt", 3)
	inventory.add_item(&"boar_tusk", 5)
	inventory.add_item(&"slime_jelly", 2)
	inventory.add_coins(70)
	add_child(screen)
	screen.open_shop(shop)
	screen.show_mode(mode)


func _level_up(should_open: bool) -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var notice: LevelUpNotice = _player.get_node("LevelUpNotice")

	combat.earn_xp(PlayerCombat.XP_PER_LEVEL)
	notice.set_open(should_open)


func _pick_up_loot() -> void:
	var inventory: Inventory = _player.get_node("Inventory")

	inventory.pick_up(&"boar_tusk", 1)
	inventory.pick_up(&"wolf_pelt", 1)
	inventory.pick_up(&"goblin_charm", 1)


## O selo de nível e o aviso de coleta ao mesmo tempo (não podem se cobrir).
func _badge_and_loot() -> void:
	_level_up(false)
	_pick_up_loot()


func _show_consumables() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var screen: InventoryScreen = _player.get_node("InventoryScreen")

	for item in CONSUMABLES:
		inventory.add_item(item, 2)

	screen.set_open(true)
	screen.show_tab(ItemCatalog.Tab.CONSUMABLES)
