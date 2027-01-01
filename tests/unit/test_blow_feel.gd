extends GutTest
## BlowFeel: the player's melee blow that lands pauses the attacker for an instant and throws the
## camera along it, once per strike; a swing through the air and a spell give nothing here.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SLASH: CombatFeel.Weight = CombatFeel.Weight.SLASH
const SLASH_ACTION: StringName = &"attack_punch"
const TUNING: ImpactTuning = preload("res://features/combat/impact_tuning.tres")
## Inside the reach of the fist and of the short sword.
const CREATURE_AHEAD: float = 1.0

## Frames a stop that began late may still take to end on a machine that hitches.
const SLOW_MACHINE_FRAMES: int = 120
var _player: PlayerController
var _fighter: UnarmedFighter
var _hands: WeaponHands
var _camera: PlayerCamera
var _felt: Array[Array] = []


func before_each() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_fighter = _player.get_node("UnarmedFighter")
	_hands = _player.get_node("WeaponHands")
	_camera = _player.get_node("CameraYaw")
	_felt.clear()
	(_player.get_node("BlowFeel") as BlowFeel).blow_felt.connect(_note_feel)
	await wait_physics_frames(2)


func after_each() -> void:
	HitStop.release()
	Engine.time_scale = 1.0


# What was already there before creatures counted.


func test_a_sword_cut_through_the_air_feels_nothing() -> void:
	_strike(true)

	assert_eq(_felt, [], "no stop and no throw for a miss")
	assert_false(_camera.impulse.is_running())
	assert_false(HitFreeze.is_held(_player))


func test_a_punch_through_the_air_feels_nothing() -> void:
	_strike(false)

	assert_eq(_felt, [])


func test_a_sword_cut_that_reaches_a_breakable_piece_stops_and_throws_the_camera() -> void:
	await _put_crate_ahead()
	_strike(true)

	assert_eq(_felt, [_feel_of(SLASH)])
	_assert_thrown(TUNING.throw_slash)


func test_a_punch_on_a_breakable_piece_still_feels_nothing() -> void:
	await _put_crate_ahead()
	_strike(false)

	assert_eq(_felt, [], "only the blade stopped the world on scenery, and it stays so")


func test_the_plunge_lands_with_the_heavier_throw() -> void:
	_hands.set_armed(true)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_fighter.strike_reached.emit(UnarmedFighter.Move.SLASH_PLUNGE)

	assert_eq(_felt, [_feel_of(CombatFeel.Weight.HEAVY)])


# Creatures count now.


func test_a_one_handed_cut_that_hurts_a_creature_stops_and_throws_the_camera() -> void:
	var boar: Creature = _spawn_boar(CREATURE_AHEAD)

	_strike(true)

	assert_lt(boar.vitals.share(Vitals.Pool.HEALTH), 1.0, "the cut hurt the boar")
	assert_eq(_felt, [_feel_of(SLASH)])
	_assert_thrown(TUNING.throw_slash)


func test_the_stop_gives_the_time_back_by_itself() -> void:
	# The boar stands still: its own bite on a slow machine would open a second stop (PlayerStagger).
	_spawn_boar(CREATURE_AHEAD).set_physics_process(false)
	_strike(true)
	# Half a second of engine time covers the stop, but on a loaded machine one long frame can end
	# this wait in the same frame the stop only begins: then it gets frames, not seconds.
	await get_tree().create_timer(0.5, true, false, true).timeout

	for _frame in SLOW_MACHINE_FRAMES:
		if not HitFreeze.is_held(_player):
			break

		await get_tree().process_frame

	assert_eq(Engine.time_scale, 1.0)
	assert_false(HitFreeze.is_held(_player))


## The ribbon grew old while the arm was held: it was gone by the end of the stop, and the rest of
## the cut began another one (seen in the film of 2027-01-01).
func test_what_the_blade_left_in_the_air_waits_with_the_arm() -> void:
	var ribbon: BladeTrail = _hands._carried.main_trail
	var left: PackedFloat32Array

	_fighter.freeze.attacker_freeze_ms[HitFreeze.Tier.SWORD] = 60000
	_spawn_boar(CREATURE_AHEAD).set_physics_process(false)
	_hands.set_armed(true)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	await wait_for_signal((_player.get_node("BlowFeel") as BlowFeel).blow_felt, 5.0)
	left = ribbon._ages.duplicate()
	assert_gt(left.size(), 0)
	await wait_seconds(ribbon.life_seconds)
	assert_eq(ribbon._ages, left)

	(_player.get_meta(HitFreeze.HOLD) as SceneTreeTimer).time_left = 0.0
	await wait_process_frames(3)
	assert_ne(ribbon._ages, left, "and goes on with it")


func test_two_hands_on_the_hilt_pause_the_attacker_longer() -> void:
	_spawn_boar(CREATURE_AHEAD)
	_hands.set_armed(true)
	_fighter.is_two_handed = true
	_press_and_strike()

	assert_eq(_felt, [_heavy_weapon_feel()])


func test_a_heavy_weapon_holds_the_swing_longer() -> void:
	_spawn_boar(CREATURE_AHEAD)
	_hands.set_armed(true)
	_fighter.weapon.weight = UnarmedFighter.HEAVY_WEAPON_WEIGHT
	_press_and_strike()

	assert_eq(_felt, [_heavy_weapon_feel()])


func test_a_punch_that_hurts_a_creature_stops_and_throws_the_camera() -> void:
	var goblin: Creature = _spawn_boar(CREATURE_AHEAD, 0.0, Creature.Species.GOBLIN)

	_strike(false)

	assert_lt(goblin.vitals.share(Vitals.Pool.HEALTH), 1.0, "the punch hurt the goblin")
	assert_eq(_felt, [_feel_of(CombatFeel.Weight.LIGHT)])


func test_a_cut_that_falls_short_of_the_creature_feels_nothing() -> void:
	var boar: Creature = _spawn_boar(6.0)

	_strike(true)

	assert_eq(boar.vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_eq(_felt, [])


func test_one_cut_through_two_creatures_and_a_crate_is_felt_once() -> void:
	var boars: Array[Creature] = [
		_spawn_boar(CREATURE_AHEAD, -0.4), _spawn_boar(CREATURE_AHEAD, 0.4)
	]

	await _put_crate_ahead()
	_strike(true)

	assert_lt(boars[0].vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_lt(boars[1].vitals.share(Vitals.Pool.HEALTH), 1.0)
	assert_eq(_felt, [_feel_of(SLASH)], "one stop, one throw")
	_assert_thrown(TUNING.throw_slash)


func test_the_next_strike_is_felt_again() -> void:
	_spawn_boar(CREATURE_AHEAD)
	_strike(true)
	_fighter.strike_reached.emit(_fighter.current_move())

	assert_eq(_felt, [_feel_of(SLASH), _feel_of(SLASH)])


func test_a_spell_that_hurts_a_creature_is_not_a_melee_blow() -> void:
	var boar: Creature = _spawn_boar(CREATURE_AHEAD)
	var spell: Node3D = Node3D.new()
	var burn: Impact = Impact.new(boar.global_position, Vector3.DOWN, 2.0, 400.0)

	_player.add_child(spell)
	boar.take_world_impact(burn, spell)

	assert_lt(boar.vitals.share(Vitals.Pool.HEALTH), 1.0, "the spell hurt the boar")
	assert_eq(_felt, [], "spells keep their own feel (SpellCaster)")


func _note_feel(stop_seconds: float, metres: float) -> void:
	_felt.append([stop_seconds, metres])


## The attack button, then the instant of the strike right away (the clip is not waited for).
func _strike(is_armed: bool) -> void:
	_hands.set_armed(is_armed)
	_press_and_strike()


func _press_and_strike() -> void:
	var press: InputEventAction = InputEventAction.new()

	press.action = SLASH_ACTION
	press.pressed = true
	_hands.take_input(press, true)
	_fighter.strike_reached.emit(_fighter.current_move())


func _ahead(distance: float, side: float = 0.0) -> Vector3:
	var basis: Basis = (_player.get_node("CharacterModel") as Node3D).global_basis

	return _player.global_position + basis.z * distance + basis.x * side


func _spawn_boar(
	distance: float, side: float = 0.0, species: Creature.Species = Creature.Species.BOAR
) -> Creature:
	var boar: Creature = Creature.new()

	boar.species = species
	boar.prey = _player
	boar.ground = func(_x: float, _z: float) -> float: return 0.0
	boar.position = _ahead(distance, side)
	boar.group = [boar]
	add_child_autofree(boar)

	return boar


func _put_crate_ahead() -> void:
	var crate: WoodenCrate = WoodenCrate.new()

	crate.position = _ahead(0.85) + Vector3.UP * 0.6
	add_child_autofree(crate)
	await wait_physics_frames(2)


func _feel_of(weight: CombatFeel.Weight) -> Array[float]:
	var tier: HitFreeze.Tier = HitFreeze.tier_of(_fighter, weight)

	return [_fighter.freeze.attacker_freeze_ms[tier] / 1000.0, CombatFeel.throw_of(weight)]


func _heavy_weapon_feel() -> Array[float]:
	return [0.11, TUNING.throw_slash]


func _assert_thrown(metres: float) -> void:
	assert_almost_eq(_camera.impulse.offset().length(), metres, 0.001, "furthest at the contact")


func test_track_holds_both_poses_at_contact_and_leaves_the_world_running() -> void:
	var boar: Creature = _spawn_boar(CREATURE_AHEAD)
	var bystander: Creature = _spawn_boar(8.0)
	var animation: AnimationPlayer = _player._model._animation_player
	var arc: Array[bool] = []
	_hands.set_armed(true)
	_fighter.arc_changed.connect(arc.append)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_player._apply_stance(PlayerController.Stance.ATTACK)
	_fighter.advance(0.26)
	assert_false(HitFreeze.is_held(_player))
	assert_true(arc.back())
	_fighter.advance(0.02)
	assert_eq(Engine.time_scale, 1.0)
	assert_false(animation.active)
	assert_almost_eq(animation.current_animation_position, 0.27, 0.001)
	assert_false(boar._body._animation_player.active)
	assert_false(HitFreeze.is_held(bystander))
	assert_almost_eq(_remaining(_player), 0.065, 0.0001)
	assert_almost_eq(_remaining(boar), 0.085, 0.0001)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_fighter.advance(0.065)
	assert_eq(_fighter.current_move(), FighterMoves.Move.SLASH_DIAGONAL)
	var timer: SceneTreeTimer = _player.get_meta(HitFreeze.HOLD)
	timer.timeout.emit()
	_fighter.advance(0.041)
	assert_eq(_fighter.current_move(), FighterMoves.Move.SLASH_HORIZONTAL)
	assert_true(animation.active)


func test_a_block_ends_the_cut_on_the_shield() -> void:
	var enemy: Creature = _spawn_boar(7.0)
	_hands.set_armed(true)
	_fighter.request_attack(UnarmedFighter.Attack.SLASH)
	var impact: Impact = _fighter.impact_of(_fighter.current_move(), Vector3.ZERO, Vector3.BACK)
	_player._apply_stance(PlayerController.Stance.ATTACK)
	_fighter.strike_reached.connect(
		BlowContact.met.bind(enemy, impact, _player, enemy.position, true).unbind(1),
		CONNECT_ONE_SHOT
	)
	_fighter.advance(0.28)
	assert_almost_eq(_remaining(_player), 0.08, 0.0001)
	assert_almost_eq(_remaining(enemy), 0.09, 0.0001)
	var timer: SceneTreeTimer = _player.get_meta(HitFreeze.HOLD)
	timer.timeout.emit()
	assert_lt(_player._model._animation_player.get_playing_speed(), 0.0)
	_fighter.advance(0.02)
	assert_false(_fighter.is_attacking())
	assert_true(_fighter.is_on_guard())


func _remaining(body: Node) -> float:
	return (body.get_meta(HitFreeze.HOLD) as SceneTreeTimer).time_left


func test_critical_extends_a_light_hit_without_stacking_the_delays() -> void:
	var boar: Creature = _spawn_boar(CREATURE_AHEAD)
	var impact: Impact = Impact.new(Vector3.ZERO, Vector3.BACK, 1.0, 10.0)
	_fighter.request_attack(UnarmedFighter.Attack.PUNCH)
	BlowContact.met(boar, impact, _player, boar.position, false)
	assert_almost_eq(_remaining(_player), 0.035, 0.0001)
	assert_almost_eq(_remaining(boar), 0.05, 0.0001)
	impact.is_critical = true
	BlowContact.met(boar, impact, _player, boar.position, false)
	assert_almost_eq(_remaining(_player), 0.11, 0.0001)
	assert_almost_eq(_remaining(boar), 0.14, 0.0001)
	assert_eq(Engine.time_scale, 1.0)
