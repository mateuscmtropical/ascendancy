extends GutTest
## A subida de nível: o selo aparece sem pausar nem pegar o foco, soma vários níveis, e o quadro
## (tecla L) mostra o nível, os atributos e as moedas, apaga o selo e não pausa; L ou Esc fecham.
## Os pontos só são planejados (1 a 5, Shift tira) e só saem no Enter; Backspace e fechar devolvem
## (o dono, 15/12: a tecla gastava na hora, sem volta, e vários pontos iam todos num item só). No
## jogador de verdade, o nível novo paga as moedas no Inventory.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")


## Faz o papel do Soundscape: só guarda se a música do mundo está presa.
class FakeSoundscape:
	extends Node
	var held: bool = false

	func hold_music(is_held: bool) -> void:
		held = is_held


var _combat: PlayerCombat
var _vitals: Vitals
var _notice: LevelUpNotice


func before_each() -> void:
	_combat = PlayerCombat.new()
	_vitals = Vitals.new()
	_vitals.max_by_pool = PlayerCombat.MAX_BY_POOL.duplicate()
	_combat.vitals = _vitals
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
	assert_eq(lines[1], "Coins  +40")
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
	assert_eq(_notice.gained_lines()[1], "Coins  +60")


func test_the_world_music_is_held_while_the_panel_is_open() -> void:
	var world: FakeSoundscape = _add_world_music()

	_level_up()

	assert_false(world.held, "o selo sozinho não para a música")

	_notice.set_open(true)

	assert_true(world.held, "o quadro abre e a música do mundo para")

	_notice.set_open(false)

	assert_false(world.held, "fechou e a música volta")


func test_the_world_music_comes_back_when_the_fanfare_ends() -> void:
	var world: FakeSoundscape = _add_world_music()

	_level_up()
	_notice.set_open(true)
	_notice._fanfare.finished.emit()

	assert_true(_notice.is_open())
	assert_false(world.held, "a fanfarra acabou; o quadro aberto não deixa o mundo mudo")


func test_the_badge_sits_top_left_and_scales_with_the_screen_height() -> void:
	var full: Rect2 = LevelUpNotice.badge_rect_for(Vector2(1920.0, 1080.0))
	var half: Rect2 = LevelUpNotice.badge_rect_for(Vector2(960.0, 540.0))

	assert_eq(full, LevelUpNotice.BADGE_RECT)
	assert_eq(half.size, full.size * 0.5)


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
	assert_eq(combat.vitals.maximum(Vitals.Pool.HEALTH), 220.0, "the level alone is worth health")

	combat.spend_point(HeroAttributes.Stat.HEALTH)

	assert_eq(combat.vitals.maximum(Vitals.Pool.HEALTH), 236.0)


func test_a_level_up_shows_a_banner_with_the_new_level_that_goes_by_itself() -> void:
	var shown_for: float = (
		LevelUpBanner.IN_SECONDS + LevelUpBanner.HOLD_SECONDS + LevelUpBanner.OUT_SECONDS
	)

	assert_false(_notice.is_banner_shown())

	_level_up()

	assert_true(_notice.is_banner_shown())
	assert_eq(_notice.banner_text(), "Level 2")

	await wait_seconds(shown_for + 0.2)

	assert_false(_notice.is_banner_shown(), "gone without a key")
	assert_true(_notice.is_badge_shown(), "the badge still waits for the look")


func test_in_the_real_player_a_level_lights_a_glow_on_the_hero_that_frees_itself() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var combat: PlayerCombat

	add_child_autofree(player)
	await wait_physics_frames(2)
	combat = player.get_node("PlayerCombat")
	combat.earn_xp(PlayerCombat.XP_PER_LEVEL)

	assert_eq(_glows_on(player), 1)

	await wait_seconds(LevelUpGlow.SECONDS + 0.2)

	assert_eq(_glows_on(player), 0)


func test_the_panel_shows_the_xp_still_needed_for_the_next_level() -> void:
	_level_up()
	_combat.xp = 30.0
	_notice.set_open(true)

	assert_string_contains(_notice.next_level_text(), "30 / 200 XP")

	_notice.set_open(false)
	_combat.set_level(450)
	_combat.earn_xp(45000.0)
	_notice.set_open(true)

	assert_eq(_notice.next_level_text(), "Max level")


func test_the_panel_says_the_level_once_and_counts_several_at_once() -> void:
	_level_up()

	assert_eq(_notice.climb_text(), "", "one level: the big line says it all")

	_level_up()

	assert_eq(_notice.climb_text(), "2 levels at once")


func test_with_the_panel_open_a_key_plans_the_point_and_enter_spends_it() -> void:
	_level_up()
	_notice.set_open(true)

	assert_string_contains(_notice.footer_text(), "1 to spend:")

	_press_key(KEY_3)

	assert_eq(_combat.unspent_points, 1, "only planned")
	assert_eq(_vitals.maximum(Vitals.Pool.STAMINA), 100.0, "nothing grows before Enter")
	assert_string_contains(_notice.footer_text(), "0 to spend:")

	_press_key(KEY_ENTER)

	assert_eq(_combat.unspent_points, 0)
	assert_eq(_vitals.maximum(Vitals.Pool.STAMINA), 102.0)
	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 200.0, "only the chosen pool grows")
	assert_false(_notice.footer_text().contains("to spend"))

	_press_key(KEY_1)
	_press_key(KEY_ENTER)

	assert_eq(_vitals.maximum(Vitals.Pool.HEALTH), 200.0, "no point left, nothing grows")


func test_a_point_not_spent_keeps_the_badge_after_closing() -> void:
	_level_up()
	_notice.set_open(true)
	_notice.set_open(false)

	assert_true(_notice.is_badge_shown())

	_notice.set_open(true)
	_press_key(KEY_2)
	_press_key(KEY_ENTER)
	_notice.set_open(false)

	assert_false(_notice.is_badge_shown())


func _press_key(key: Key, with_shift: bool = false) -> void:
	var press: InputEventKey = InputEventKey.new()

	press.physical_keycode = key
	press.shift_pressed = with_shift
	press.pressed = true
	_notice._input(press)


func _glows_on(player: Node) -> int:
	# The one kept for its shaders (LevelUpGlow.warm) lights nothing.
	return (
		player
		. get_children()
		. filter(func(child: Node) -> bool: return child is LevelUpGlow and not child._is_spare)
		. size()
	)


func _add_world_music() -> FakeSoundscape:
	var world: FakeSoundscape = FakeSoundscape.new()

	world.add_to_group(Soundscape.GROUP)
	add_child_autofree(world)

	return world


func _level_up() -> void:
	_combat.unspent_points += PlayerCombat.POINTS_PER_LEVEL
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
