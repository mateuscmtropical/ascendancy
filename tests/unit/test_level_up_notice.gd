extends GutTest
## A subida de nível: o selo aparece sem pausar nem pegar o foco, soma vários níveis, e o quadro
## (tecla L) lista o nível, os máximos de antes e de agora e as moedas, apaga o selo e não pausa;
## L ou Esc fecham. No jogador de verdade, o nível novo paga as moedas no Inventory.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")

var _combat: PlayerCombat
var _vitals: Vitals
var _notice: LevelUpNotice


func before_each() -> void:
	_combat = PlayerCombat.new()
	_vitals = Vitals.new()
	_vitals.max_by_pool = PlayerCombat.MAX_BY_POOL.duplicate()
	add_child_autofree(_vitals)
	_notice = LevelUpNotice.new()
	_notice.combat = _combat
	_notice.vitals = _vitals
	add_child_autofree(_notice)


func after_each() -> void:
	_combat.free()
	get_tree().paused = false


func test_a_level_up_shows_the_badge_without_pausing_or_taking_focus() -> void:
	assert_false(_notice.is_badge_shown())

	_level_up()

	assert_true(_notice.is_badge_shown())
	assert_false(get_tree().paused, "a luta continua")
	assert_null(get_viewport().gui_get_focus_owner(), "o selo não rouba o foco")
	assert_false(_notice.is_open())


func test_several_levels_add_up_in_one_badge() -> void:
	_level_up()
	_level_up()

	assert_eq(_notice.pending_levels, 2)


func test_opening_lists_the_gains_and_clears_the_badge() -> void:
	var lines: Array[String]

	_level_up()
	lines = _notice.gained_lines()
	_notice.set_open(true)

	assert_eq(lines[0], "Level  1  →  2")
	assert_eq(lines[1], "Max Health  200  →  220")
	assert_eq(lines[4], "Coins  +40")
	assert_false(_notice.is_badge_shown(), "abrir apaga o selo")
	assert_false(get_tree().paused, "o quadro não pausa")


func test_the_key_opens_and_closes_and_esc_closes() -> void:
	_level_up()
	_press(LevelUpNotice.TOGGLE_ACTION)

	assert_true(_notice.is_open())

	_press(LevelUpNotice.TOGGLE_ACTION)

	assert_false(_notice.is_open())

	_press(LevelUpNotice.TOGGLE_ACTION)
	_press(LevelUpNotice.CLOSE_ACTION)

	assert_false(_notice.is_open(), "o Esc fecha")


func test_the_next_look_counts_only_what_came_after() -> void:
	_level_up()
	_notice.set_open(true)
	_notice.set_open(false)
	_level_up()

	assert_eq(_notice.gained_lines()[0], "Level  2  →  3")
	assert_eq(_notice.gained_lines()[4], "Coins  +60")


func test_in_the_real_player_a_level_pays_coins_and_lights_the_badge() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var inventory: Inventory
	var notice: LevelUpNotice
	var combat: PlayerCombat

	add_child_autofree(player)
	await wait_physics_frames(2)
	inventory = player.get_node("Inventory")
	notice = player.get_node("LevelUpNotice")
	combat = player.get_node("PlayerCombat")
	combat.earn_xp(PlayerCombat.XP_PER_LEVEL)

	assert_eq(inventory.coins, inventory.starting_coins + 40)
	assert_true(notice.is_badge_shown())
	assert_eq(notice.gained_lines()[1], "Max Health  200  →  220")


func _level_up() -> void:
	_vitals.scale_maximums(PlayerCombat.LEVEL_GROWTH)
	_combat.level += 1
	_combat.leveled_up.emit(_combat.level)


func _press(action: StringName) -> void:
	var press: InputEventAction = InputEventAction.new()

	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	Input.flush_buffered_events()
