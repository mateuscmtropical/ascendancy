extends GutTest
## Exercise the real wheel, weapon keys, cast clock, mana bill and a modelled victim.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const HIT: StringName = &"attack_punch"
const MANA: Vitals.Pool = Vitals.Pool.MANA
const HEALTH: Vitals.Pool = Vitals.Pool.HEALTH

var _player: PlayerController
var _spell: EclipseSpell
var _wheel: SpellWheel
var _cast: QuickCast
var _vitals: Vitals
var _hands: WeaponHands


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	floor_body.collision_layer = Destruction.WORLD_LAYER
	add_child_autofree(floor_body)
	_player = PLAYER.instantiate()
	add_child_autofree(_player)
	_player.make_camera_current()
	_spell = _player.get_node("EclipseSpell")
	_wheel = _player.get_node("SpellWheel")
	_cast = _player.get_node("QuickCast")
	_hands = _player.get_node("WeaponHands")
	_vitals = _player.get_node("Vitals")
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	combat.attributes.set_level(HeroAttributes.Stat.INTELLIGENCE, 21, _vitals)
	_vitals.refill()
	await wait_physics_frames(3)


func after_each() -> void:
	Input.action_release(HIT)
	Input.action_release(WeaponHands.TOGGLE_ACTION)
	await wait_physics_frames(2)


func test_only_the_wheel_summons_it_and_one_returns_the_previous_weapon() -> void:
	var sound: Soundscape = Soundscape.new()
	var bag: Inventory = _player.get_node("Inventory")

	add_child_autofree(sound)
	bag.add_item(&"espada_longa", 1)
	bag.equip(&"espada_longa")
	_hands.set_armed(true)
	assert_true(_hands.is_armed())
	_choose()
	assert_true(_spell.is_out)
	assert_same(_hands.conjured, _spell)
	assert_false(_hands.is_armed())
	assert_false(_spell.is_whole())
	assert_eq(sound._spell_theme, EclipseSpell.theme())
	assert_eq(_wheel.spell_notes()[_wheel.spells.find(_spell)], "Legendary")
	await wait_physics_frames(128)
	assert_true(_spell.is_whole())
	assert_true(_spell._motion.blade.visible)
	assert_lt(_vitals.value(MANA), _vitals.maximum(MANA))
	_key(WeaponHands.TOGGLE_ACTION, true)
	await wait_physics_frames(3)
	_key(WeaponHands.TOGGLE_ACTION, false)
	assert_false(_spell.is_out)
	assert_true(_hands.is_armed())
	assert_null(_hands.conjured)
	assert_null(sound._spell_theme)
	assert_ne(_cast.picked, _spell)
	_wheel.tapped.emit()
	await wait_physics_frames(45)
	assert_false(_spell.is_out)
	assert_false(_spell._motion.visible)


## Black and white is of the third charge alone: with the sword in hand the world has its colours.
func test_the_world_keeps_its_colours_while_he_holds_the_sword() -> void:
	await _equip()
	assert_true(_spell._motion.sun.visible)

	for screen: ColorRect in _spell.find_children("*", "ColorRect", true, false):
		var look: ShaderMaterial = screen.material as ShaderMaterial

		assert_true(look == null or look.shader != SpellGrade.SHADER, screen.name)


func test_who_calls_it_is_turned_to_ink_and_given_back_himself() -> void:
	var bag: Inventory = _player.get_node("Inventory")

	bag.add_item(&"espada_longa", 1)
	bag.equip(&"espada_longa")
	await _equip()

	var skeleton: Skeleton3D = _spell.model.skeleton()
	var parts: Array[Node] = skeleton.find_children("*", "MeshInstance3D", true, false)
	var carried: Array = parts.filter(
		func(part: Node) -> bool: return part.get_parent() != skeleton
	)

	assert_gt(carried.size(), 0)

	for part: MeshInstance3D in parts:
		assert_not_null(part.material_overlay, part.name)

	for part: MeshInstance3D in carried:
		assert_gt(part.visibility_range_begin, 1000.0, "%s is still seen" % part.name)

	assert_true(_spell._motion.sun.visible)
	# The ink goes with him, however far he walks.
	_player.global_position += Vector3(30.0, 0.0, 12.0)
	await wait_physics_frames(3)

	var from: Vector3 = _spell._motion.skin._ink.get_shader_parameter(&"heart")

	assert_lt(from.distance_to(_player.global_position), 2.0)
	_key(WeaponHands.TOGGLE_ACTION, true)
	await wait_physics_frames(3)
	_key(WeaponHands.TOGGLE_ACTION, false)
	await wait_physics_frames(60)
	assert_false(_spell._motion.sun.visible)

	assert_true(
		_spell.model.skeleton().find_child("espada_longa*", true, false).is_visible_in_tree()
	)

	for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		assert_null(part.material_overlay, part.name)
		assert_eq(part.visibility_range_begin, 0.0, part.name)


func test_the_first_cut_leads_with_the_hips_and_sets_the_blade_before_the_follow_through() -> void:
	var cut := EclipseBlows.Blow.CLEAVE
	var wound := EclipseBlows.now(cut, -4.0 / 30.0)
	var lead := EclipseBlows.now(cut, -3.0 / 30.0)
	var hit := EclipseBlows.now(cut, 0.0)
	var held := EclipseBlows.now(cut, 2.0 / 30.0)
	var through := EclipseBlows.now(cut, 7.0 / 30.0)
	var edge := hit.chest() * hit.edge

	assert_gt(lead.yaw - wound.yaw, 0.25)
	assert_lt((lead.chest() * lead.edge).z, 0.0)
	assert_gt(wound.hips.y - hit.hips.y, 0.1)
	assert_gt(edge.z, 0.90)
	assert_gt(edge.dot(held.chest() * held.edge), 0.98)
	assert_lt((through.chest() * through.edge).y, -0.3)


func test_all_seven_cuts_reach_the_contact_on_ordered_keys_and_keep_it_readable() -> void:
	for cut in EclipseBlows.TIMES:
		var keys := EclipseBlows.moments(cut)
		var previous := -EclipseBlows.TIMES[cut].x
		for key: EclipseBlows.Moment in keys:
			assert_gt(key.at, previous)
			assert_true(key.edge.is_normalized())
			previous = key.at

		var hit := EclipseBlows.now(cut, 0.0)
		var hold := EclipseBlows.now(cut, 2.0 / 30.0)
		assert_gt((hit.chest() * hit.edge).dot(hold.chest() * hold.edge), 0.98)
		assert_lt(hit.hips.distance_to(hold.hips), 0.02)
		assert_lte(EclipseBlows.CUTS[cut].y, EclipseBlows.held_until(cut))


func test_the_next_tap_starts_on_the_side_where_the_last_one_finished() -> void:
	var chain := EclipseBlows.CHAIN
	for index in range(1, chain.size()):
		var before := chain[index - 1]
		var link := EclipseBlows.TIMES[before]
		var from := EclipseBlows.now(before, link.y - link.x)
		var to: EclipseBlows.Moment = EclipseBlows.moments(chain[index])[0]
		assert_gt((from.chest() * from.edge).dot(to.chest() * to.edge), 0.0)
		assert_lt((from.chest() * from.grip).distance_to(to.chest() * to.grip), 0.55)


func test_a_tap_is_a_heavy_melee_hit_that_ignites_its_victim() -> void:
	var target: Creature
	var before: float

	await _equip()
	target = _at(1.65)
	before = target.vitals.value(HEALTH)
	await _attack(4)
	assert_eq(_spell.level, 1)
	assert_eq(_spell.weight(), CombatFeel.Weight.HEAVY)
	assert_false(_player._fighter.is_attacking())
	assert_lt(target.vitals.value(HEALTH), before)
	assert_true(target.has_node(^"BlackBurn"))
	before = target.vitals.value(HEALTH)
	await wait_physics_frames(35)
	assert_lt(target.vitals.value(HEALTH), before)
	assert_true(_spell.is_out)


func test_first_and_second_charge_travel_beyond_the_blade_and_cost_more() -> void:
	var far: Creature
	var before: float
	var first: float

	await _equip()
	far = _at(7.0)
	before = _vitals.value(MANA)
	await _attack(44)
	first = before - _vitals.value(MANA)
	assert_eq(_spell.level, 2)
	assert_gt(first, _spell.numbers.mana)
	assert_lt(far.vitals.value(HEALTH), far.vitals.maximum(HEALTH))
	await wait_physics_frames(39)
	before = _vitals.value(MANA)
	await _attack(89)
	assert_eq(_spell.level, 3)
	assert_gt(before - _vitals.value(MANA), first)
	assert_gt(_vitals.value(MANA), 0.0)
	assert_true(_spell.is_out)


func test_last_charge_spends_even_bonus_mana_and_preserves_the_follow_through() -> void:
	_vitals.set_bonus(MANA, 87.0)
	_vitals.refill()
	await _equip()
	var target: Creature = _at(7.0)
	assert_gt(_vitals.value(MANA), 150.0)
	await _attack(153)
	assert_eq(_spell.level, 4)
	assert_true(target.vitals.is_dead())
	# All of it: what is there now came back after the sword was gone.
	assert_lt(_vitals.value(MANA), 2.0)
	assert_false(_spell.is_out)
	assert_true(_spell._motion.visible)
	assert_true(_spell.find_children("*", "EclipseWave", false, false).size() > 0)
	# The blow is held (EclipseMotion.HELD), the hand comes back and the fire goes out.
	await wait_physics_frames(95)
	assert_false(_spell._motion.visible)


func test_the_steel_that_the_last_charge_gives_back_is_not_seen_in_the_ink() -> void:
	var bag: Inventory = _player.get_node("Inventory")
	var seen: Array[String] = []

	bag.add_item(&"espada_longa", 1)
	bag.equip(&"espada_longa")
	_hands.set_armed(true)
	await _equip()
	_at(3.0)
	_key(HIT, true)
	await wait_physics_frames(153)
	_key(HIT, false)

	for frame in 60:
		await wait_process_frames(1)
		var skeleton: Skeleton3D = _spell.model.skeleton()

		if not _spell._motion.skin._is_closed:
			continue

		for part: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
			if part.get_parent() != skeleton and part.visibility_range_begin < 1000.0:
				seen.append("%s at %d" % [part.name, frame])

	assert_false(_spell.is_out)
	assert_true(_hands.is_armed())
	assert_eq(seen, [] as Array[String])


func test_dismissing_while_charging_refunds_the_charge_and_does_not_attack() -> void:
	await _equip()
	var start: float = _vitals.value(MANA)
	var target: Creature = _at(3.0)
	_key(HIT, true)
	await wait_physics_frames(90)
	assert_lt(_vitals.value(MANA), start - 30.0)
	_key(WeaponHands.TOGGLE_ACTION, true)
	await wait_physics_frames(2)
	_key(HIT, false)
	_key(WeaponHands.TOGGLE_ACTION, false)
	await wait_physics_frames(28)
	assert_false(_spell.is_out)
	assert_false(_cast.is_charging())
	assert_gt(_vitals.value(MANA), start - 5.0)
	assert_eq(target.vitals.value(HEALTH), target.vitals.maximum(HEALTH))


func _choose() -> void:
	_wheel.press_wheel()
	_wheel.advance(SpellWheel.OPEN_HOLD_SECONDS)
	_wheel.selected_index = _wheel.spells.find(_spell)
	_wheel.press_cast()


func _equip() -> void:
	_choose()
	await wait_physics_frames(126)


func _key(action: StringName, down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = down
	Input.parse_input_event(event)


func _attack(frames: int) -> void:
	_key(HIT, true)
	await wait_physics_frames(frames)
	_key(HIT, false)
	await wait_physics_frames(27)


func _at(metres: float) -> Creature:
	var target: Creature = Creature.new()
	var camera: PlayerCamera = _player.get_node("CameraYaw")
	var way: Vector3 = -camera.get_look_basis().z.slide(Vector3.UP).normalized()

	target.species = Creature.Species.GOBLIN
	target.position = _player.global_position + way * metres
	add_child_autofree(target)
	target.set_physics_process(false)
	return target
