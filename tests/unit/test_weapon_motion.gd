extends GutTest

const Motion = preload("res://features/player/weapon_motion.gd")
# gdlint: disable=constant-name
const Move = FighterMoves.Move
const Attack = UnarmedFighter.Attack
# gdlint: enable=constant-name
const WEAPONS: Array[StringName] = [
	&"adaga",
	&"alphas_fang",
	&"lanca",
	&"tidewarden",
	&"machado",
	&"crownsplitter",
	&"clava",
	&"tuskbreaker",
	&"maca",
	&"foremans_maul"
]

var _fighter: UnarmedFighter


func before_each() -> void:
	_fighter = UnarmedFighter.new()
	add_child_autofree(_fighter)


func test_each_chain_loads_and_settles_by_the_link(
	item: StringName = use_parameters(WEAPONS)
) -> void:
	_fighter.weapon = WieldedWeapon.of(item)
	for grip in MovesetBlows.Grip.values():
		_fighter.is_two_handed = grip == MovesetBlows.Grip.TWO_HANDS
		if _fighter.is_two_handed and not ItemCatalog.allows_two_hands(item):
			continue
		var attack := Attack.TWIN if grip == MovesetBlows.Grip.TWIN else Attack.SLASH
		var moves := _fighter._chain_of(attack).duplicate()
		for table in [
			MovesetBlows.HEAVY_BY_GRIP, MovesetBlows.RUNNING_BY_GRIP, MovesetBlows.ROLL_BY_GRIP
		]:
			moves.append(table[grip][_fighter.weapon.moveset])
		for move: Move in moves:
			var pose := Motion.new()
			_fighter._start_move(attack, move)
			_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[move] * 0.5
			assert_true(pose.follow(_fighter, true))
			assert_gt(pose.trunk.length(), 0.1)
			if _fighter.is_two_handed:
				assert_eq(pose.right.length() + pose.left.length(), 0.0)
			_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
			pose.follow(_fighter, true)
			assert_eq(pose.right.length() + pose.left.length(), 0.0)
			assert_gt(pose.hips.length(), 0.0)
			_fighter._move_seconds = ComboRhythm.link_seconds(move)
			pose.follow(_fighter, true)
			assert_almost_eq(pose.hips.length() + pose.trunk.length(), 0.0, 0.0001)


func test_dagger_scissors_cross_at_different_heights_and_stabs_mirror() -> void:
	_fighter.weapon = WieldedWeapon.of(&"adaga")
	var pose := Motion.new()
	_fighter._start_move(Attack.TWIN, Move.TWIN_SCISSOR)
	_fighter._move_seconds = 0.12
	pose.follow(_fighter, true)
	assert_lt(pose.right.x, 0.0)
	assert_gt(pose.left.x, 0.0)
	_fighter._start_move(Attack.SLASH, Move.THRUST)
	_fighter._move_seconds = 0.13
	pose.follow(_fighter, true)
	var turn := pose.trunk
	_fighter._start_move(Attack.OFF_SLASH, Move.THRUST)
	_fighter._move_seconds = 0.13
	pose.follow(_fighter, true)
	assert_eq(pose.trunk, turn * Vector3(1, -1, -1))
	assert_eq(pose.right, Vector3.ZERO)
	assert_ne(pose.left, Vector3.ZERO)
	assert_false(pose.follow(_fighter, false))
	assert_eq(pose.left, Vector3.ZERO)


func test_sword_and_tidewake_keep_their_own_motion() -> void:
	for item in [&"espada_curta", &"tidewake"]:
		_fighter.weapon = WieldedWeapon.of(item)
		_fighter.request_attack(Attack.SLASH)
		assert_false(Motion.new().follow(_fighter, true))
		_fighter.cancel()


func test_prizes_use_the_item_and_not_the_name_of_the_model() -> void:
	var gear := HandGear.new()
	gear.inventory = Inventory.new()
	add_child_autofree(gear.inventory)
	gear.inventory.add_item(&"alphas_fang", 1)
	gear.inventory.equip(&"alphas_fang")
	assert_true(gear.has_main())
	assert_false(gear.allows_two_hands())
	assert_eq(WieldedWeapon.of(&"tuskbreaker").moveset, FighterMoves.Moveset.CLUB)
	assert_true(WieldedWeapon.of(Temper.next(&"maca")).is_blunt)


func test_two_colours_and_a_visible_tip_even_on_a_straight_thrust() -> void:
	var player: PlayerController = preload("res://features/player/player.tscn").instantiate()
	add_child_autofree(player)
	var hands: WeaponHands = player.get_node("WeaponHands")
	var carried := hands._carried
	var inventory: Inventory = player.get_node("Inventory")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	inventory.add_item(&"adaga", 2)
	inventory.equip(&"adaga")
	inventory.equip(&"adaga", ItemCatalog.Slot.OFF_HAND)
	hands.set_armed(true)
	fighter.request_attack(Attack.TWIN)
	carried.cut(fighter, true)
	var trail := carried.main_trail
	assert_ne(trail.aged_color, carried.off_trail.aged_color)
	assert_eq(trail.echoes.size(), 1)
	assert_ne(trail.glint._tip, carried.off_trail.glint._tip)
	var marker := Node3D.new()
	player._model.add_child(marker)
	trail.glint.follow(marker, marker)
	for i in 5:
		marker.position = Vector3(0, 1, 0.5 + i * 0.1)
		trail.glint._process(1.0 / 60.0)
		trail.glint._catch_up()
	assert_eq(trail.glint.mesh.get_surface_count(), 1)
	carried.cut(fighter, false)
	assert_false(trail.glint.is_cutting_now())
	carried.cut(fighter, true)
	assert_false(trail.glint.is_fading())
	fighter.cancel()
	hands.set_armed(false)
	assert_false(trail.glint.is_cutting_now())
	assert_eq(trail.color, CarriedWeapons.TRAIL_COLOR)
	assert_eq(trail.taper, CarriedWeapons.TRAIL_TAPER)


func test_bow_cant_changes_with_each_shot_and_returns_to_aim() -> void:
	var tilts: Array[Vector2] = []
	for dance: BowDance in [
		BowDance.of_chain(0),
		BowDance.of_chain(1),
		BowDance.of_chain(2),
		BowDance.of_level(1),
		BowDance.of_level(3),
		BowDance.of_level(4)
	]:
		var tilt := dance.tilt(dance.gesture.strike_seconds + 0.07)
		assert_gt(tilt.length(), 0.05)
		assert_false(tilts.has(tilt))
		tilts.append(tilt)
		assert_eq(dance.tilt(dance.gesture.chain_seconds), Vector2.ZERO)


func test_free_thrusts_guide_the_tip_to_the_center_without_bending_the_wrist() -> void:
	var poser := MeleePoser.new()
	add_child_autofree(poser)
	var shape := StrikeShape.new()
	poser._skeleton.add_child(shape)
	for item in [&"lanca", &"adaga"]:
		_fighter.weapon = WieldedWeapon.of(item)
		for move: Move in [Move.THRUST, Move.STAB_QUICK, Move.THRUST_LONG]:
			_fighter._start_move(Attack.SLASH, move)
			_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
			var clip: StringName = WeaponPoses.move_clips(WeaponPoses.Hold.FREE)[move]
			poser.pose(clip, _fighter.move_seconds())
			var wrist := poser.blade_along_forearm()
			shape.follow(_fighter)
			shape._process_modification_with_delta(1.0)
			var tip := poser.blade_point(1.28 if item == &"lanca" else 0.335)
			var label := "%s %s" % [item, clip]
			assert_lt(absf(tip.x), 0.18, label)
			assert_gt(tip.z, 1.6 if item == &"lanca" else 0.8, label)
			assert_almost_eq(poser.blade_along_forearm(), wrist, 0.001)
