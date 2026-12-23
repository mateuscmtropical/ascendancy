extends GutTest
## The blows of both weapons at once and of the left one alone, wired to their own clips
## (tools_src/dual_moves.py): each moveset has its combo, its held blow and the ones out of a sprint
## and out of a roll; the times are the clips', and two weapons give per second what one gives.

# gdlint: disable=constant-name
const Attack = UnarmedFighter.Attack
const Move = FighterMoves.Move
const Moveset = FighterMoves.Moveset
const Grip = MovesetBlows.Grip
# gdlint: enable=constant-name
const HANDS: Array[StringName] = [WeaponHands.MAIN_BONE, WeaponHands.OFF_BONE]
const FOREARMS: Array[StringName] = [&"lowerarm_r", &"lowerarm_l"]
## Metres a hand may jump from one blow of the combo to the next.
const JOIN_TOLERANCE: float = 0.02
## The limit of test_wrist_snap, in a sixtieth of a second.
const MAX_TURN_DEGREES: float = 80.0
## Where a hand is at the strike: ahead of the pelvis (m).
const MIN_AHEAD: float = 0.2
## Metres the waiting left hand may drift from where the guard has it, seen from the chest: behind
## the buckler's clips it crossed 31 cm. It waits beside the ribs, 23 to 24 cm from the guard, still.
const MAX_LEFT_DRIFT: float = 0.25
## How far the energy a second of two weapons may be from that of one (Claude's number).
const ENERGY_TOLERANCE: float = 0.06

var _fighter: UnarmedFighter
var _poser: MeleePoser
var _started: Array[FighterMoves.Move] = []


func before_each() -> void:
	_fighter = UnarmedFighter.new()
	add_child_autofree(_fighter)
	_poser = MeleePoser.new()
	add_child_autofree(_poser)
	_started.clear()
	_fighter.move_started.connect(_started.append)


func test_both_weapons_play_the_whole_combo_of_their_moveset(
	moveset: FighterMoves.Moveset = use_parameters(FighterMoves.TWIN_CHAIN_BY_MOVESET.keys())
) -> void:
	var chain: Array = FighterMoves.TWIN_CHAIN_BY_MOVESET[moveset]

	_fighter.weapon.moveset = moveset
	_fighter.request_attack(Attack.TWIN)

	for step in chain.size() - 1:
		_fighter.request_attack(Attack.TWIN)
		_fighter.advance(FighterMoves.CHAIN_SECONDS_BY_MOVE[_fighter.current_move()])

	assert_eq(_started, chain)


func test_both_weapons_hold_and_roll_their_own_blow(
	moveset: FighterMoves.Moveset = use_parameters(MovesetBlows.TWIN_HEAVY.keys())
) -> void:
	_fighter.weapon.moveset = moveset
	_fighter.is_rolling = true
	_fighter.is_slash_held = true
	_fighter.request_attack(Attack.TWIN)
	_fighter.is_rolling = false
	_fighter.advance(0.1)
	_fighter.advance(0.1)

	assert_eq(_started, [MovesetBlows.TWIN_ROLL[moveset], MovesetBlows.TWIN_HEAVY[moveset]])
	assert_true(_fighter.holds_feet())


func test_every_blow_of_both_has_a_clip_of_both_as_long_as_its_row() -> void:
	for move in _twin_moves():
		var clip: StringName = FighterMoves.ANIMATION_BY_MOVE[move]

		assert_string_starts_with(String(clip), "melee/Twin_")
		_assert_length(move, clip)


## Every blow of the one-handed tables has its clip on the left, with the times of the right one.
func test_the_left_weapon_alone_strikes_with_its_own_clips() -> void:
	for move in _moves_of(Grip.ONE_HAND):
		var clip: StringName

		_fighter.cancel()
		_fighter._start_move(Attack.OFF_SLASH, move)
		clip = _fighter.animation_of(move)
		assert_string_ends_with(String(clip), "_Off")
		_assert_length(move, clip)

		_fighter.cancel()
		_fighter._start_move(Attack.SLASH, move)
		assert_eq(_fighter.animation_of(move), FighterMoves.ANIMATION_BY_MOVE[move])


## And the right one alone, with another weapon on the left: the buckler's clips hid the left fist
## before the chest and brought it back at every blow.
func test_the_right_weapon_alone_strikes_with_the_left_one_waiting() -> void:
	_fighter.clip_by_move = WeaponPoses.move_clips(WeaponPoses.Hold.DUAL)

	for move in _moves_of(Grip.ONE_HAND):
		var clip: StringName

		_fighter.cancel()
		_fighter._start_move(Attack.SLASH, move)
		clip = _fighter.animation_of(move)
		assert_string_ends_with(String(clip), "_Dual")
		_assert_length(move, clip)
		assert_lt(_left_drift(clip), MAX_LEFT_DRIFT, "%s" % clip)


func test_each_blow_of_the_combo_starts_where_the_one_before_it_stopped(
	chain: Array = use_parameters(FighterMoves.TWIN_CHAIN_BY_MOVESET.values())
) -> void:
	for step in chain.size() - 1:
		var from: Array = _hands_at(chain[step], FighterMoves.CHAIN_SECONDS_BY_MOVE)
		var to: Array

		_poser.pose(FighterMoves.ANIMATION_BY_MOVE[chain[step + 1]], 0.0)
		to = HANDS.map(_poser.bone_origin)

		assert_almost_eq(from[0], to[0], Vector3.ONE * JOIN_TOLERANCE, "right, %d" % step)
		assert_almost_eq(from[1], to[1], Vector3.ONE * JOIN_TOLERANCE, "left, %d" % step)


func test_both_hands_are_ahead_of_the_body_at_the_strike() -> void:
	for move in _twin_moves():
		var hands: Array = _hands_at(move, FighterMoves.STRIKE_SECONDS_BY_MOVE)
		var hips: Vector3 = _poser.bone_origin(&"pelvis")

		assert_gt(hands[0].z - hips.z, MIN_AHEAD, "%s, right" % Move.keys()[move])
		assert_gt(hands[1].z - hips.z, MIN_AHEAD, "%s, left" % Move.keys()[move])


func test_no_forearm_snaps_in_a_blow_of_two_weapons() -> void:
	var clips: Array = _twin_moves().map(
		func(move: FighterMoves.Move) -> StringName: return FighterMoves.ANIMATION_BY_MOVE[move]
	)

	clips += FighterMoves.OFF_ANIMATION_BY_MOVE.values()
	clips += WeaponPoses.move_clips(WeaponPoses.Hold.DUAL).values()

	for clip: StringName in clips:
		assert_lt(_worst_turn(clip, FOREARMS[0]), MAX_TURN_DEGREES, "%s, right" % clip)
		assert_lt(_worst_turn(clip, FOREARMS[1]), MAX_TURN_DEGREES, "%s, left" % clip)


## Two weapons have no shield; what they give for it is reach across and both blades, not damage.
func test_two_weapons_give_a_second_what_one_gives(
	moveset: FighterMoves.Moveset = use_parameters(FighterMoves.TWIN_CHAIN_BY_MOVESET.keys())
) -> void:
	for blows: Dictionary in [
		MovesetBlows.CHAIN_BY_GRIP, MovesetBlows.HEAVY_BY_GRIP, MovesetBlows.RUNNING_BY_GRIP
	]:
		var one: float = _energy_a_second(blows[Grip.ONE_HAND][moveset])
		var both: float = _energy_a_second(blows[Grip.TWIN][moveset])

		assert_almost_eq(both / one, 1.0, ENERGY_TOLERANCE, str(blows[Grip.TWIN][moveset]))


## A boar breaks at the second blow if the two add up to 96: two swords did it and one did not, and
## two boars took 5% of the health instead of 34%.
func test_the_first_two_blows_of_two_swords_are_no_stronger_than_those_of_one() -> void:
	var first_two: Callable = func(chain: Array) -> float:
		return FighterMoves.ENERGY_BY_MOVE[chain[0]] + FighterMoves.ENERGY_BY_MOVE[chain[1]]

	assert_lte(
		first_two.call(FighterMoves.TWIN_CHAIN_BY_MOVESET[Moveset.CUT]),
		first_two.call(FighterMoves.CHAIN_BY_MOVESET[Moveset.CUT])
	)


func test_standing_with_two_weapons_is_their_own_guard() -> void:
	for stance: StringName in [&"combat/Fight_Idle", &"ual1/Idle"]:
		assert_eq(WeaponPoses.stance_clip(WeaponPoses.Hold.DUAL, stance), &"melee/Dual_Idle")


func _twin_moves() -> Array:
	return _moves_of(Grip.TWIN)


## Every move of the tables of a grip, once.
func _moves_of(grip: MovesetBlows.Grip) -> Array:
	var moves: Array = []

	for chain: Array in MovesetBlows.CHAIN_BY_GRIP[grip].values():
		moves.append_array(chain)

	moves.append_array(MovesetBlows.HEAVY_BY_GRIP[grip].values())
	moves.append_array(MovesetBlows.ROLL_BY_GRIP[grip].values())
	moves.append_array(MovesetBlows.RUNNING_BY_GRIP[grip].values())

	return moves.reduce(
		func(kept: Array, move: FighterMoves.Move) -> Array:
			return kept if kept.has(move) else kept + [move],
		[]
	)


func _assert_length(move: FighterMoves.Move, clip: StringName) -> void:
	assert_true(_poser.has_clip(clip), "%s" % clip)
	assert_almost_eq(
		_poser.length_of(clip), FighterMoves.LENGTH_SECONDS_BY_MOVE[move], 0.01, "%s" % clip
	)


func _hands_at(move: FighterMoves.Move, seconds_by_move: Dictionary) -> Array:
	_poser.pose(FighterMoves.ANIMATION_BY_MOVE[move], seconds_by_move[move])

	return HANDS.map(_poser.bone_origin)


## The furthest the left hand gets from its place in the guard, both measured from the chest.
func _left_drift(clip: StringName) -> float:
	var from_the_chest: Callable = func(moment: float, of: StringName) -> Vector3:
		_poser.pose(of, moment)

		return (
			_poser.bone_basis(&"spine_03").inverse()
			* (_poser.bone_origin(WeaponHands.OFF_BONE) - _poser.bone_origin(&"spine_03"))
		)
	var home: Vector3 = from_the_chest.call(0.0, &"melee/Dual_Idle")

	return _poser.moments_of(clip).map(from_the_chest.bind(clip)).map(home.distance_to).max()


## Of one blow or of a combo.
func _energy_a_second(blows: Variant) -> float:
	var moves: Array = blows if blows is Array else [blows]
	var energy: float = 0.0
	var seconds: float = 0.0

	for move: FighterMoves.Move in moves:
		energy += FighterMoves.ENERGY_BY_MOVE[move]
		seconds += FighterMoves.CHAIN_SECONDS_BY_MOVE[move]

	return energy / seconds


## The furthest a forearm turns within a frame, in degrees.
func _worst_turn(clip: StringName, forearm: StringName) -> float:
	var animation: Animation = MeleePoser.MELEE_LIBRARY.get_animation(clip.trim_prefix("melee/"))
	var is_turn_of_forearm: Callable = func(index: int) -> bool:
		return (
			animation.track_get_path(index).get_concatenated_subnames() == forearm
			and animation.track_get_type(index) == Animation.TYPE_ROTATION_3D
		)
	var track: int = range(animation.get_track_count()).filter(is_turn_of_forearm)[0]
	var turn_at: Callable = func(moment: float) -> float:
		var next: float = moment + MeleePoser.SAMPLE_SECONDS
		var from: Quaternion = animation.rotation_track_interpolate(track, moment)

		return rad_to_deg(from.angle_to(animation.rotation_track_interpolate(track, next)))

	return _poser.moments_of(clip).map(turn_at).max()
