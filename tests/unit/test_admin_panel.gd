extends GutTest
## O menu de admin (o dono, 15/12: mudar os status à vontade para testar): a tecla do canto
## (como o console do Skyrim) abre e fecha, e cada linha sobe e desce o que mostra.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _player: PlayerController
var _panel: AdminPanel
var _combat: PlayerCombat
var _vitals: Vitals


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_panel = _player.get_node("AdminPanel")
	_combat = _player.get_node("PlayerCombat")
	_vitals = _player.get_node("Vitals")


func after_each() -> void:
	_panel.set_open(false)


func test_each_key_opens_and_closes_it_with_the_mouse_free() -> void:
	for key: Key in [KEY_QUOTELEFT, KEY_F1]:
		_press(key)

		assert_true(_panel.is_open())
		assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE)

		_press(key)

		assert_false(_panel.is_open())


## Dono, 20/12: "Cade o modo admin/gm que eu pedi?": a tecla do canto não se acha sozinha.
func test_the_esc_menu_opens_it_and_leaves_the_mouse_free() -> void:
	var menu: SettingsMenu = load("res://features/ui/settings_menu.tscn").instantiate()

	add_child_autofree(menu)
	menu.visibility_changed.connect(
		func() -> void:
			if not menu.visible:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)

	for was_open: bool in [false, true]:
		menu.show()
		_panel.set_open(was_open)
		menu.get_node("%AdminButton").pressed.emit()

		assert_false(menu.visible)
		assert_true(_panel.is_open())
		assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE)


func test_esc_closes_the_panel() -> void:
	var esc: InputEventAction = InputEventAction.new()

	esc.action = LevelUpNotice.CLOSE_ACTION
	esc.pressed = true
	_panel.set_open(true)
	_panel._input(esc)

	assert_false(_panel.is_open())


func test_raising_an_attribute_drops_a_plan_that_would_pass_the_top() -> void:
	var notice: LevelUpNotice = _player.get_node("LevelUpNotice")

	_panel.step("Points", 2)
	notice.point_rows().add(HeroAttributes.Stat.STRENGTH)
	_panel.step("Strength", HeroAttributes.MAX_LEVEL)

	assert_eq(notice.point_rows().planned_total(), 0)


func test_a_bar_attribute_moves_its_maximum_both_ways() -> void:
	_panel.step("Health", 2)

	assert_eq(_combat.attributes.level_of(HeroAttributes.Stat.HEALTH), 12)
	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 232.0)

	_panel.step("Health", -2)

	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 200.0, "back where it began")


func test_attributes_stay_between_one_and_the_top() -> void:
	_panel.step("Strength", 999)

	assert_eq(_panel.value_of("Strength"), HeroAttributes.MAX_LEVEL)

	_panel.step("Intelligence", -999)

	assert_eq(_panel.value_of("Intelligence"), 1)


func test_intelligence_from_the_panel_opens_the_explosion() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")

	_panel.step("Intelligence", AdminPanel.SHIFT_STEP)

	assert_true(wheel.knows(_player.get_node("ExplosionSpell")))


func test_a_level_up_comes_as_in_play_and_down_only_lowers_the_number() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var coins: int = inventory.coins

	_panel.step("Level", 2)

	assert_eq(_combat.level, 3)
	assert_eq(_combat.unspent_points, 2, "a point per level")
	assert_gt(inventory.coins, coins, "the level pays its coins")

	_panel.step("Level", -5)

	assert_eq(_combat.level, 1)


func test_a_lower_level_stays_after_the_next_kill() -> void:
	_panel.step("Level", 39)
	_combat.earn_xp(3000.0)
	_panel.step("Level", -35)
	_combat.earn_xp(1.0)

	assert_eq(_combat.level, 5)


func test_points_and_coins_never_go_below_zero() -> void:
	_panel.step("Points", 3)

	assert_eq(_combat.unspent_points, 3)

	_panel.step("Points", -10)
	_panel.step("Coins", -9999)

	assert_eq(_combat.unspent_points, 0)
	assert_eq(_panel.value_of("Coins"), 0)


func test_closing_the_level_panel_leaves_the_mouse_free_for_the_open_admin() -> void:
	var notice: LevelUpNotice = _player.get_node("LevelUpNotice")

	_panel.set_open(true)
	notice.set_open(true)
	notice.set_open(false)

	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE)


func test_taking_points_drops_a_plan_they_no_longer_pay() -> void:
	var notice: LevelUpNotice = _player.get_node("LevelUpNotice")

	_panel.step("Points", 2)
	notice.set_open(true)
	notice.point_rows().add(HeroAttributes.Stat.STRENGTH)
	notice.point_rows().add(HeroAttributes.Stat.STRENGTH)
	_panel.step("Points", -1)

	assert_eq(notice.point_rows().points_left(), 1, "plan dropped, the point left is free")
	notice.set_open(false)


## Como o tgm do console de Skyrim: ligado, o herói não apanha e mana e vigor não gastam.
func test_god_mode_takes_no_damage_and_spends_nothing() -> void:
	_vitals.spend(Vitals.Pool.MANA, 90.0)
	_panel.set_god_mode(true)
	_vitals.take_damage(150.0)

	assert_true(_vitals.spend(Vitals.Pool.MANA, 60.0))
	assert_eq(_vitals.value(Vitals.Pool.HEALTH), _vitals.maximum(Vitals.Pool.HEALTH))
	assert_eq(_vitals.value(Vitals.Pool.MANA), _vitals.maximum(Vitals.Pool.MANA))

	_panel.set_god_mode(false)
	_vitals.take_damage(150.0)

	assert_lt(_vitals.value(Vitals.Pool.HEALTH), _vitals.maximum(Vitals.Pool.HEALTH), "desligado")


## Dono, 19/12: "um modo admin/gm pra eu poder liberar tudo".
func test_unlock_all_gives_every_spell_item_and_the_whole_map() -> void:
	var wheel: SpellWheel = _player.get_node("SpellWheel")
	var bag: Inventory = _player.get_node("Inventory")
	var map: WorldMapScreen = _player.get_node("WorldMapScreen")

	_panel.unlock_all()
	_panel.unlock_all()

	for item: StringName in (
		ItemCatalog.ITEMS.keys() + GatheredItems.ITEMS.keys() + Jewels.ITEMS.keys()
	):
		assert_gt(bag.count_of(item), 0, item)

	assert_eq(bag.count_of(&"bread"), AdminPanel.CONSUMABLE_PILE, "a second click adds nothing")
	assert_eq(map.explored.share_at(Vector2(-4000.0, 4000.0)), 1.0)
	assert_eq(_combat.level, 1)
	assert_true(wheel.spells.all(wheel.can_use), "every spell, at level 1")


## Dono, 20/12: "dar pra segurar os botões + - pra ele ir subindo sozinho".
func test_a_held_button_goes_on_by_itself_until_released() -> void:
	var plus: Button = _button_of("Strength", "+")
	var stopped_at: int

	_panel.set_open(true)
	plus.button_down.emit()

	assert_eq(_panel.value_of("Strength"), 11, "a click is one step")

	await wait_seconds(AdminPanel.HOLD_DELAY_SECONDS + AdminPanel.HOLD_EVERY_SECONDS * 5.0)
	plus.button_up.emit()
	stopped_at = _panel.value_of("Strength")

	assert_gt(stopped_at, 12)

	await wait_seconds(AdminPanel.HOLD_DELAY_SECONDS)

	assert_eq(_panel.value_of("Strength"), stopped_at)


func test_a_number_can_be_typed_only_digits_up_to_each_rows_limit() -> void:
	_panel.set_open(true)

	for row: String in ["Level", "Health"]:
		var top: int = 451 if row == "Level" else 100

		for typed: Array in [
			["4a2", 42], ["250", mini(top, 250)], ["999", top], ["-7", 7], ["", 7], ["0", 1]
		]:
			_type(row, typed[0])
			assert_eq(_panel.value_of(row), typed[1], "%s: %s" % [row, typed[0]])

	_type("Coins", "1234")

	assert_eq(_panel.value_of("Coins"), 1234)


func test_esc_while_typing_gives_the_number_back_and_keeps_the_panel_open() -> void:
	var field: NumberField = _panel._values["Mana"]
	var esc: InputEventAction = InputEventAction.new()

	esc.action = LevelUpNotice.CLOSE_ACTION
	esc.pressed = true
	_panel.set_open(true)
	field.grab_focus()
	field.text = "55"
	field._input(esc)

	assert_false(field.has_focus())
	assert_eq(field.text, "10")
	assert_eq(_panel.value_of("Mana"), 10)
	assert_true(_panel.is_open())


func test_a_hundred_levels_at_once_light_a_single_glow() -> void:
	await wait_physics_frames(2)
	_panel.step("Level", 99)

	assert_eq(_combat.level, 100)
	assert_almost_eq(_panel._panel._bars["Level"].value, 100.0 / 451.0, 0.0001)
	assert_eq(
		(
			_player
			. get_children()
			. filter(func(child: Node) -> bool: return child is LevelUpGlow and not child._is_spare)
			. size()
		),
		1
	)


func _type(row: String, text: String) -> void:
	var field: NumberField = _panel._values[row]

	field.grab_focus()
	field.text = text
	field.text_changed.emit(text)
	field.text_submitted.emit(field.text)


func _button_of(row: String, text: String) -> Button:
	var buttons: Array = _panel._values[row].get_parent().get_children()

	return buttons.filter(func(c: Node) -> bool: return c is Button and c.text == text)[0]


func _press(key: Key) -> void:
	var press: InputEventKey = InputEventKey.new()

	press.physical_keycode = key
	press.pressed = true
	_panel._input(press)
