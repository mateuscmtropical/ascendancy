extends GutTest
## The blows of two weapons of a kind struck together (TwinFlow, written by tools_src/twin_flow.py),
## after the power stance of Elden Ring: each kind of weapon has its own, each blow goes on with the
## swing of the one before it, both blades go through the cut with an edge ahead, the whole body
## strikes, and neither blade goes through him or the ground. The clips they had before stood him
## still at the end of every blow, and only the arms crossed and opened (the owner, 2027-01-01).
## That an edge leads each blade is in test_blade_edge.gd.

# gdlint: disable=constant-name
const Move = FighterMoves.Move
const Moveset = FighterMoves.Moveset
const AttackWindows = preload("res://features/combat/attack_windows.gd")
# gdlint: enable=constant-name
const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const FISTS: Array[StringName] = [WeaponHands.MAIN_BONE, WeaponHands.OFF_BONE]
const FOREARMS: Array[StringName] = [&"lowerarm_r", &"lowerarm_l"]
const GUARD: StringName = &"combat/Fight_Idle"
## Metres from the grip to the point of the longest of each kind, and of those worn on the back.
const LENGTHS: Dictionary[FighterMoves.Moveset, float] = {
	Moveset.CUT: 0.97,
	Moveset.THRUST: 1.28,
	Moveset.SMASH: 0.55,
	Moveset.STAB: 0.34,
	Moveset.CLUB: 0.61,
}
const LONG: float = 1.415
## And what a spear has behind it.
const SHAFT: float = 0.8
const SAMPLE_SECONDS: float = 1.0 / 30.0
## Metres between the joints of the end of a clip and the start of the next, and degrees.
const JOINT_METRES: float = 0.03
const SPINE_DEGREES: float = 3.0
## In the first tenth of a second of a blow that follows another each hand goes on this far (m).
const CARRIED_ON: float = 0.15
## The height of the lower foot standing (SoleLevel.HOUSE_BALL), and how far it may leave it.
const GROUND: float = 0.015
const GROUNDED: float = 0.05
const LEAST_POINT_HEIGHT: float = 0.02
## The hips come this much (m) under where they rest in every blow, and go no faster (m/s).
const DEEP: float = 0.15
const HIPS_SPEED: float = 4.5
## Degrees a hand bends on its forearm, and an arm turns in a 60th of a second.
const MAX_WRIST: float = 90.0
const MAX_TURN: float = 80.0
## In its first tenth of a second a blow asked late takes the hips no lower (m) than the first blow
## of a chain does as it winds up: 12 cm, the daggers'.
const WIND_UP: float = 0.13
## He comes down from a leap in these: both feet leave the ground.
const LEAPS: Array[FighterMoves.Move] = [Move.TWIN_QUAKE]

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_every_clip_is_in_the_library() -> void:
	for clip in TwinFlow.every_clip():
		assert_true(_poser.has_clip(clip), clip)


func test_every_blow_of_a_kind_has_its_own_clip() -> void:
	var seen: Array[StringName] = []

	for moveset: Moveset in Moveset.values():
		var clips: Dictionary = TwinFlow.move_clips(moveset)

		for move: Move in _moves(moveset):
			assert_true(clips.has(move), "%d, %s" % [moveset, Move.keys()[move]])
			assert_false(seen.has(clips[move]), "%s is of another kind too" % clips[move])
			seen.append(clips[move])

		assert_eq(clips.size(), _moves(moveset).size(), "no clip that nobody asks for")


func test_the_times_are_the_ones_of_the_blows(blow: Array = use_parameters(_blows())) -> void:
	assert_almost_eq(
		_poser.length_of(blow[0]), MoveTimes.LENGTH_SECONDS_BY_MOVE[blow[1]], 0.01, blow[0]
	)


## The next one may come as soon as AttackWindows lets it: there he is in the middle of the swing,
## and it has to go on, not start from a pose.
func test_each_blow_goes_on_with_the_swing_of_the_one_before(
	kind: Array = use_parameters(_kinds())
) -> void:
	var clips: Dictionary[FighterMoves.Move, StringName] = TwinFlow.move_clips(kind[0], kind[1])
	var chain: Array = FighterMoves.TWIN_CHAIN_BY_MOVESET[kind[0]]
	var next: Array = chain.slice(1).map(func(move: Move) -> StringName: return clips[move])
	var recovery: float = AttackWindows.new().combo_recovery_seconds

	_poser.pose(_guard_of(kind[0]), 0.0)
	_assert_starts_at(_marks(), clips[chain[0]])
	next.append(TwinFlow.linked(clips[chain[0]]))

	for index in chain.size():
		var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[chain[index]]

		_poser.pose(clips[chain[index]], strike + recovery)
		_assert_starts_at(_marks(), next[index])

		for hand: int in 2:
			assert_gt(
				_way_of(FISTS[hand], next[index], 0.1),
				CARRIED_ON,
				"%s: metres hand %d goes on" % [next[index], hand]
			)


## Asked when he is already back, he winds up from where he stands: in the clip that starts in the
## swing of the blow before it, he dropped 30 cm into that swing first.
func test_a_blow_asked_late_starts_in_the_guard(kind: Array = use_parameters(_kinds())) -> void:
	var clips: Dictionary[FighterMoves.Move, StringName] = TwinFlow.move_clips(kind[0], kind[1])
	var guard: Array

	_poser.pose(_guard_of(kind[0]), 0.0)
	guard = _marks()

	for move: Move in FighterMoves.TWIN_CHAIN_BY_MOVESET[kind[0]].slice(1):
		var clip: StringName = TwinFlow.anew(clips[move])

		assert_ne(clip, clips[move])
		_assert_starts_at(guard, clip)

		for seconds in _moments(0.1):
			_poser.pose(clip, seconds)
			assert_gt(
				_poser.bone_origin(&"pelvis").y,
				guard[3].y - WIND_UP,
				"%s at %.2f s" % [clip, seconds]
			)


## The button held down makes the light blow, already on its way, the heavy one: out of the guard
## he would wind up twice.
func test_a_held_blow_goes_on_from_the_light_one(kind: Array = use_parameters(_kinds())) -> void:
	var clips: Dictionary[FighterMoves.Move, StringName] = TwinFlow.move_clips(kind[0], kind[1])
	var light: Move = FighterMoves.TWIN_CHAIN_BY_MOVESET[kind[0]][0]
	var heavy: Move = MovesetBlows.HEAVY_BY_GRIP[MovesetBlows.Grip.TWIN][kind[0]]

	_poser.pose(clips[light], UnarmedFighter.HEAVY_HOLD_SECONDS)
	_assert_starts_at(_marks(), clips[heavy])


func test_the_clip_goes_by_where_the_blow_finds_him() -> void:
	var fighter: UnarmedFighter = UnarmedFighter.new()
	var chain: Array = FighterMoves.TWIN_CHAIN_BY_MOVESET[Moveset.CUT]
	var in_the_swing: Array = chain.map(
		func(move: Move) -> float: return MoveTimes.STRIKE_SECONDS_BY_MOVE[move] + 0.1
	)

	add_child_autofree(fighter)
	fighter.request_attack(UnarmedFighter.Attack.TWIN)
	assert_eq(fighter.animation_of(chain[0]), &"twin_flow/Fall")
	assert_eq(_clip_after(fighter, in_the_swing[0]), &"twin_flow/Part")
	assert_eq(
		_clip_after(fighter, MoveTimes.CHAIN_SECONDS_BY_MOVE[chain[1]] + 0.25),
		&"twin_flow/Scythe_Anew",
		"on his way home"
	)
	assert_eq(_clip_after(fighter, in_the_swing[2]), &"twin_flow/Wheel")
	assert_eq(_clip_after(fighter, in_the_swing[3]), &"twin_flow/Fall_On")
	assert_eq(
		_clip_after(fighter, MoveTimes.LENGTH_SECONDS_BY_MOVE[chain[0]] + 0.1),
		&"twin_flow/Wheel_Anew",
		"the last one at once, after a pause"
	)


func test_the_last_blow_ends_in_the_gesture_of_its_weapons(
	kind: Array = use_parameters(_kinds())
) -> void:
	var clips: Dictionary[FighterMoves.Move, StringName] = TwinFlow.move_clips(kind[0], kind[1])
	var last: StringName = clips[FighterMoves.TWIN_CHAIN_BY_MOVESET[kind[0]].back()]
	var finish: Array = TwinFlow.finish_of(last)
	var held: Array

	_poser.pose(last, finish[0])
	held = _marks()
	_assert_starts_at(held, finish[1])
	_assert_ends_in_the_guard(finish[1], kind[0])


func test_every_blow_comes_home_to_the_guard(blow: Array = use_parameters(_blows())) -> void:
	_assert_ends_in_the_guard(blow[0], blow[2])


func test_the_whole_body_strikes(blow: Array = use_parameters(_blows())) -> void:
	var rest: float = _poser._skeleton.get_bone_global_rest(_bone(&"pelvis")).origin.y
	var hips: Array[float] = []
	var fastest: float = 0.0
	var before: Vector3 = Vector3.INF

	for seconds in _poser.moments_of(blow[0]):
		var pelvis: Vector3

		_poser.pose(blow[0], seconds)
		pelvis = _poser.bone_origin(&"pelvis")
		hips.append(pelvis.y)

		if before.is_finite():
			fastest = maxf(fastest, pelvis.distance_to(before) * 60.0)

		before = pelvis

	assert_lt(hips.min(), rest - DEEP, "%s: metres of the hips" % blow[0])
	assert_lt(fastest, HIPS_SPEED, "%s: m/s of the hips" % blow[0])


# On the run and in a leap both leave it, until the blow lands.
func test_a_foot_is_always_on_the_ground(blow: Array = use_parameters(_blows())) -> void:
	var flies: bool = FighterMoves.RUNNING_MOVES.has(blow[1]) or LEAPS.has(blow[1])
	var from: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[blow[1]] if flies else 0.0

	for seconds in _moments(_poser.length_of(blow[0])):
		var feet: Array[float] = []

		_poser.pose(blow[0], seconds)

		for ball: StringName in [&"ball_l", &"ball_r"]:
			feet.append(_poser.bone_origin(ball).y - GROUND)

		if feet.min() < -0.02 or (seconds >= from and feet.min() > GROUNDED):
			fail_test("%s at %.2f s: the lower foot at %.3f m" % [blow[0], seconds, feet.min()])

			return

	pass_test("%s stands" % blow[0])


func test_the_blades_touch_neither_him_nor_the_ground(
	blow: Array = use_parameters(_blows())
) -> void:
	var nearest: float = INF
	var lowest: float = INF
	var where: String = ""

	for seconds in _moments(_poser.length_of(blow[0])):
		_poser.pose(blow[0], seconds)

		for fist in FISTS:
			_poser.hand = fist
			lowest = minf(lowest, _poser.blade_point(blow[3]).y)

			for part: Array in _parts_for(fist):
				var away: float = _poser.blade_from(part, blow[3])

				if blow[2] == Moveset.THRUST:
					away = minf(away, _poser.blade_from(part, -SHAFT))

				if away < nearest:
					nearest = away
					where = "%s, %s at %.2f s" % [fist, part[0], seconds]

	assert_gt(nearest, 0.0, "%s: metres from him (%s)" % [blow[0], where])
	assert_gt(lowest, LEAST_POINT_HEIGHT, "%s: metres from the ground" % blow[0])


# Each cut in a row leans to a side of its own (StrikeShape), and any of them may fall on any blow.
func test_no_lean_puts_a_point_in_the_ground() -> void:
	for blow: Array in _blows():
		var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[blow[1]]

		for slant: float in [StrikeShape.SLANTS.min(), StrikeShape.SLANTS.max()]:
			var lowest: float = INF

			for seconds in _moments(MoveTimes.CHAIN_SECONDS_BY_MOVE[blow[1]]):
				var lean: float = StrikeShape.shape(seconds - strike, slant, false, false).z

				_poser.pose(blow[0], seconds)
				lean *= TwinFlow.lean_of(blow[0])
				StrikeShape.bend(_poser._skeleton, Vector3(0.0, 0.0, lean), StrikeShape.HEAD_SHARE)

				for fist in FISTS:
					_poser.hand = fist
					lowest = minf(lowest, _poser.blade_point(blow[3]).y)

			assert_gt(lowest, -0.02, "%s leaning %.2f: metres of a point" % [blow[0], slant])


func test_no_wrist_breaks_and_no_arm_spins(blow: Array = use_parameters(_blows())) -> void:
	var bent: float = 0.0
	var fastest: float = 0.0
	var before: Array[Basis] = []

	for seconds in _poser.moments_of(blow[0]):
		var arms: Array[Basis] = []

		_poser.pose(blow[0], seconds)

		for side: int in 2:
			var hand: Basis = _poser.bone_basis(FISTS[side])
			var along: Vector3 = (
				_poser.bone_origin(FISTS[side]) - _poser.bone_origin(FOREARMS[side])
			)

			bent = maxf(bent, hand.y.angle_to(along))
			arms.append(_poser.bone_basis(FOREARMS[side]))

		for side: int in before.size():
			var turn: Quaternion = (before[side].inverse() * arms[side]).get_rotation_quaternion()

			fastest = maxf(fastest, turn.get_angle())

		before = arms

	assert_lt(rad_to_deg(bent), MAX_WRIST, "%s: a wrist" % blow[0])
	assert_lt(rad_to_deg(fastest), MAX_TURN, "%s: a forearm in a frame" % blow[0])


## Footwork steps for the lunge only with the feet the clip leaves on the ground.
func test_the_table_has_the_feet_each_clip_lifts() -> void:
	for blow: Array in _blows():
		var lifted: Array = []

		for side: int in 2:
			var highest: float = 0.0

			for seconds in _moments(MoveTimes.STRIKE_SECONDS_BY_MOVE[blow[1]] + SAMPLE_SECONDS):
				_poser.pose(blow[0], seconds)
				highest = maxf(highest, _poser.bone_origin(Footwork.LEGS[side][3]).y - GROUND)

			if highest > 0.03:
				lifted.append(side)

		assert_eq(lifted, TwinFlow.steps_of(blow[0]), blow[0])


## What each pair plays in the game, and that the right button goes through it: HandGear tells the
## fighter by what the Inventory has in each hand.
func test_each_pair_has_the_clips_of_its_kind() -> void:
	var pairs: Dictionary = {
		[&"espada_curta", &"espada_longa"]: &"twin_flow/Fall",
		[&"espada_curta", &"oathbreaker"]: &"twin_flow/Fall_Long",
		[&"lanca", &"lanca"]: &"twin_flow/Spit",
		[&"machado", &"maca"]: &"twin_flow/Hew",
		[&"adaga", &"adaga"]: &"twin_flow/Lash",
		[&"clava", &"clava"]: &"twin_flow/Fell",
	}

	for pair: Array in pairs:
		var move: FighterMoves.Move
		var fighter: UnarmedFighter = await _fighter_with(pair)

		fighter.request_attack(UnarmedFighter.Attack.TWIN)
		move = fighter.current_move()

		assert_eq(fighter.animation_of(move), pairs[pair], str(pair))


## The clip of the blow asked that long (s) after the one of now started.
func _clip_after(fighter: UnarmedFighter, seconds: float) -> StringName:
	for step in ceili(seconds / MeleePoser.SAMPLE_SECONDS) + 1:
		fighter.advance(MeleePoser.SAMPLE_SECONDS)

	fighter.request_attack(UnarmedFighter.Attack.TWIN)
	fighter.advance(MeleePoser.SAMPLE_SECONDS)

	return fighter.animation_of(fighter.current_move())


## A hero with a weapon in each hand.
func _fighter_with(pair: Array) -> UnarmedFighter:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var inventory: Inventory = player.get_node(^"Inventory")

	add_child_autofree(player)

	for item: StringName in pair:
		inventory.add_item(item, 1)

	inventory.equip(pair[0])
	inventory.equip(pair[1], ItemCatalog.Slot.OFF_HAND)
	(player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	await wait_physics_frames(2)

	return player.get_node(^"UnarmedFighter")


## Every kind of pair: its moveset, and whether one of them is a sword of the back.
func _kinds() -> Array:
	return (
		Moveset.values().map(func(moveset: Moveset) -> Array: return [moveset, false])
		+ [[Moveset.CUT, true]]
	)


func _moves(moveset: Moveset) -> Array:
	return (
		FighterMoves.TWIN_CHAIN_BY_MOVESET[moveset]
		+ [
			MovesetBlows.TWIN_HEAVY[moveset],
			MovesetBlows.TWIN_RUNNING[moveset],
			MovesetBlows.TWIN_ROLL[moveset],
		]
	)


## Every blow of every kind, out of the guard, of the blow before it and of another combo: its clip,
## its move, its moveset and how long its blades are.
func _blows() -> Array:
	var blows: Array = []

	for kind: Array in _kinds():
		var clips: Dictionary[FighterMoves.Move, StringName] = TwinFlow.move_clips(kind[0], kind[1])
		var length: float = LONG if kind[1] else LENGTHS[kind[0]]

		for move in clips:
			for clip in TwinFlow.ways_into(clips[move]):
				blows.append([clip, move, kind[0], length])

	return blows


func _guard_of(moveset: Moveset) -> StringName:
	return TwinPoses.stance_clip(GUARD, TwinPoses.ending(moveset, moveset))


## How far (m) that fist goes in the first seconds of that clip.
func _way_of(fist: StringName, clip: StringName, seconds: float) -> float:
	var way: float = 0.0
	var before: Vector3

	_poser.pose(clip, 0.0)
	before = _poser.bone_origin(fist)

	for index: int in range(1, roundi(seconds / MeleePoser.SAMPLE_SECONDS) + 1):
		_poser.pose(clip, index * MeleePoser.SAMPLE_SECONDS)
		way += before.distance_to(_poser.bone_origin(fist))
		before = _poser.bone_origin(fist)

	return way


## The turn of the chest, and where both hands and the hips are.
func _marks() -> Array:
	return [
		_poser.bone_basis(&"spine_03").get_rotation_quaternion(),
		_poser.bone_origin(FISTS[0]),
		_poser.bone_origin(FISTS[1]),
		_poser.bone_origin(&"pelvis"),
	]


func _assert_starts_at(marks: Array, clip: StringName) -> void:
	_poser.pose(clip, 0.0)
	_assert_same(marks, _marks(), "%s starts" % clip)


func _assert_ends_in_the_guard(clip: StringName, moveset: Moveset) -> void:
	var ends: Array

	_poser.pose(clip, _poser.length_of(clip))
	ends = _marks()
	_poser.pose(_guard_of(moveset), 0.0)
	_assert_same(_marks(), ends, "%s ends" % clip)


func _assert_same(one: Array, other: Array, what: String) -> void:
	assert_lt(rad_to_deg(one[0].angle_to(other[0])), SPINE_DEGREES, what)

	for index: int in range(1, one.size()):
		assert_lt(one[index].distance_to(other[index]), JOINT_METRES, "%s, %d" % [what, index])


func _bone(bone: StringName) -> int:
	return _poser._skeleton.find_bone(bone)


func _moments(last: float) -> Array:
	return range(floori(last / SAMPLE_SECONDS) + 1).map(
		func(index: int) -> float: return index * SAMPLE_SECONDS
	)


## His body, as the weapon of that hand may go through it: all but its own arm.
func _parts_for(fist: StringName) -> Array:
	var parts: Array = MeleePoser.PARTS.slice(0, -1)
	var other: int = 1 - FISTS.find(fist)

	parts.append([FOREARMS[other], FISTS[other], 0.045])

	return parts
