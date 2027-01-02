extends GutTest
## Regression tests for the four fortress/combat defect families:
## 1. Archers/mages: no 1.8s ArtBook.FAR opening delay on shoots, wall-safe muzzle, look_at guard.
## 2. Guards along room edges / kneeling at statue or tomb: WALL_GAP hearing + KNEEL_PRESENCE.
## 3. Bounce lock on was_blocked: attack-only lock keeping dodge open + _take_next chain reset.
## 4. CutButton fast clicks: HitFreeze pause, dodge/stagger release safety, LMB/RMB independence.

const ARMOR: Creature.Species = Creature.Species.LIVING_ARMOR
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const RIGHT: StringName = &"attack_punch"
const BOTH: StringName = WeaponHands.BLOCK_ACTION
const STEP: float = 1.0 / 60.0

var _prey: Node3D


func before_each() -> void:
	_prey = Node3D.new()
	add_child_autofree(_prey)


func after_each() -> void:
	Input.action_release(RIGHT)
	Input.action_release(BOTH)
	HitStop.release()
	Engine.time_scale = 1.0


func test_archer_and_mage_shoot_immediately_despite_leap_patience() -> void:
	_prey.global_position = Vector3(0.0, 0.0, 12.0)

	for role: String in [ArmorTactics.ARCHER, ArmorTactics.MAGE]:
		var shooter: Creature = _spawn_armor(role, Vector3.ZERO, 0.0)

		await wait_physics_frames(2)
		shooter.alert()
		shooter._artist._leap_wait = CreatureArtist.LEAP_PATIENCE

		var picked: StringName = ArtChoice.of(
			shooter._artist, shooter._artist._moves.keys(), false
		)

		assert_ne(picked, &"", "%s picks a ranged move even when is_leaping is false" % role)
		assert_true(
			shooter._artist._moves[picked].has("shoots"),
			"%s picked move is a shooting art" % role
		)
		assert_true(
			shooter._artist.opens(STEP),
			"%s opens immediately without waiting 1.8s LEAP_PATIENCE" % role
		)
		shooter.free()

	# Melee gap-closers (no "shoots" key) still respect ArtBook.FAR when is_leaping is false.
	var warrior: Creature = _spawn_armor(ArmorTactics.WARRIOR, Vector3.ZERO, 0.0)
	var far_melee: Array = []

	await wait_physics_frames(2)
	_prey.global_position = Vector3(0.0, 0.0, ArtBook.FAR + 0.5)

	for move_name: StringName in warrior._artist._moves:
		var info: Dictionary = warrior._artist._moves[move_name]

		if not info.has("shoots") and (info["range"] as Vector2).x >= ArtBook.FAR:
			far_melee.append(move_name)

	assert_false(far_melee.is_empty(), "warrior has melee gap-closing moves >= ArtBook.FAR")
	assert_eq(
		ArtChoice.of(warrior._artist, far_melee, false),
		&"",
		"melee gap-closers still wait for leap patience"
	)


func test_shot_charge_muzzle_falls_back_when_wall_blocks_weapon_tip() -> void:
	_prey.global_position = Vector3(0.0, 0.0, 12.0)

	var mage: Creature = _spawn_armor(ArmorTactics.MAGE, Vector3.ZERO, 0.0)
	var move: Dictionary = ArmorShotArts.MAGE["moves"][&"orb"]
	var otherwise: Vector3 = mage.global_position + Vector3.UP * CreatureArcher.ARROW_HEIGHT

	await wait_physics_frames(2)

	var clear_spot: Vector3 = ShotCharge.muzzle_of(mage, move, otherwise)

	assert_gt(clear_spot.distance_to(otherwise), 0.1, "unobstructed muzzle uses bone tip")

	var mid: Vector3 = (otherwise + clear_spot) * 0.5
	var blocker: StaticBody3D = _wall(mid, Vector3(2.0, 2.0, 0.06))
	var delta: Vector3 = clear_spot - otherwise

	if delta.length() > 0.01 and absf(delta.normalized().y) < 0.99:
		blocker.look_at(clear_spot, Vector3.UP)

	await wait_physics_frames(2)

	var blocked_spot: Vector3 = ShotCharge.muzzle_of(mage, move, otherwise)

	assert_almost_eq(blocked_spot, otherwise, Vector3.ONE * 0.001, "wall forces chest fallback")


func test_creature_arrow_handles_vertical_and_point_blank_targets_safely() -> void:
	var host: Node3D = Node3D.new()
	var shooter: Node3D = Node3D.new()

	add_child_autofree(host)
	host.add_child(shooter)

	var vertical: CreatureArrow = CreatureArrow.loose(
		shooter, Vector3(0.0, 5.0, 0.0), Vector3(0.0, 0.0, 0.0), 20.0
	)
	var point_blank: CreatureArrow = CreatureArrow.loose(
		shooter, Vector3(0.0, 1.0, 0.0), Vector3(0.0, 1.0, 0.0), 20.0
	)

	assert_true(vertical.is_inside_tree())
	assert_true(point_blank.is_inside_tree())
	assert_true(vertical._velocity.is_finite())
	assert_true(point_blank._velocity.is_finite())
	assert_almost_eq(vertical._velocity.length(), CreatureArrow.SPEED, 0.01)
	assert_almost_eq(point_blank._velocity.length(), CreatureArrow.SPEED, 0.01)


func test_hears_steps_wakes_guard_when_hero_hugs_room_wall_within_wall_gap() -> void:
	var guard: Creature = _spawn_armor(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 5.0), 0.0)

	_wall(Vector3(0.0, 1.5, 3.0), Vector3(12.0, 3.0, 0.5))
	guard.pen = Rect2(-10.0, 2.0, 20.0, 20.0)
	await wait_physics_frames(2)

	# Outside the wall-gap margin (another room): stays asleep.
	_prey.global_position = Vector3(0.0, 0.0, 0.2)
	assert_false(ArmorTactics.in_sight(guard), "beyond WALL_GAP outside hall stays asleep")

	# Hugging the room edge inside WALL_GAP (2.0 - 1.6 = 0.4 < 1.0 < 2.0): hears steps and wakes.
	_prey.global_position = Vector3(0.0, 0.0, 1.0)
	assert_true(ArmorTactics.in_sight(guard), "hugging wall within WALL_GAP is heard")
	_step_creature(guard, 0.3)
	assert_ne(guard.mood(), Creature.Mood.WANDER, "guard wakes when hero hugs room wall")

	# Empty pen (no area) must not grow around world origin and create false hearing.
	var no_pen: Creature = _spawn_armor(ArmorTactics.WARRIOR, Vector3(0.0, 0.0, 5.0), 0.0)

	no_pen.pen = Rect2()
	_prey.global_position = Vector3(0.0, 0.0, 1.0)
	assert_false(ArmorTactics.in_sight(no_pen), "guard with empty pen does not hear through walls")


func test_kneeling_hall_guards_receive_kneel_presence_and_wake_from_room_edge() -> void:
	var band: HallGuards = HallGuards.of_room("Hall of oaths")

	band.prey = _prey
	band.ground = func(_x: float, _z: float) -> float: return 0.0
	add_child_autofree(band)
	_prey.global_position = Vector3(0.0, 90.0, 0.0)

	for listed: Array in HallsDressing.guards_of("Hall of oaths"):
		band._raise_one(listed)

	var kneelers: Array[Creature] = []

	for guard: Creature in band.band():
		guard.set_physics_process(false)

		if guard.tactics.rest_pose == "kneel":
			kneelers.append(guard)
			assert_almost_eq(
				guard.tactics.presence,
				ArmorTactics.KNEEL_PRESENCE,
				0.01,
				"kneeling guard gets KNEEL_PRESENCE"
			)
		else:
			assert_almost_eq(
				guard.tactics.presence,
				ArmorTactics.PRESENCE,
				0.01,
				"standing guard keeps default PRESENCE"
			)

	assert_eq(kneelers.size(), 2, "Hall of oaths has two kneeling guards")
	await wait_physics_frames(2)

	# Hero walks behind the kneeling guard at 11 m (> PRESENCE 8.0, < KNEEL_PRESENCE 13.5).
	var kneeler: Creature = kneelers[0]

	_prey.global_position = kneeler.global_position - kneeler.global_basis.z * 11.0
	assert_true(ArmorTactics.in_sight(kneeler), "kneeler senses hero at 11 m behind its back")
	_step_creature(kneeler, 0.3)
	assert_ne(kneeler.mood(), Creature.Mood.WANDER, "kneeler wakes up")


func test_blocked_attack_enforces_bounce_lock_while_keeping_dodge_open() -> void:
	var player: PlayerController = await _setup_hero(&"espada_curta", &"")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var dodge: PlayerDodge = player.get_node("PlayerDodge")
	var slash: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH

	fighter.request_attack(slash)
	fighter.advance(0.1)
	fighter.was_blocked = true
	fighter.advance(STEP)

	assert_false(fighter.is_attacking(), "blocked swing returns blade to guard")
	assert_false(fighter.was_blocked, "was_blocked flag consumed")
	assert_true(
		fighter.windows.can_cancel_into_dash(fighter),
		"dodge stays immediately open during bounce lock"
	)

	# Attack spam during bounce lock stays locked out.
	fighter.request_attack(slash)
	fighter.advance(0.08)
	assert_false(fighter.is_attacking(), "cannot attack through bounce lock")

	# Dodge works immediately during the bounce lock.
	dodge.start(Vector3.RIGHT)
	assert_true(dodge.is_rolling(), "dodge starts cleanly during bounce lock")
	dodge.cut_short()

	# After BOUNCE_LOCK_SECONDS elapses, attacking opens again.
	fighter.advance(UnarmedFighter.BOUNCE_LOCK_SECONDS + 0.05)
	fighter.request_attack(slash)
	assert_true(fighter.is_attacking(), "attack opens again after bounce lock expires")


func test_mid_combo_attack_switch_resets_new_chain_to_first_move() -> void:
	var player: PlayerController = await _setup_hero(&"espada_curta", &"espada_curta")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")
	var slash: UnarmedFighter.Attack = UnarmedFighter.Attack.SLASH
	var twin: UnarmedFighter.Attack = UnarmedFighter.Attack.TWIN

	fighter.request_attack(slash)

	var first: UnarmedFighter.Move = fighter.current_move()
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[first]
	var pace: float = fighter.animation_speed_of(first)

	fighter.advance((strike + fighter.windows.combo_recovery_seconds) / pace + STEP)
	assert_true(fighter.windows.can_cancel_into_combo(fighter), "combo cancel window is open")

	fighter.request_attack(twin)
	fighter.advance(STEP)

	assert_eq(fighter.current_attack(), twin, "switched to twin attack chain")
	assert_eq(
		fighter.current_move(),
		fighter._chain_of(twin)[0],
		"switching chain mid-combo starts from step 0 of the new chain"
	)


func test_hit_freeze_does_not_eat_row_hold_window_on_fast_clicks() -> void:
	var player: PlayerController = await _setup_hero(&"espada_curta", &"")
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	# First quick click sets up a row of clicks.
	_send_cut(hands, RIGHT, true)
	hands.watch_cut_button(STEP, true)
	hands._process(STEP)
	_send_cut(hands, RIGHT, false)
	hands.watch_cut_button(STEP, true)
	hands._process(STEP)

	# Second click arrives right as HitFreeze engages (120 ms > ROW_HOLD_SECONDS 70 ms).
	_send_cut(hands, RIGHT, true)
	hands._process(STEP)
	HitFreeze.hold(player, player._model._animation_player, 120)

	for _tick in 6:
		hands.watch_cut_button(STEP, true)

	assert_false(
		fighter.is_slash_held,
		"HitFreeze ticks must not burn ROW_HOLD_SECONDS into a false hold"
	)

	var timer: SceneTreeTimer = player.get_meta(HitFreeze.HOLD)

	timer.timeout.emit()
	hands.watch_cut_button(STEP, true)
	assert_false(fighter.is_slash_held, "first tick after HitFreeze still respects ROW_HOLD")


func test_dodge_and_stagger_clear_slash_held_and_prevent_phantom_heavy() -> void:
	var player: PlayerController = await _setup_hero(&"espada_curta", &"")
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	# Dodge release safety (even if release event is lost while player physics is paused).
	_send_cut(hands, RIGHT, true)
	hands._process(STEP)
	hands.watch_cut_button(STEP, true)
	assert_true(fighter.is_slash_held, "button held before dodge")

	fighter.is_rolling = true
	assert_false(fighter.is_slash_held, "entering dodge clears is_slash_held")
	Input.action_release(RIGHT)
	hands._process(STEP)
	fighter.is_rolling = false
	hands.watch_cut_button(STEP, true)
	assert_false(fighter.is_slash_held, "lost release during dodge does not leave phantom hold")
	assert_eq(hands._cut_button.owner_action(), &"", "owner action cleared after dodge release")

	# Stagger release safety (after resting past ROW_SECONDS so a fresh hold activates).
	hands.watch_cut_button(CutButton.ROW_SECONDS + STEP, true)
	_send_cut(hands, RIGHT, true)
	hands._process(STEP)
	hands.watch_cut_button(STEP, true)
	assert_true(fighter.is_slash_held, "button held before stagger")

	fighter.is_staggered = true
	assert_false(fighter.is_slash_held, "stagger clears is_slash_held")
	Input.action_release(RIGHT)
	hands._process(STEP)
	fighter.is_staggered = false
	hands.watch_cut_button(STEP, true)
	assert_false(fighter.is_slash_held, "release during stagger stays cleared after recovery")


func test_dual_blade_tracks_lmb_and_rmb_independently_for_hold() -> void:
	var player: PlayerController = await _setup_hero(&"espada_curta", &"espada_curta")
	var hands: WeaponHands = player.get_node("WeaponHands")
	var fighter: UnarmedFighter = player.get_node("UnarmedFighter")

	# Hold LMB, then send a stray RMB release: LMB hold must remain intact.
	_send_cut(hands, RIGHT, true)
	hands._process(STEP)
	hands.watch_cut_button(STEP, true)
	assert_true(fighter.is_slash_held, "LMB held")
	assert_eq(hands._cut_button.owner_action(), RIGHT)

	_send_cut(hands, BOTH, false)
	hands.watch_cut_button(STEP, true)
	assert_true(fighter.is_slash_held, "RMB release must not cancel active LMB hold")
	assert_eq(hands._cut_button.owner_action(), RIGHT)

	# Hold RMB, then tap and release LMB: RMB being held must not keep LMB tap held.
	_send_cut(hands, RIGHT, false)
	_send_cut(hands, BOTH, true)
	hands._process(STEP)
	_send_cut(hands, RIGHT, true)
	hands._process(STEP)
	assert_eq(hands._cut_button.owner_action(), RIGHT)

	_send_cut(hands, RIGHT, false)
	hands.watch_cut_button(STEP, true)
	assert_false(fighter.is_slash_held, "releasing LMB clears hold even while RMB stays pressed")


func _spawn_armor(role: String, spot: Vector3, yaw: float) -> Creature:
	var creature: Creature = Creature.new()

	creature.species = ARMOR
	creature.tactics = ArmorTactics.of_role(role)
	creature.is_archer = role == ArmorTactics.ARCHER
	creature.prey = _prey
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = spot
	creature.rotation.y = yaw
	creature.group = [creature]
	add_child_autofree(creature)
	creature.set_physics_process(false)

	return creature


func _wall(spot: Vector3, extents: Vector3) -> StaticBody3D:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()

	box.size = extents
	shape.shape = box
	wall.add_child(shape)
	wall.position = spot
	add_child_autofree(wall)

	return wall


func _step_creature(creature: Creature, seconds: float) -> void:
	for _tick in ceili(seconds / STEP):
		creature._physics_process(STEP)


func _setup_hero(main: StringName, off: StringName) -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var inventory: Inventory
	var hands: WeaponHands
	var fighter: UnarmedFighter

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	add_child_autofree(player)
	inventory = player.get_node("Inventory")
	hands = player.get_node("WeaponHands")
	fighter = player.get_node("UnarmedFighter")
	inventory.unequip(&"broquel")
	inventory.unequip(&"espada_curta")
	inventory.add_item(main, 1)
	inventory.equip(main)

	if off != &"":
		inventory.add_item(off, 1)
		inventory.equip(off, ItemCatalog.Slot.OFF_HAND)

	hands.set_armed(true)
	await wait_physics_frames(3)
	player.set_physics_process(false)
	hands.set_process(false)
	fighter.vitals = null

	return player


func _send_cut(hands: WeaponHands, action: StringName, is_down: bool) -> void:
	var event: InputEventAction = InputEventAction.new()

	event.action = action
	event.pressed = is_down

	if is_down:
		Input.action_press(action)
	else:
		Input.action_release(action)

	hands.take_input(event, true)
