extends GutTest
## The three combos of the one-handed sword, the one with both hands on the hilt, and the cuts of
## both on the run, out of a dodge and held, on clips of their own (SwordFlow, written by
## tools_src/sword_flow.py): each combo starts in the guard or in the held end of the one before,
## each cut of it on the pose where the one before is held, the whole body cuts, a foot is always
## on the ground, and the blade goes through neither the ground nor the hero. In the clips they had
## before he floated five centimetres and cut his own left thigh, and with both hands he stood
## still and only his arms cut. In the game they are in test_sword_flow_in_game.gd and, those of no
## combo, in test_running_cut.gd; the edge of the blade, in test_blade_edge.gd.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOTH_HANDS: WeaponPoses.Hold = WeaponPoses.Hold.TWO_HAND
## The cuts of no combo.
const ALONE: Array[FighterMoves.Move] = [
	FighterMoves.Move.SLASH_RUNNING, FighterMoves.Move.SLASH_ROLL, FighterMoves.Move.SLASH_HEAVY
]
const GREAT_ALONE: Array[FighterMoves.Move] = [
	FighterMoves.Move.GREAT_RUNNING, FighterMoves.Move.GREAT_ROLL, FighterMoves.Move.GREAT_HEAVY
]
const SWORD: String = "espada_curta"
const GUARD: StringName = &"combat/Fight_Idle"
## Metres from the grip to the point of each length of blade.
const BLADES: Dictionary[String, float] = {SWORD: 0.7, "espada_renegada": 1.415}
const SAMPLE_SECONDS: float = 1.0 / 30.0
const SHOULDER_SWEEP_DEGREES: float = 70.0
const JOINT_METRES: float = 0.03
const SPINE_TOLERANCE_DEGREES: float = 3.0
## The body of the game is held this much higher than its clips (CharacterModel): the ground.
const GROUND: float = 0.015 - CharacterModel.SOLE_LIFT
const GROUNDED_HEIGHT: float = 0.06
const LEAST_POINT_HEIGHT: float = 0.05
## The hips come this much (m) under where they rest in every cut, and never go faster than this
## (m/s).
const DEEP: float = 0.15
const HIPS_SPEED: float = 4.0
## Body of the hero for the blade: from bone to bone, and how thick (m).
const PARTS: Array[Array] = [
	[&"Head", &"Head", 0.1],
	[&"spine_01", &"neck_01", 0.14],
	[&"thigh_l", &"calf_l", 0.075],
	[&"thigh_r", &"calf_r", 0.075],
	[&"calf_l", &"foot_l", 0.055],
	[&"calf_r", &"foot_r", 0.055],
	[&"lowerarm_l", &"hand_l", 0.045],
]
const BLADE_POINTS: int = 14
## The buckler never leaves the chest further than this (m).
const BUCKLER_REACH: float = 0.45
## With both hands on it: the left palm is this far down the hilt from the right one, and may be
## this far from there (m), its blade line this far from that of the hilt (degrees).
const HILT_SPACING: float = 0.0875
const MAX_HILT_GAP: float = 0.03
const MAX_HILT_DEGREES: float = 12.0
## A hand of a person bends no further than this on its forearm, and an arm turns no faster than
## this between two frames of 1/60 s (degrees).
const MAX_WRIST_DEGREES: float = 120.0
const MAX_ARM_TURN_DEGREES: float = 75.0
var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_every_clip_is_in_the_library() -> void:
	for clip in SwordFlow.every_clip():
		assert_true(_poser.has_clip(clip), clip)


func test_only_a_sword_cuts_with_them() -> void:
	var cut: FighterMoves.Moveset = FighterMoves.Moveset.CUT

	for hold: WeaponPoses.Hold in WeaponPoses.Hold.values():
		var clips: Dictionary = SwordFlow.move_clips(hold, SWORD, cut)

		assert_eq(not clips.is_empty(), SwordFlow.END_BY_HOLD.has(hold), "hold %d" % hold)

	for moveset: FighterMoves.Moveset in FighterMoves.Moveset.values():
		if moveset != cut:
			assert_eq(SwordFlow.move_clips(WeaponPoses.Hold.SHIELD, "machado_do_rei", moveset), {})

	assert_eq(SwordFlow.move_clips(WeaponPoses.Hold.SHIELD, "", cut), {}, "with an empty hand")


# The axe of a boss has a model that no item is called by: asked by its name, it was a sword.
func test_the_axe_of_a_boss_keeps_the_clips_of_an_axe() -> void:
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var inventory: Inventory
	var fighter: UnarmedFighter

	add_child_autofree(player)
	inventory = player.get_node(^"Inventory")
	fighter = player.get_node(^"UnarmedFighter")
	inventory.add_item(&"crownsplitter", 1)
	inventory.equip(&"crownsplitter")
	(player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	await wait_physics_frames(2)

	for move: FighterMoves.Move in SwordFlow.CLIP_BY_MOVE:
		assert_false(SwordFlow.has(fighter.animation_of(move)), fighter.animation_of(move))


func test_the_times_are_the_ones_of_the_blows(cut: Array = use_parameters(_cuts())) -> void:
	assert_almost_eq(
		_poser.length_of(cut[0]), MoveTimes.LENGTH_SECONDS_BY_MOVE[cut[1]], SAMPLE_SECONDS, cut[0]
	)


func test_each_cut_starts_where_the_one_before_is_held() -> void:
	for ends: Array in _ends():
		var routes: Array = _routes(ends[2])
		var held: Array = _held_end_of(routes[-1], ends)

		for route: Array in routes:
			_assert_starts_at(held, _link_of(route[0], ends))
			held = _guard(ends[2])

			for move: FighterMoves.Move in route:
				_assert_starts_at(held, _clip_of(move, ends))
				_poser.pose(_clip_of(move, ends), MoveTimes.CHAIN_SECONDS_BY_MOVE[move])
				held = _marks()


# From the chop into the turning cut, and at the end of the one that falls, they went 8 m/s.
func test_the_hips_go_as_hips_do(cut: Array = use_parameters(_cuts())) -> void:
	var fastest: float = 0.0
	var before: Vector3 = Vector3.INF

	for seconds in _poser.moments_of(cut[0]):
		_poser.pose(cut[0], seconds)

		if before.is_finite():
			fastest = maxf(fastest, _poser.bone_origin(&"pelvis").distance_to(before) * 60.0)

		before = _poser.bone_origin(&"pelvis")

	assert_lt(fastest, HIPS_SPEED, "%s: m/s of the hips" % cut[0])


func test_the_whole_body_cuts(cut: Array = use_parameters(_cuts())) -> void:
	var turns: Array[float] = []
	var hips: Array[float] = []
	var rest: float = _poser._skeleton.get_bone_global_rest(_bone(&"pelvis")).origin.y

	for seconds in _moments(MoveTimes.CHAIN_SECONDS_BY_MOVE[cut[1]]):
		var shoulders: Vector3
		var turn: float

		_poser.pose(cut[0], seconds)
		shoulders = _poser.bone_origin(&"upperarm_l") - _poser.bone_origin(&"upperarm_r")
		turn = rad_to_deg(atan2(shoulders.x, shoulders.z))
		turns.append(
			turn if turns.is_empty() else turns[-1] + wrapf(turn - turns[-1], -180.0, 180.0)
		)
		hips.append(_poser.bone_origin(&"pelvis").y)

	assert_gt(turns.max() - turns.min(), SHOULDER_SWEEP_DEGREES, "%s: shoulder line" % cut[0])
	assert_lt(hips.min(), rest - DEEP, "%s: metres of the hips" % cut[0])


# On the run both leave it between two strides, until the blow lands.
func test_a_foot_is_always_on_the_ground(cut: Array = use_parameters(_cuts())) -> void:
	var is_running: bool = FighterMoves.RUNNING_MOVES.has(cut[1])
	var from: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[cut[1]] if is_running else 0.0

	for seconds in _moments(_poser.length_of(cut[0])):
		var lower: float

		if seconds < from:
			continue

		_poser.pose(cut[0], seconds)
		lower = minf(_poser.bone_origin(&"ball_l").y, _poser.bone_origin(&"ball_r").y) - GROUND

		if lower > GROUNDED_HEIGHT or lower < -0.02:
			fail_test(
				"%s: the lower foot %.3f m off the ground at %.2f s" % [cut[0], lower, seconds]
			)

			return

	pass_test("%s stands" % cut[0])


func test_the_point_stays_over_the_ground(cut: Array = use_parameters(_cuts())) -> void:
	var lowest: float = INF

	for seconds in _moments(_poser.length_of(cut[0])):
		_poser.pose(cut[0], seconds)
		lowest = minf(lowest, _point_height(cut[2]))

	assert_gt(lowest, LEAST_POINT_HEIGHT, "%s: metres of the point" % cut[0])


# The ribbon of six of them starts with their sound, and of two keys at the same moment the track of
# the blow kept the last one: those cuts went through the air without it.
func test_every_cut_leaves_its_ribbon() -> void:
	var fighter: UnarmedFighter = UnarmedFighter.new()
	var arcs: Array[bool] = []

	add_child_autofree(fighter)
	fighter.arc_changed.connect(arcs.append)

	for cut: Array in _cuts():
		arcs.clear()
		fighter.clip_by_move.assign({cut[1]: cut[0]})
		fighter._start_move(UnarmedFighter.Attack.SLASH, cut[1])
		fighter.advance(MoveTimes.STRIKE_SECONDS_BY_MOVE[cut[1]])

		assert_eq(arcs, [true] as Array[bool], cut[0])

		fighter.cancel()


# Each cut in a row leans to a side of its own (StrikeShape), and any of them may fall on any cut.
func test_no_lean_puts_the_point_in_the_ground() -> void:
	for cut: Array in _cuts().filter(func(cut: Array) -> bool: return cut[3] == ""):
		var strike: float = MoveTimes.STRIKE_SECONDS_BY_MOVE[cut[1]]

		for slant in StrikeShape.SLANTS:
			var lowest: float = INF

			for seconds in _moments(MoveTimes.CHAIN_SECONDS_BY_MOVE[cut[1]]):
				var lean: float = StrikeShape.shape(seconds - strike, slant, false, false).z

				_poser.pose(cut[0], seconds)
				lean *= SwordFlow.lean_of(cut[0])
				StrikeShape.bend(_poser._skeleton, Vector3(0.0, 0.0, lean), StrikeShape.HEAD_SHARE)
				lowest = minf(lowest, _point_height(cut[2]))

			assert_gt(lowest, 0.0, "%s leaning %.2f: metres of the point" % [cut[0], slant])


func test_the_blade_goes_through_no_part_of_him(cut: Array = use_parameters(_cuts())) -> void:
	for seconds in _moments(_poser.length_of(cut[0])):
		_poser.pose(cut[0], seconds)

		for part in PARTS:
			var away: float = _blade_from(part, cut[2])

			if away < 0.0:
				fail_test("%s: %.3f m into %s at %.2f s" % [cut[0], away, part[0], seconds])

				return

	pass_test("%s is clear" % cut[0])


func test_the_blade_is_ahead_when_it_lands(cut: Array = use_parameters(_cuts())) -> void:
	_poser.pose(cut[0], MoveTimes.STRIKE_SECONDS_BY_MOVE[cut[1]])

	assert_gt(_poser.blade_direction().z, 0.5, "%s: the way of the blade" % cut[0])
	assert_gt(_poser.blade_point(cut[2]).z, 0.75, "%s: metres of the point ahead" % cut[0])


func test_the_buckler_stays_at_the_chest() -> void:
	for move: FighterMoves.Move in _moves(WeaponPoses.Hold.SHIELD):
		var clip: StringName = _clip_of(move, ["", 0.0, WeaponPoses.Hold.SHIELD])
		var furthest: float = 0.0

		for seconds in _moments(_poser.length_of(clip)):
			_poser.pose(clip, seconds)
			furthest = maxf(
				furthest, _poser.bone_origin(&"hand_l").distance_to(_poser.bone_origin(&"spine_03"))
			)

		assert_lt(furthest, BUCKLER_REACH, clip)


## Footwork steps for the lunge only with the feet the clip leaves on the ground.
func test_the_table_has_the_feet_each_clip_lifts() -> void:
	for cut: Array in _cuts().filter(func(cut: Array) -> bool: return cut[3] == ""):
		var lifted: Array = []

		for side: int in 2:
			var ball: StringName = Footwork.LEGS[side][3]
			var highest: float = 0.0

			for seconds in _moments(MoveTimes.STRIKE_SECONDS_BY_MOVE[cut[1]] + SAMPLE_SECONDS):
				_poser.pose(cut[0], seconds)
				highest = maxf(highest, _poser.bone_origin(ball).y - GROUND)

			if highest > 0.03:
				lifted.append(side)

		assert_eq(lifted, SwordFlow.steps_of(cut[0]), cut[0])


# Both strike: neither hand leaves the hilt, no wrist breaks and no arm spins about itself.
func test_both_hands_hold_and_strike(cut: Array = use_parameters(_cuts(BOTH_HANDS))) -> void:
	var widest: float = 0.0
	var tilted: float = 0.0
	var bent: float = 0.0
	var fastest: float = 0.0
	var before: Array[Basis] = []

	for seconds in _poser.moments_of(cut[0]):
		var arms: Array[Basis] = []
		var left: Transform3D

		_poser.pose(cut[0], seconds)
		left = _place(&"hand_l")
		widest = maxf(
			widest,
			_poser.blade_point(-HILT_SPACING).distance_to(left * WeaponHands.OFF_GRIP_OFFSET)
		)
		tilted = maxf(tilted, left.basis.z.angle_to(_poser.blade_direction()))

		for side: String in ["l", "r"]:
			var forearm: Transform3D = _place("lowerarm_" + side)
			var hand: Transform3D = _place("hand_" + side)

			bent = maxf(bent, hand.basis.y.angle_to(hand.origin - forearm.origin))
			arms.append_array([_place("upperarm_" + side).basis, forearm.basis, hand.basis])

		for index in before.size():
			var turn: Quaternion = (before[index].inverse() * arms[index]).get_rotation_quaternion()

			fastest = maxf(fastest, turn.get_angle())

		before = arms

	assert_lt(widest, MAX_HILT_GAP, "%s: metres of the left palm off the hilt" % cut[0])
	assert_lt(rad_to_deg(tilted), MAX_HILT_DEGREES, "%s: the left fist on the hilt" % cut[0])
	assert_lt(rad_to_deg(bent), MAX_WRIST_DEGREES, "%s: a wrist" % cut[0])
	assert_lt(rad_to_deg(fastest), MAX_ARM_TURN_DEGREES, "%s: an arm in a frame" % cut[0])


## How far (m) the blade is from the outside of that part of the body; below 0, inside.
func _blade_from(part: Array, length: float) -> float:
	var one: Vector3 = _poser.bone_origin(part[0])
	var two: Vector3 = _poser.bone_origin(part[1])
	var nearest: float = INF

	if part[0] == part[1]:
		two = one + _poser.bone_basis(part[0]) * Vector3(0.0, 0.17, 0.02)
		one += _poser.bone_basis(part[0]) * Vector3(0.0, 0.03, 0.03)

	for index in BLADE_POINTS:
		var at: Vector3 = _poser.blade_point(
			length * lerpf(0.12, 1.0, index / (BLADE_POINTS - 1.0))
		)
		var on: Vector3 = Geometry3D.get_closest_point_to_segment(at, one, two)

		nearest = minf(nearest, at.distance_to(on))

	return nearest - part[2]


## In the game, where the body is held higher than in its clips.
func _point_height(length: float) -> float:
	return _poser.blade_point(length).y + CharacterModel.SOLE_LIFT


## Every cut with every length, in every hold or in that one: its clip, its blow, how long its blade
## is and the end of its name that says the hold.
func _cuts(only: int = -1) -> Array:
	var cuts: Array = []

	for ends: Array in _ends():
		if only >= 0 and ends[2] != only:
			continue

		for move: FighterMoves.Move in _moves(ends[2]):
			var hold_end: String = ends[0].trim_suffix(SwordFlow.LONG_END)

			cuts.append([_clip_of(move, ends), move, ends[1], hold_end])

			if move in SwordFlow.FIRST_CUTS:
				cuts.append([_link_of(move, ends), move, ends[1], hold_end])

	return cuts


## The end of the names of each hold and length, that length and that hold.
func _ends() -> Array:
	var ends: Array = []

	for hold in SwordFlow.END_BY_HOLD:
		ends.append([SwordFlow.END_BY_HOLD[hold], BLADES[SWORD], hold])
		ends.append([SwordFlow.END_BY_HOLD[hold] + SwordFlow.LONG_END, BLADES.values()[1], hold])

	return ends


func _clip_of(move: FighterMoves.Move, ends: Array) -> StringName:
	return StringName(SwordFlow.PREFIX + SwordFlow.cuts_of(ends[2])[move] + ends[0])


## The clip of that first cut when it goes on from the combo before.
func _link_of(move: FighterMoves.Move, ends: Array) -> StringName:
	var clips: Dictionary[FighterMoves.Move, StringName] = {move: _clip_of(move, ends)}

	return SwordFlow.links_of(clips)[move]


func _routes(hold: WeaponPoses.Hold) -> Array:
	if hold == BOTH_HANDS:
		return [FighterMoves.GREAT_CHAIN_BY_MOVESET[FighterMoves.Moveset.CUT]]

	return FighterMoves.CUT_ROUTES


func _moves(hold: WeaponPoses.Hold) -> Array:
	var moves: Array = GREAT_ALONE if hold == BOTH_HANDS else ALONE

	return _routes(hold).reduce(
		func(all: Array, route: Array) -> Array: return all + route, moves.duplicate()
	)


## The pose where the last cut of that route is held.
func _held_end_of(route: Array, ends: Array) -> Array:
	_poser.pose(_clip_of(route[-1], ends), MoveTimes.CHAIN_SECONDS_BY_MOVE[route[-1]])

	return _marks()


## The pose of the guard in that hold; its clip stands higher in the skeleton (SoleLevel).
func _guard(hold: WeaponPoses.Hold) -> Array:
	var down: Vector3 = Vector3.DOWN * CharacterModel.SOLE_LIFT

	_poser.pose(WeaponPoses.stance_clip(hold, GUARD), 0.0)

	return [
		_turn(&"spine_03"),
		_poser.bone_origin(&"pelvis") + down,
		_poser.bone_origin(&"hand_r") + down
	]


## The turn of the chest, and where the hips and the sword hand are.
func _marks() -> Array:
	return [_turn(&"spine_03"), _poser.bone_origin(&"pelvis"), _poser.bone_origin(&"hand_r")]


func _assert_starts_at(marks: Array, clip: StringName) -> void:
	_poser.pose(clip, 0.0)

	assert_lt(rad_to_deg(_turn(&"spine_03").angle_to(marks[0])), SPINE_TOLERANCE_DEGREES, clip)
	assert_lt(_poser.bone_origin(&"pelvis").distance_to(marks[1]), JOINT_METRES, clip)
	assert_lt(_poser.bone_origin(&"hand_r").distance_to(marks[2]), JOINT_METRES, clip)


func _moments(last: float) -> Array:
	return range(ceili(last / SAMPLE_SECONDS)).map(
		func(index: int) -> float: return index * SAMPLE_SECONDS
	)


func _bone(bone: StringName) -> int:
	return _poser._skeleton.find_bone(bone)


func _turn(bone: StringName) -> Quaternion:
	return _poser.bone_basis(bone).get_rotation_quaternion()


func _place(bone: StringName) -> Transform3D:
	return Transform3D(_poser.bone_basis(bone), _poser.bone_origin(bone))
