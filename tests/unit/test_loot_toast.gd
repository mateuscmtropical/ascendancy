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


## O primeiro ícone de cada coisa montado no quadro do estouro eram 50 a 84 ms.
func test_everything_creatures_trees_and_rocks_leave_has_its_icon_ready() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var left: Array[StringName] = []

	rng.seed = 7

	for draw in 40 * Creature.Species.size():
		left.append_array(CreatureLoot.drops_of(draw % Creature.Species.size(), rng, draw % 3 == 0))

	left = left.filter(func(item: StringName) -> bool: return GearRoll.kind_of(item) == item)
	left.append_array(WildsHarvest.ITEM_BY_SORT.values())
	_toast.prepare_icons()

	for item in left:
		assert_has(_toast._icons._textures, item)


func test_the_full_stack_never_covers_the_level_up_badge() -> void:
	var screens: Array[Vector2] = [
		Vector2(1920.0, 1080.0),
		Vector2(1280.0, 720.0),
		Vector2(1024.0, 768.0),
		Vector2(800.0, 600.0),
		Vector2(3440.0, 1440.0),
		Vector2(1600.0, 1200.0),
	]

	for screen in screens:
		var badge: Rect2 = LevelUpNotice.badge_rect_for(screen)
		var stack: Rect2 = LootToast.stack_rect_for(screen)

		assert_false(badge.intersects(stack), "%s: selo %s, pilha %s" % [screen, badge, stack])


func test_the_stack_is_held_to_the_bottom_right_corner_on_any_screen() -> void:
	var screens: Array[Vector2] = [
		Vector2(1920.0, 1080.0), Vector2(1024.0, 768.0), Vector2(3440.0, 1440.0)
	]

	for screen in screens:
		var stack: Rect2 = LootToast.stack_rect_for(screen)
		var margin: Vector2 = LootToast.CORNER_MARGIN * screen.y / LootToast.REFERENCE_HEIGHT

		assert_almost_eq(stack.end, screen - margin, Vector2.ONE * 0.01, str(screen))
		assert_gt(stack.position.x, screen.x * 0.5, "%s: off the middle of the fight" % screen)


func test_a_lone_row_sits_at_the_bottom_of_the_stack() -> void:
	_inventory.pick_up(&"boar_tusk", 1)
	await wait_physics_frames(2)

	var row: Control = _toast._stack.get_child(0)

	assert_almost_eq(row.position.y + row.size.y, _toast._stack.size.y, 0.5)


func test_a_long_line_widens_the_stack_to_the_left_never_off_the_screen() -> void:
	var screen: Vector2 = _toast.get_viewport().get_visible_rect().size
	var margin: Vector2 = LootToast.CORNER_MARGIN * screen.y / LootToast.REFERENCE_HEIGHT
	var shown: Rect2

	_inventory.pickup_refused.emit(&"espada_longa")
	await wait_physics_frames(2)
	shown = _toast._stack.get_global_rect()

	assert_gt(shown.size.x, LootToast.ROW_SIZE.x * screen.y / LootToast.REFERENCE_HEIGHT)
	assert_almost_eq(shown.end.x, screen.x - margin.x, 0.5, "right edge held to the corner")


func test_the_toast_shows_while_the_badge_is_up() -> void:
	var combat: PlayerCombat = PlayerCombat.new()
	var vitals: Vitals = Vitals.new()
	var notice: LevelUpNotice = LevelUpNotice.new()

	vitals.max_by_pool = PlayerCombat.MAX_BY_POOL.duplicate()
	add_child_autofree(vitals)
	notice.combat = combat
	notice.vitals = vitals
	add_child_autofree(notice)
	combat.leveled_up.emit(2)
	_inventory.pick_up(&"boar_tusk", 1)
	_inventory.pick_up(&"wolf_pelt", 1)

	assert_true(notice.is_badge_shown())
	assert_eq(_toast.shown_lines().size(), 2)
	assert_false(
		LootToast.stack_rect_for(_screen()).intersects(LevelUpNotice.badge_rect_for(_screen()))
	)
	combat.free()


func _screen() -> Vector2:
	return get_viewport().get_visible_rect().size


func test_the_oldest_row_leaves_past_the_limit() -> void:
	for pickup in LootToast.MAX_ROWS + 2:
		_inventory.pick_up(&"slime_jelly", pickup + 1)

	assert_eq(_toast.shown_lines().size(), LootToast.MAX_ROWS)
	assert_eq(_toast.shown_lines()[-1], "Slime Jelly  x%d" % (LootToast.MAX_ROWS + 2))


func test_buying_is_not_announced_as_loot() -> void:
	_inventory.buy(&"bread", 8)

	assert_eq(_toast.shown_lines(), [])


func test_a_row_leaves_the_screen_in_about_two_seconds() -> void:
	_inventory.pick_up(&"boar_tusk", 1)

	await wait_seconds(2.3)

	assert_eq(_toast.shown_lines(), [], "it no longer sits by the fight for 3+ s")
