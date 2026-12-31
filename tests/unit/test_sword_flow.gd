extends GutTest
## The three combos of the one-handed sword, and its cuts on the run, out of a dodge and held, on
## clips of their own (SwordFlow, written by tools_src/sword_flow.py): each cut of a combo starts on
## the pose where the one before is held, the whole body cuts, a foot is always on the ground, and
## the blade goes through neither the ground nor the hero. In the clips they had before he floated
## five centimetres and cut his own left thigh. The feet of the last three in the game are in
## test_running_cut.gd.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
## The cuts of no combo.
const ALONE: Array[FighterMoves.Move] = [
	FighterMoves.Move.SLASH_RUNNING, FighterMoves.Move.SLASH_ROLL, FighterMoves.Move.SLASH_HEAVY
]
const SWORD: String = "espada_curta"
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
## The hips come this much (m) under where they rest in every cut.
const DEEP: float = 0.15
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
## In the game: presses this many frames apart for the three combos, and what a foot that stands may
## slide in one frame (m).
const PRESS_FRAMES: int = 10
const COMBO_FRAMES: int = 330
const MAX_SLIP: float = 0.03
const MAX_LOWER_FOOT: float = 0.1
## Between two cuts, for a couple of frames, the pose is a mix of both and a toe dips this much (m).
const MAX_BURIED: float = 0.06

var _poser: MeleePoser
var _lower_foot: Array[float] = []
var _slips: Array[float] = []
var _last_toes: Array[Vector3] = [Vector3.INF, Vector3.INF]


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)
	_lower_foot.clear()
	_slips.clear()
	_last_toes = [Vector3.INF, Vector3.INF]


func test_every_clip_is_in_the_library() -> void:
	for clip in SwordFlow.every_clip():
		assert_true(_poser.has_clip(clip), clip)


func test_only_a_sword_in_one_hand_cuts_with_them() -> void:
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
		var held: Array = []

		for move: FighterMoves.Move in _routes():
			var clip: StringName = StringName(
				SwordFlow.PREFIX + SwordFlow.CLIP_BY_MOVE[move] + ends[0]
			)

			if not held.is_empty():
				_poser.pose(clip, 0.0)
				assert_lt(
					rad_to_deg(_turn(&"spine_03").angle_to(held[0])), SPINE_TOLERANCE_DEGREES, clip
				)
				assert_lt(_poser.bone_origin(&"pelvis").distance_to(held[1]), JOINT_METRES, clip)
				assert_lt(_poser.bone_origin(&"hand_r").distance_to(held[2]), JOINT_METRES, clip)

			_poser.pose(clip, MoveTimes.CHAIN_SECONDS_BY_MOVE[move])
			held = [
				_turn(&"spine_03"), _poser.bone_origin(&"pelvis"), _poser.bone_origin(&"hand_r")
			]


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
	for move: FighterMoves.Move in _moves():
		var clip: StringName = StringName(SwordFlow.PREFIX + SwordFlow.CLIP_BY_MOVE[move])
		var furthest: float = 0.0

		for seconds in _moments(_poser.length_of(clip)):
			_poser.pose(clip, seconds)
			furthest = maxf(
				furthest, _poser.bone_origin(&"hand_l").distance_to(_poser.bone_origin(&"spine_03"))
			)

		assert_lt(furthest, BUCKLER_REACH, clip)


## Footwork steps for the lunge only with the feet the clip leaves on the ground.
func test_the_table_has_the_feet_each_clip_lifts() -> void:
	for move: FighterMoves.Move in _moves():
		var clip: StringName = StringName(SwordFlow.PREFIX + SwordFlow.CLIP_BY_MOVE[move])
		var lifted: Array = []

		for side: int in 2:
			var ball: StringName = Footwork.LEGS[side][3]
			var highest: float = 0.0

			for seconds in _moments(MoveTimes.STRIKE_SECONDS_BY_MOVE[move]):
				_poser.pose(clip, seconds)
				highest = maxf(highest, _poser.bone_origin(ball).y - GROUND)

			if highest > 0.03:
				lifted.append(side)

		assert_eq(lifted, SwordFlow.steps_of(clip), clip)


func test_in_the_game_he_cuts_standing_on_the_ground() -> void:
	var player: PlayerController = _spawn_player()
	var fighter: UnarmedFighter = player.get_node(^"UnarmedFighter")
	var model: CharacterModel = player.get_node(^"CharacterModel")

	await wait_physics_frames(10)
	(player.get_node(^"WeaponHands") as WeaponHands).set_armed(true)
	await wait_physics_frames(40)
	model.skeleton().skeleton_updated.connect(_measure_feet.bind(model, fighter))

	for frame in COMBO_FRAMES:
		if frame % PRESS_FRAMES == 0:
			fighter.request_attack(UnarmedFighter.Attack.SLASH)

		await wait_physics_frames(1)

	assert_gt(_lower_foot.size(), 60, "frames of the cuts were measured")
	assert_lt(_lower_foot.max(), MAX_LOWER_FOOT, "metres of the lower foot, at its highest")
	assert_gt(_lower_foot.min(), -MAX_BURIED, "metres of the lower foot, at its lowest")
	assert_lt(_middle(_lower_foot), 0.02, "metres of the lower foot, half of the time")
	assert_lt(_slips.max(), MAX_SLIP, "metres a standing foot slid in a frame")


func _measure_feet(model: CharacterModel, fighter: UnarmedFighter) -> void:
	var skeleton: Skeleton3D = model.skeleton()
	var feet: Footwork = HeroFeet.of(model)
	var heights: Array[float] = []

	if not fighter.is_attacking() or not SwordFlow.has(model.current_animation()):
		_last_toes = [Vector3.INF, Vector3.INF]

		return

	for side in 2:
		var bone: int = skeleton.find_bone(Footwork.LEGS[side][3])
		var toes: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		var height: float = toes.y - 0.015
		var is_standing: bool = height < 0.012 and not feet.is_stepping(side)

		heights.append(height)
		toes.y = 0.0

		if is_standing and _last_toes[side].is_finite():
			_slips.append(toes.distance_to(_last_toes[side]))

		_last_toes[side] = toes if is_standing else Vector3.INF

	_lower_foot.append(heights.min())


func _middle(values: Array[float]) -> float:
	var sorted: Array[float] = values.duplicate()

	sorted.sort()

	return sorted[sorted.size() / 2]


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


## Every cut with every hold and length: its clip, its blow, how long its blade is and its hold.
func _cuts() -> Array:
	var cuts: Array = []

	for ends: Array in _ends():
		for move: FighterMoves.Move in _moves():
			var clip: String = SwordFlow.PREFIX + SwordFlow.CLIP_BY_MOVE[move] + ends[0]

			cuts.append([StringName(clip), move, ends[1], ends[0].trim_suffix(SwordFlow.LONG_END)])

	return cuts


## The end of the names of each hold and length, and that length.
func _ends() -> Array:
	var ends: Array = []

	for hold in SwordFlow.END_BY_HOLD:
		ends.append([SwordFlow.END_BY_HOLD[hold], BLADES[SWORD]])
		ends.append([SwordFlow.END_BY_HOLD[hold] + SwordFlow.LONG_END, BLADES.values()[1]])

	return ends


func _routes() -> Array:
	return FighterMoves.CUT_ROUTES[0] + FighterMoves.CUT_ROUTES[1] + FighterMoves.CUT_ROUTES[2]


func _moves() -> Array:
	return _routes() + ALONE


func _moments(last: float) -> Array:
	return range(ceili(last / SAMPLE_SECONDS)).map(
		func(index: int) -> float: return index * SAMPLE_SECONDS
	)


func _bone(bone: StringName) -> int:
	return _poser._skeleton.find_bone(bone)


func _turn(bone: StringName) -> Quaternion:
	return _poser.bone_basis(bone).get_rotation_quaternion()


func _spawn_player() -> PlayerController:
	var floor_body: StaticBody3D = StaticBody3D.new()
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var player: PlayerController = PLAYER_SCENE.instantiate()

	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child_autofree(floor_body)
	# A final sample can still be inside Skeleton3D.skeleton_updated at teardown.
	add_child_autoqfree(player)

	return player
