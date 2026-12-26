extends GutTest
## The hero's own figure in the bag (HeroStage): a second body, in a world of its own, with the
## player's body and hair, that dresses and arms itself the moment something is equipped, breathes
## with the game paused and costs nothing with the bag closed.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const FEMALE_BODY: PackedScene = preload("res://art/characters/adventurer_female.gltf")

var _player: PlayerController
var _inventory: Inventory
var _screen: InventoryScreen
var _stage: HeroStage


func before_each() -> void:
	WornGear.left_hand_takes_weapons = true
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_inventory = _player.get_node("Inventory")
	_screen = _player.get_node("InventoryScreen")
	_stage = _screen.find_children("*", "HeroStage", true, false)[0]
	await wait_seconds(0.2)


func after_each() -> void:
	_screen.set_open(false)
	get_tree().paused = false
	WornGear.left_hand_takes_weapons = WornGear.LEFT_HAND_TAKES_WEAPONS


func test_the_figure_is_a_body_of_its_own_with_no_world_behind_it() -> void:
	var hero: CharacterModel = _player.get_node("CharacterModel")

	assert_null(_stage.figure(), "nothing is built before the bag opens")

	_screen.set_open(true)

	assert_ne(_stage.figure(), hero)
	assert_ne(_stage.figure().get_world_3d(), hero.get_world_3d(), "his own world")
	assert_true(_stage.viewport().transparent_bg)
	assert_eq(_stage.figure().body_scene, hero.body_scene)
	assert_eq(_stage.figure().hair_color, hero.hair_color)


func test_clothes_go_on_and_off_the_moment_they_are_equipped() -> void:
	_screen.set_open(true)
	_put_on(&"peitoral_ferro")
	_put_on(&"elmo_ferro")

	assert_eq(_clothes(), 2)
	assert_false(_hair().any(func(strand: Node3D) -> bool: return strand.visible), "under the helm")

	_inventory.unequip(&"elmo_ferro")

	assert_eq(_clothes(), 1)
	assert_true(_hair().all(func(strand: Node3D) -> bool: return strand.visible))


func test_the_cloak_stays_on_while_another_piece_changes() -> void:
	var cloak: Node

	_screen.set_open(true)
	_put_on(&"gibao")
	cloak = _stage.figure().skeleton().find_children("*", "ApparelSway", false, false)[0]
	_put_on(&"elmo_ferro")

	assert_false(cloak.is_queued_for_deletion(), "it does not start to swing again")


func test_each_hand_holds_what_is_equipped_in_it() -> void:
	_screen.set_open(true)

	assert_eq(_stage.held_names(), ["espada_curta", "broquel"])
	assert_eq(_bones_with_weapons(), ["hand_l", "hand_r", "pelvis"], "and the scabbard")

	_inventory.add_item(&"adaga", 1)
	_inventory.equip(&"adaga", ItemCatalog.Slot.OFF_HAND)

	assert_eq(_stage.held_names(), ["espada_curta", "adaga"])
	assert_eq(_stage.figure().current_animation(), &"melee/Dual_Idle", "in the guard of two")

	_inventory.unequip(&"adaga")
	_inventory.unequip(&"espada_curta")

	assert_eq(_stage.held_names(), ["", ""])
	assert_eq(_bones_with_weapons(), [])
	assert_eq(_stage.figure().current_animation(), HeroStage.REST, "bare hands, at ease")


# Conversa de 21/12: com a lança, o escudo não aparecia num print de costas (o corpo o cobria).
func test_he_holds_everything_where_the_hero_does_in_the_world() -> void:
	_put_on(&"lanca")
	_screen.set_open(true)
	(_player.get_node("WeaponHands") as WeaponHands).set_armed(true)

	var on_figure: Dictionary = _weapons_by_bone(_stage.figure())
	var on_hero: Dictionary = _weapons_by_bone(_player.get_node("CharacterModel"))

	assert_eq(on_figure.keys(), ["hand_l", "hand_r"], "the shield and the spear")
	assert_eq(on_figure.keys(), on_hero.keys())

	for bone: String in on_figure:
		var weapon: Node3D = on_figure[bone]

		assert_eq(weapon.scene_file_path, on_hero[bone].scene_file_path)
		assert_true(weapon.transform.is_equal_approx(on_hero[bone].transform), bone)
		assert_true(weapon.is_visible_in_tree(), bone)


## With the right weapon in both hands the figure still drew the left one in his hand.
func test_a_two_handed_grip_puts_the_other_weapon_away() -> void:
	var hands: WeaponHands = _player.get_node("WeaponHands")

	for off: StringName in [&"broquel", &"adaga"]:
		_inventory.add_item(off, 1)
		_inventory.equip(off, ItemCatalog.Slot.OFF_HAND)
		hands.set_armed(true)
		_screen.set_open(true)

		assert_has(_bones_with_weapons(), "hand_l", "one in each hand: %s" % off)

		_screen.set_open(false)
		hands._set_grip(true, false)
		await wait_seconds(1.5)
		_screen.set_open(true)

		assert_true(hands.is_two_handed())
		assert_does_not_have(_bones_with_weapons(), "hand_l", "put away: %s" % off)
		assert_has(_bones_with_weapons(), "hand_r")
		assert_eq(_stage.held_names()[1], off, "still equipped")

		_screen.set_open(false)
		hands._set_grip(false, false)
		await wait_seconds(1.5)


func test_he_breathes_with_the_game_paused_and_stops_with_the_bag_closed() -> void:
	var before: float

	_screen.set_open(true)
	before = _stage.figure().animation_seconds()
	await wait_process_frames(5)

	assert_true(get_tree().paused)
	assert_ne(_stage.figure().animation_seconds(), before)
	assert_eq(_stage.viewport().render_target_update_mode, SubViewport.UPDATE_ALWAYS)

	_screen.set_open(false)

	assert_false(_stage.figure().can_process())
	assert_eq(_stage.viewport().render_target_update_mode, SubViewport.UPDATE_DISABLED)


func test_he_takes_the_body_chosen_after_the_bag_was_first_opened() -> void:
	_put_on(&"peitoral_ferro")
	_screen.set_open(true)
	_screen.set_open(false)
	_player.set_appearance(FEMALE_BODY, Color.RED)
	_screen.set_open(true)

	assert_eq(_stage.figure().body_scene, FEMALE_BODY)
	assert_eq(_stage.figure().hair_color, Color.RED)
	assert_eq(_clothes(), 1, "dressed again on the new body")
	assert_eq(_bones_with_weapons(), ["hand_l", "hand_r", "pelvis"])


## A larger or a smaller window with the bag open: his picture has the pixels he takes there.
func test_his_picture_follows_the_size_of_the_window() -> void:
	var window: SubViewport = SubViewport.new()
	var screen: InventoryScreen = InventoryScreen.new()

	window.size = Vector2i(1920, 1080)
	screen.inventory = add_child_autofree(Inventory.new())
	add_child_autofree(window)
	window.add_child(screen)
	screen.set_open(true)

	var stage: HeroStage = screen.find_children("*", "HeroStage", true, false)[0]

	assert_eq(stage.viewport().size, Vector2i(HeroDoll.FIGURE_RECT.size))

	window.size = Vector2i(3840, 2160)
	await get_tree().process_frame

	assert_eq(stage.viewport().size, Vector2i(HeroDoll.FIGURE_RECT.size * 2.0))

	window.size = Vector2i(960, 540)
	await get_tree().process_frame

	assert_eq(stage.viewport().size, Vector2i(HeroDoll.FIGURE_RECT.size * 0.5))

	screen.set_open(false)


func test_a_drag_turns_him_and_a_plain_move_does_not() -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()

	motion.relative = Vector2(100.0, 0.0)
	_screen.set_open(true)
	_stage._gui_input(motion)

	assert_almost_eq(_stage.figure().rotation.y, HeroStage.FIRST_TURN, 0.001)

	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	_stage._gui_input(motion)

	assert_almost_eq(
		_stage.figure().rotation.y - HeroStage.FIRST_TURN, 100.0 * HeroStage.TURN_PER_PIXEL, 0.001
	)


func _put_on(item: StringName) -> void:
	_inventory.add_item(item, 1)
	_inventory.equip(item)


## The pieces of clothing on the figure: meshes that came from art/apparel, not from the body.
func _clothes() -> int:
	var body: Node = _stage.figure().body_scene.instantiate()
	var own: int = body.find_children("*", "MeshInstance3D", true, false).size()
	var meshes: Array = _stage.figure().skeleton().get_children().filter(
		func(child: Node) -> bool:
			return child is MeshInstance3D and not child.is_queued_for_deletion()
	)

	body.free()

	return meshes.size() - own


func _hair() -> Array:
	return _stage.figure().skeleton().get_children().filter(PlayerOutfit.is_hair)


func _bones_with_weapons() -> Array:
	return _weapons_by_bone(_stage.figure()).keys()


## What hangs from each bone of model, by the bone's name in order.
func _weapons_by_bone(model: CharacterModel) -> Dictionary:
	var weapons: Dictionary = {}
	var holders: Array = model.skeleton().find_children("*", "BoneAttachment3D", false, false)

	for holder: BoneAttachment3D in holders.filter(_holds_a_weapon):
		weapons[String(holder.bone_name)] = holder.get_child(0)

	weapons.sort()

	return weapons


func _holds_a_weapon(holder: Node) -> bool:
	return holder.get_child_count() > 0 and not holder.is_queued_for_deletion()
