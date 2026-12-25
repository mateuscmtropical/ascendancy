extends GutTest
## The way out of the game (GameExit): the window's X and the menu's button both go through it, or
## the engine aborts while closing.

const MENU: PackedScene = preload("res://features/ui/settings_menu.tscn")


func test_the_window_waits_for_the_games_own_way_out() -> void:
	assert_false(get_tree().auto_accept_quit)


func test_the_menu_button_leaves_through_it() -> void:
	var menu: Node = MENU.instantiate()

	add_child_autofree(menu)

	assert_true(menu._quit_button.pressed.is_connected(GameExit.quit))
	assert_false(menu._quit_button.pressed.is_connected(get_tree().quit))


func test_only_a_real_window_is_cut_short() -> void:
	assert_eq(GameExit.is_cut_short(), DisplayServer.get_name() != "headless")
