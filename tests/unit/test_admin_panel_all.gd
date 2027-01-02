extends GutTest
## Os botões do admin que levam o herói inteiro ao máximo ou ao mínimo (o dono, 21/12): atributos,
## nível e moedas.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _panel: AdminPanel


func before_each() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()

	add_child_autofree(player)
	_panel = player.get_node("AdminPanel")


func test_max_and_min_set_level_attributes_and_coins_at_once() -> void:
	_panel.set_everything(true)
	_check_rows(451, 100, AdminPanel.TOP_BY_ROW[AdminPanel.COINS_ROW])
	_panel.set_everything(false)
	_check_rows(1, 1, 0)
	_panel.set_everything(true)
	_check_rows(451, 100, AdminPanel.TOP_BY_ROW[AdminPanel.COINS_ROW])


func test_the_button_leaves_no_level_up_to_show() -> void:
	var notice: LevelUpNotice = _panel.get_parent().get_node("LevelUpNotice")

	watch_signals(_panel.combat)
	_panel.set_everything(true)
	_panel.set_everything(false)

	assert_signal_not_emitted(_panel.combat, "leveled_up")
	assert_false(notice.is_banner_shown(), 'no "Level 451" left on the screen')
	assert_eq(notice.pending_levels, 0)
	assert_eq(notice.gained_lines(), ["Level  1  →  1", "Coins  +0"])


func _check_rows(level: int, attribute: int, coins: int) -> void:
	assert_eq(_panel.value_of(AdminPanel.LEVEL_ROW), level)
	for row: String in HeroAttributes.NAME_BY_STAT.values():
		assert_eq(_panel.value_of(row), attribute, row)

	assert_eq(_panel.value_of(AdminPanel.COINS_ROW), coins, "coins")
	assert_eq(_panel.value_of(AdminPanel.POINTS_ROW), 0, "no points left over")
