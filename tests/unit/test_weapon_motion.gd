extends GutTest

const PLAYER := preload("res://features/player/player.tscn")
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
	var player: PlayerController = PLAYER.instantiate()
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


func test_spear_returns_high_and_finishes_low() -> void:
	var poser := MeleePoser.new()
	add_child_autofree(poser)
	var shape := StrikeShape.new()
	poser._skeleton.add_child(shape)
	_fighter.weapon = WieldedWeapon.of(&"lanca")
	var heights: Array[float] = []
	for move: Move in [Move.THRUST, Move.STAB_QUICK, Move.THRUST_LONG]:
		_fighter._start_move(Attack.SLASH, move)
		_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
		poser.pose(WeaponPoses.move_clips(WeaponPoses.Hold.FREE)[move], _fighter.move_seconds())
		shape.follow(_fighter)
		shape._process_modification_with_delta(1.0)
		heights.append(poser.blade_point(Motion.SPEAR_LENGTH).y)
	assert_gt(heights[1], heights[0] + 0.12)
	assert_lt(heights[2], heights[0] - 0.08)


func test_axe_changes_lead_while_mace_stays_low() -> void:
	var pose := Motion.new()
	_fighter.weapon = WieldedWeapon.of(&"machado")
	for move: Move in [Move.SLASH_SMASH, Move.SLASH_CHOP_HIGH]:
		_fighter._start_move(Attack.SLASH, move)
		_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[move] * 0.5
		pose.follow(_fighter, true)
		var lead := 1.0 if move == Move.SLASH_SMASH else -1.0
		assert_lt(pose.trunk.y * lead, -0.25)
	_fighter._move_seconds = lerpf(
		MoveTimes.STRIKE_SECONDS_BY_MOVE[Move.SLASH_CHOP_HIGH],
		ComboRhythm.link_seconds(Move.SLASH_CHOP_HIGH),
		0.55
	)
	pose.follow(_fighter, true)
	var axe := pose.hips.y
	_fighter.weapon = WieldedWeapon.of(&"maca")
	pose.follow(_fighter, true)
	assert_lt(pose.hips.y, axe - 0.035)


func test_charge_lifts_the_maul_and_turns_the_axe_while_both_hands_keep_the_grip() -> void:
	_fighter.is_two_handed = true
	for item in [&"foremans_maul", &"crownsplitter"]:
		_fighter.weapon = WieldedWeapon.of(item)
		_fighter._start_move(Attack.SLASH, Move.GREAT_HEAVY)
		var pose := Motion.new()
		_fighter._move_seconds = 0.3
		pose.follow(_fighter, true)
		var before := pose.trunk
		_fighter._move_seconds = 0.75
		pose.follow(_fighter, true)
		assert_eq(pose.right, Vector3.ZERO)
		assert_eq(pose.left, Vector3.ZERO)
		if item == &"foremans_maul":
			assert_lt(pose.trunk.x, before.x - 0.3)
		else:
			assert_lt(pose.trunk.y, before.y - 0.3)


func test_dagger_sparks_follow_travel_and_clear_when_the_tap_becomes_a_charge() -> void:
	var player: PlayerController = PLAYER.instantiate()
	add_child_autofree(player)
	var inventory: Inventory = player.get_node("Inventory")
	inventory.add_item(&"adaga", 2)
	inventory.equip(&"adaga")
	inventory.equip(&"adaga", ItemCatalog.Slot.OFF_HAND)
	var hands: WeaponHands = player.get_node("WeaponHands")
	hands.set_armed(true)
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var carried := hands._carried
	var base := Node3D.new()
	var point := Node3D.new()
	player._model.add_child(base)
	player._model.add_child(point)
	var counts: Array[int] = []
	for fps: int in [30, 60, 120]:
		fighter._start_move(Attack.TWIN, Move.TWIN_SCISSOR)
		carried.main_trail.follow(base, point)
		carried.cut(fighter, true)
		var trail := carried.main_trail
		var dt := 1.0 / fps
		for step in roundi(fps / 10.0) + 1:
			base.position = Vector3(4.0 * step * dt, 1.0, 0.6)
			point.position = base.position + Vector3.UP * 0.25
			trail._process(dt)
			trail._catch_up()
			trail.glint._process(dt)
			trail.glint._catch_up()
		assert_eq(trail.mesh.get_surface_count(), 3)
		var flakes: PackedVector3Array = trail.mesh.surface_get_arrays(2)[Mesh.ARRAY_VERTEX]
		counts.append(flakes.size())
		for vertex in flakes:
			assert_true(vertex.is_finite())
		fighter._start_move(Attack.TWIN, Move.TWIN_HEAVY_THRUST)
		assert_false(trail.is_fading())
		assert_false(trail.glint.is_fading())
		assert_false(carried.off_trail.is_cutting_now())
		assert_eq(trail.mesh.get_surface_count(), 0)
		assert_eq(trail.glint.mesh.get_surface_count(), 0)
	assert_eq(counts[1], counts[2])
	assert_eq(counts[0], counts[1])


func test_buckler_crosses_on_return_and_drives_with_both_hands() -> void:
	var pose := Motion.new()
	for move in [Move.BASH_1, Move.BASH_2, Move.BASH_HEAVY]:
		_fighter._start_move(Attack.BASH, move)
		_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[move] * 0.44
		assert_true(pose.follow(_fighter, false))
		assert_lt(pose.hips.y, 0.0)
		assert_eq(pose.trunk.y > 0.0, move == Move.BASH_2)
		_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[move]
		pose.follow(_fighter, false)
		assert_gt(pose.hips.z, 0.0)
		assert_eq(pose.right.length() + pose.left.length(), 0.0)
		_fighter._move_seconds = ComboRhythm.link_seconds(move)
		pose.follow(_fighter, false)
		assert_almost_eq(pose.hips.length() + pose.trunk.length(), 0.0, 0.0001)
		_fighter.cancel()
		assert_false(pose.follow(_fighter, false))


func test_club_opens_on_the_last_swing_and_rebounds_before_the_mace() -> void:
	var pose := Motion.new()
	_fighter.weapon = WieldedWeapon.of(&"clava")
	_fighter._start_move(Attack.SLASH, Move.SLASH_HORIZONTAL)
	_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[Move.SLASH_HORIZONTAL]
	pose.follow(_fighter, true)
	var narrow := absf(pose.trunk.y)
	_fighter._start_move(Attack.SLASH, Move.SMASH_SIDE)
	_fighter._move_seconds = MoveTimes.STRIKE_SECONDS_BY_MOVE[Move.SMASH_SIDE]
	pose.follow(_fighter, true)
	assert_gt(absf(pose.trunk.y), narrow)
	_fighter._start_move(Attack.SLASH, Move.SLASH_CHOP)
	_fighter._move_seconds = lerpf(
		MoveTimes.STRIKE_SECONDS_BY_MOVE[Move.SLASH_CHOP],
		ComboRhythm.link_seconds(Move.SLASH_CHOP),
		0.45
	)
	pose.follow(_fighter, true)
	assert_lt(pose.right.x, 0.0)
	var depth := pose.hips.y
	_fighter.weapon = WieldedWeapon.of(&"maca")
	pose.follow(_fighter, true)
	assert_lt(pose.hips.y, depth)


func test_lance_flash_only_forms_on_outbound_stroke() -> void:
	var player: PlayerController = PLAYER.instantiate()
	add_child_autofree(player)
	var trail := preload("res://features/player/weapon_ribbon.gd").new()
	player._model.add_child(trail)
	var base := Node3D.new()
	var point := Node3D.new()
	player._model.add_child(base)
	player._model.add_child(point)
	trail.follow(base, point)
	trail.prepare(player._model, WieldedWeapon.of(&"lanca"), false, true, true)
	trail.start_cut()
	for z: float in [0.2, 0.4, 0.6, 0.4]:
		base.position = Vector3(0, 1, z)
		point.position = base.position + Vector3.BACK
		trail._process(1.0 / 60.0)
		trail._catch_up()
		if z == 0.6:
			assert_eq(trail.mesh.get_surface_count(), 2)
	assert_eq(trail.mesh.get_surface_count(), 1)
	trail.interrupt()
	assert_eq(trail.mesh.get_surface_count(), 0)


func test_spear_flash_stops_when_the_swing_ends_while_the_strip_fades() -> void:
	var player: PlayerController = PLAYER.instantiate()
	add_child_autofree(player)
	var trail := preload("res://features/player/weapon_ribbon.gd").new()
	player._model.add_child(trail)
	var base := Node3D.new()
	var point := Node3D.new()
	player._model.add_child(base)
	player._model.add_child(point)
	for hz in [30, 60, 120]:
		trail.follow(base, point)
		trail.prepare(player._model, WieldedWeapon.of(&"lanca"), false, true, true)
		trail.start_cut()
		var dt: float = 1.0 / hz
		for step in 4:
			base.position = Vector3(0, 1, 0.2 + step * dt * 6)
			point.position = base.position + Vector3.BACK
			trail._process(dt)
			trail._catch_up()
		assert_eq(trail.mesh.get_surface_count(), 2)
		trail.stop_cut()
		trail._process(dt)
		assert_eq(trail.mesh.get_surface_count(), 1)
		assert_true(trail.is_fading())
		trail._process(0.2)
		assert_eq(trail.mesh.get_surface_count(), 0)
		assert_false(trail.is_processing())
