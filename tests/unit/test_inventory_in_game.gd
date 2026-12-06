extends GutTest
## No jogo de verdade (a cena do jogador e o menu de opções): a tecla do inventário abre, e o Esc
## fecha o inventário sem abrir as opções por baixo.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SETTINGS_SCENE: PackedScene = preload("res://features/ui/settings_menu.tscn")

var _player: PlayerController
var _menu: CanvasLayer
var _screen: InventoryScreen


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	_menu = SETTINGS_SCENE.instantiate()
	add_child_autofree(_player)
	add_child_autofree(_menu)
	_screen = _player.get_node("InventoryScreen")
	_menu.visible = false
	await wait_seconds(0.2)


func after_each() -> void:
	_screen.set_open(false)
	get_tree().paused = false


func test_the_inventory_key_opens_it_and_esc_closes_it_without_the_options() -> void:
	_tap_key_of(InventoryScreen.TOGGLE_ACTION)

	assert_true(_screen.visible, "a tecla do inventário abre")

	_tap_key_of(InventoryScreen.CLOSE_ACTION)

	assert_false(_screen.visible, "o Esc fecha")
	assert_false(_menu.visible, "e não abre o menu de opções")


func _tap_key_of(action: StringName) -> void:
	var key: InputEventKey = InputMap.action_get_events(action)[0].duplicate()

	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()
