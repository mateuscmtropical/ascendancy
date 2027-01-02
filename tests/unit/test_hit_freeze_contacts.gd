extends GutTest
## The hit stop is a pair of local clocks. Drive actual contacts through the world, in both
## directions, including the same blade meeting two targets on the same frame.

const PLAYER: PackedScene = preload("res://features/player/player.tscn")
const CREATURE_AHEAD: float = 1.0

var _arena: Node3D
var _player: PlayerController


func before_each() -> void:
	_arena = add_child_autofree(Node3D.new())
	_player = PLAYER.instantiate()
	_arena.add_child(_player)


func _spawn(
	distance: float, side: float = 0.0, species: Creature.Species = Creature.Species.BOAR
) -> Creature:
	var creature := Creature.new()
	var basis := _player._model.global_basis
	creature.species = species
	creature.prey = _player
	creature.ground = func(_x: float, _z: float) -> float: return 0.0
	creature.position = _player.position + basis.z * distance + basis.x * side
	creature.group = [creature]
	_arena.add_child(creature)
	return creature


func _remaining(body: Node) -> float:
	return (body.get_meta(HitFreeze.HOLD) as SceneTreeTimer).time_left


func test_a_cut_meeting_a_guard_and_an_exposed_target_keeps_the_longest_hold(
	guard_first: bool = use_parameters([true, false])
) -> void:
	var bandit: Creature
	var boar: Creature
	if guard_first:
		bandit = _spawn(CREATURE_AHEAD, -0.2, Creature.Species.BANDIT)
		boar = _spawn(CREATURE_AHEAD, 0.2)
	else:
		boar = _spawn(CREATURE_AHEAD, 0.2)
		bandit = _spawn(CREATURE_AHEAD, -0.2, Creature.Species.BANDIT)
	bandit.look_at(_player.global_position, Vector3.UP, true)
	boar.vitals.take_damage(boar.vitals.value(Vitals.Pool.HEALTH) - 1.0)
	var bystander: Creature = _spawn(8.0, 0.0)
	(_player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	_player._fighter.request_attack(UnarmedFighter.Attack.SLASH)
	_player._apply_stance(PlayerController.Stance.ATTACK)
	_player._fighter.advance(0.28)
	assert_true(boar.vitals.is_dead(), "the same blade reached the exposed creature")
	assert_true(_player._fighter.was_blocked, "the shield still caught the blade")
	assert_almost_eq(_remaining(bandit), 0.090, 0.0001)
	assert_almost_eq(_remaining(boar), 0.140, 0.0001)
	assert_almost_eq(_remaining(_player), 0.110, 0.0001, "the longer hold wins, in either order")
	assert_false(HitFreeze.is_held(bystander))
	assert_eq(Engine.time_scale, 1.0)


func test_an_incoming_contact_stops_both_poses_by_its_own_tier(
	hit: Array = use_parameters(
		[
			[4.0, false, false, 35, 50],
			[20.0, false, false, 65, 85],
			[60.0, false, false, 110, 140],
			[20.0, true, false, 110, 140],
			[20.0, false, true, 80, 90],
		]
	)
) -> void:
	var attacker: Creature = _spawn(CREATURE_AHEAD)
	var bystander: Creature = _spawn(8.0)
	var front: Vector3 = _player.global_position + _player._model.global_basis.z * 0.4 + Vector3.UP
	var blow := Impact.new(front, -_player._model.global_basis.z, 1.2, hit[0])
	blow.is_critical = hit[1]
	if hit[2]:
		(_player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
		_player._fighter.set_blocking(true)
	Destruction.strike(blow, attacker)
	assert_almost_eq(_remaining(attacker), hit[3] / 1000.0, 0.0001)
	assert_almost_eq(_remaining(_player), hit[4] / 1000.0, 0.0001)
	assert_false(attacker.pose_player().active)
	assert_false(_player.pose_player().active)
	assert_false(HitFreeze.is_held(bystander))
	assert_eq(Engine.time_scale, 1.0)


func test_a_nonlethal_last_sword_move_uses_both_heavy_clocks() -> void:
	var fighter: UnarmedFighter = _player._fighter
	var slash := UnarmedFighter.Attack.SLASH
	var first := FighterMoves.Move.SLASH_DIAGONAL
	var last := FighterMoves.Move.SLASH_CHOP_HIGH
	var hands: WeaponHands = _player.get_node(^"WeaponHands")
	hands.set_armed(true)
	fighter.request_attack(slash)
	_player._apply_stance(PlayerController.Stance.ATTACK)
	var when := UnarmedFighter.CHAIN_SECONDS_BY_MOVE[first] + ComboRhythm.PAUSE_SECONDS + 0.05
	for tick in roundi(when * 60.0):
		fighter.advance(1.0 / 60.0)
	fighter.request_attack(slash)
	fighter.advance(2.0 / 60.0)
	assert_eq(fighter.current_move(), last)
	assert_eq(CombatFeel.weight_of(fighter, false), CombatFeel.Weight.FINISHER)
	var target: Creature = _spawn(1.0)
	target.vitals.set_base_maximum(Vitals.Pool.HEALTH, 1000)
	fighter.advance(MoveTimes.STRIKE_SECONDS_BY_MOVE[last] + 0.01)
	assert_false(target.vitals.is_dead())
	assert_almost_eq(_remaining(_player), 0.110, 0.0001)
	assert_almost_eq(_remaining(target), 0.140, 0.0001)
	assert_eq(Engine.time_scale, 1.0)


## The stop holds the pose for one frame more than the blow: with every cut landing, the last of
## three was seen two frames after it had hurt.
func test_a_boss_whose_every_cut_lands_is_seen_on_the_clock_of_his_blow() -> void:
	var boss := Boss.new(&"boss_2")
	var leads: Array[float] = []
	boss.prey = _player
	boss.ground = func(_x: float, _z: float) -> float: return 0.0
	boss.position.z = 9.0
	_arena.add_child(boss)
	var poser: AnimationPlayer = boss.pose_player()
	poser.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	boss.landed.connect(
		func(_strike: Vector4) -> void:
			leads.append(poser.current_animation_position - boss._clock)
			HitFreeze.hold(boss, poser, 65)
	)
	boss._boss_body().arm(KnightArms.SWORD)
	boss._start_move(&"broken_vow")
	for frame in 400:
		if leads.size() == 3:
			break
		await get_tree().physics_frame
	assert_eq(leads.size(), 3)
	assert_almost_eq(leads[1], leads[0], 0.004)
	assert_almost_eq(leads[2], leads[0], 0.004)
