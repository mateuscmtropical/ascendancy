extends GutTest
## O aviso de coleta: cada coisa que o bicho deixa vira uma faixa "Nome  xN" na tela, a mais nova
## embaixo, até MAX_ROWS; compra na loja (add_item) não avisa.

var _inventory: Inventory
var _toast: LootToast


func before_each() -> void:
	_inventory = Inventory.new()
	add_child_autofree(_inventory)
	_toast = LootToast.new()
	_toast.inventory = _inventory
	add_child_autofree(_toast)


func test_a_pickup_shows_its_name_and_count() -> void:
	_inventory.pick_up(&"boar_tusk", 1)
	_inventory.pick_up(&"wolf_pelt", 2)

	assert_eq(_toast.shown_lines(), ["Boar Tusk  x1", "Wolf Pelt  x2"])


func test_the_oldest_row_leaves_past_the_limit() -> void:
	for pickup in LootToast.MAX_ROWS + 2:
		_inventory.pick_up(&"slime_jelly", pickup + 1)

	assert_eq(_toast.shown_lines().size(), LootToast.MAX_ROWS)
	assert_eq(_toast.shown_lines()[-1], "Slime Jelly  x%d" % (LootToast.MAX_ROWS + 2))


func test_buying_is_not_announced_as_loot() -> void:
	_inventory.buy(&"bread", 8)

	assert_eq(_toast.shown_lines(), [])
