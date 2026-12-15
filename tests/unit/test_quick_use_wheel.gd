extends GutTest

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## Duas fatias de uma roda de duas: o topo é a primeira, o lado de baixo a segunda.
const FIRST_POINT: Vector2 = Vector2(0.0, -RadialDial.AIM_REACH)
const SECOND_POINT: Vector2 = Vector2(0.0, RadialDial.AIM_REACH)

var _player: PlayerController
var _wheel: QuickUseWheel
var _inventory: Inventory
var _vitals: Vitals


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_wheel = _player.get_node("QuickUseWheel")
	_inventory = _player.get_node("Inventory")
	_vitals = _player.get_node("Vitals")


func test_the_key_is_r_and_free_of_the_other_actions() -> void:
	var key: InputEventKey = InputMap.action_get_events(QuickUseWheel.WHEEL_ACTION)[0]

	assert_eq(key.physical_keycode, KEY_R)

	for action in InputMap.get_actions():
		if action == QuickUseWheel.WHEEL_ACTION:
			continue

		for event in InputMap.action_get_events(action):
			var other: InputEventKey = event as InputEventKey

			assert_false(
				other != null and other.physical_keycode == KEY_R, "%s also uses R" % action
			)


func test_a_tap_on_the_key_never_opens_the_wheel() -> void:
	_wheel.press_key()
	_wheel.advance(QuickUseWheel.OPEN_HOLD_SECONDS / 2.0)
	_wheel.release_key()

	assert_false(_wheel.is_open)


func test_holding_the_key_opens_a_slice_per_consumable_the_player_has() -> void:
	_inventory.add_item(&"bread", 3)
	_inventory.add_item(&"bandage", 1)
	_open_wheel()

	assert_eq(_wheel.items.size(), 2)
	assert_true(_wheel.items.has(&"bread"))
	assert_true(_wheel.items.has(&"bandage"))
	assert_false(_wheel.items.has(&"espada_curta"), "weapons are not food")


func test_the_wheel_shows_at_most_eight_slices() -> void:
	for item in ItemCatalog.ITEMS:
		if ItemCatalog.info(item)["tab"] == ItemCatalog.Tab.CONSUMABLES:
			_inventory.add_item(item, 1)

	_open_wheel()

	assert_lte(_wheel.items.size(), QuickUseWheel.MAX_SLICES)


func test_releasing_the_key_on_a_lit_slice_uses_that_item() -> void:
	_inventory.add_item(&"bread", 3)
	_vitals.spend(Vitals.Pool.HEALTH, 60.0)
	watch_signals(_wheel)
	_open_wheel()
	_wheel.point(FIRST_POINT)

	assert_eq(_wheel.selected_index, 0)

	_wheel.release_key()

	assert_false(_wheel.is_open)
	assert_eq(_inventory.count_of(&"bread"), 2, "one bread eaten")
	assert_signal_emitted_with_parameters(_wheel, "item_used", [&"bread"])
	await wait_seconds(QuickUseWheel.USE_SECONDS + 0.1)
	assert_gt(_vitals.value(Vitals.Pool.HEALTH), 40.0, "the bread healed")


func test_the_item_shows_in_the_hand_and_motes_rise_while_it_is_used() -> void:
	_inventory.add_item(&"bread", 1)
	_open_wheel()
	_wheel.point(FIRST_POINT)
	_wheel.release_key()
	await wait_process_frames(2)

	assert_eq(_player.find_children("*", "Sprite3D", false, false).size(), 1, "bread in hand")
	assert_eq(_player.find_children("*", "GPUParticles3D", false, false).size(), 1, "motes")

	await wait_seconds(QuickUseWheel.USE_SECONDS + 0.1)

	assert_eq(_player.find_children("*", "Sprite3D", false, false).size(), 0, "put away")


func test_letting_go_with_nothing_lit_uses_nothing() -> void:
	_inventory.add_item(&"bread", 3)
	_open_wheel()
	_wheel.release_key()

	assert_false(_wheel.is_open)
	assert_eq(_inventory.count_of(&"bread"), 3)


func test_pointing_picks_the_slice_on_that_side() -> void:
	var lit_item: StringName

	_inventory.add_item(&"bread", 1)
	_inventory.add_item(&"bandage", 1)
	_open_wheel()
	_wheel.point(SECOND_POINT)
	# Usado o último, o item sai da roda: guardar qual era antes de soltar a tecla.
	lit_item = _wheel.items[1]

	assert_eq(_wheel.selected_index, 1, "down is the second of two")

	_wheel.release_key()

	assert_eq(_inventory.count_of(lit_item), 0, "the lit item was the one used")
	assert_eq(_wheel.items.size(), 1, "and it left the wheel")


func test_the_last_item_leaves_the_wheel_when_eaten() -> void:
	_inventory.add_item(&"bread", 1)
	_open_wheel()
	_wheel.point(FIRST_POINT)
	_wheel.use_selected()

	assert_true(_wheel.items.is_empty(), "the slice is gone with the last bread")
	assert_eq(_wheel.selected_index, -1)


func test_a_bag_without_consumables_opens_an_empty_wheel_that_uses_nothing() -> void:
	_open_wheel()

	assert_true(_wheel.items.is_empty())

	_wheel.point(FIRST_POINT)
	_wheel.release_key()

	assert_false(_wheel.is_open)


func test_it_stays_shut_while_the_spell_wheel_is_busy() -> void:
	var spells: SpellWheel = _player.get_node("SpellWheel")

	_inventory.add_item(&"bread", 1)
	spells.press_wheel()
	spells.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.press_key()
	_wheel.advance(QuickUseWheel.OPEN_HOLD_SECONDS)

	assert_false(_wheel.is_open, "the spell wheel is open")

	spells.release_wheel()
	_wheel.advance(0.0)

	assert_true(_wheel.is_open, "free again")


func test_opening_the_spell_wheel_closes_this_one() -> void:
	var spells: SpellWheel = _player.get_node("SpellWheel")

	_open_wheel()
	spells.press_wheel()
	spells.advance(SpellWheel.OPEN_HOLD_SECONDS)

	assert_false(_wheel.is_open)


func test_it_opens_mounted_flying_and_inside_the_town() -> void:
	var combat: PlayerCombat = _player.get_node("PlayerCombat")

	combat.is_in_town = true
	_player.is_flying = true
	_open_wheel()

	assert_true(_wheel.is_open)


func test_no_input_no_wheel() -> void:
	_player.is_input_enabled = false
	_wheel.press_key()
	_wheel.advance(QuickUseWheel.OPEN_HOLD_SECONDS)

	assert_false(_wheel.is_open)


func test_the_game_keeps_running_while_the_wheel_is_open() -> void:
	_open_wheel()

	assert_false(get_tree().paused)


## F16: o mundo desacelera com a roda aberta e volta ao fechar, mesmo no meio de uma parada.
func test_the_world_slows_while_the_wheel_is_open() -> void:
	_open_wheel()

	assert_almost_eq(Engine.time_scale, QuickUseWheel.OPEN_TIME_SCALE, 0.001)

	_wheel.release_key()

	assert_almost_eq(Engine.time_scale, 1.0, 0.001)

	_open_wheel()
	HitStop.stop(get_tree(), 0.05)
	_wheel.release_key()
	await wait_seconds(0.15)

	assert_almost_eq(Engine.time_scale, 1.0, 0.001, "the hit stop gives back 1, not the slow wheel")


## F16: comer é um gesto: a vida sobe durante ele, não no ato.
func test_eating_from_the_wheel_heals_over_the_gesture() -> void:
	var before: float

	_inventory.add_item(&"bread", 1)
	_vitals.spend(Vitals.Pool.HEALTH, 60.0)
	before = _vitals.value(Vitals.Pool.HEALTH)
	_open_wheel()
	_wheel.point(FIRST_POINT)
	_wheel.release_key()

	assert_almost_eq(_vitals.value(Vitals.Pool.HEALTH), before, 0.01, "nothing yet")
	assert_true(_player.get_node("CharacterModel").is_upper_body_playing(QuickUseWheel.USE_CLIP))

	await wait_seconds(QuickUseWheel.USE_SECONDS * 0.5)
	var halfway: float = _vitals.value(Vitals.Pool.HEALTH)

	assert_between(halfway, before + 1.0, before + 39.0, "rising during the gesture")

	await wait_seconds(QuickUseWheel.USE_SECONDS * 0.6)

	assert_almost_eq(_vitals.value(Vitals.Pool.HEALTH), before + 40.0, 0.5, "the whole bread")


func _open_wheel() -> void:
	_wheel.press_key()
	_wheel.advance(QuickUseWheel.OPEN_HOLD_SECONDS)

	assert_true(_wheel.is_open)
