extends GutTest
## One weapon striking alone while the other hand holds its own (tools_src/twin_solo.py), the right
## one or the left: he leaves the stance of two weapons and comes home to it, and the blade that
## waits hangs low at its side and gives way to the one that strikes. They went through the guard
## of before, the second blade up beside his face: he changed stance at every blow. And the cuts of
## a sword beside a second weapon (SwordFlow): in the deep ones it went half a metre underground.

const LIBRARY: String = "twin_solo/"
const HANDS: Array[StringName] = [WeaponHands.MAIN_BONE, WeaponHands.OFF_BONE]
const SHOULDERS: Array[StringName] = [&"upperarm_r", &"upperarm_l"]
const FOREARMS: Array[StringName] = [&"lowerarm_r", &"lowerarm_l"]
## Which way each hand's own side is, across him.
const OUTWARD: Array[float] = [-1.0, 1.0]
const SAMPLE_SECONDS: float = 1.0 / 30.0
## How far a hand may be from where the stance has it (m).
const HOME_TOLERANCE: float = 0.01
## The waiting hand hangs at least this much (m) under its shoulder: 33 cm with a spear and 35 with
## the others. In the clips of before it was held 18 to 26 cm under it, by the ribs.
const LEAST_HANG: float = 0.3
## Metres from the grip to the point, and the least between the two blades.
const SPEAR_LENGTH: float = 1.28
const LENGTH: float = 0.75
const LEAST_BETWEEN_BLADES: float = 0.02
## The same of the longest sword of the belt, and of the back: the longest he may have waiting.
const LONG_SWORD: float = 0.97
const LONGEST: float = 1.415

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_every_clip_is_in_the_library() -> void:
	for clip in _clips():
		assert_true(_poser.has_clip(clip), clip)


func test_every_blow_comes_home_to_the_stance() -> void:
	for clip in _clips():
		_assert_in_the_stance(clip, _poser.length_of(clip))


func test_what_opens_a_combo_and_what_is_held_leave_from_the_stance() -> void:
	for blows: Dictionary in [_clips_by_move(), FighterMoves.OFF_ANIMATION_BY_MOVE]:
		for move in _openers():
			_assert_in_the_stance(blows[move], 0.0)


func test_the_waiting_blade_hangs_at_its_side() -> void:
	for clip in _clips():
		var side: int = _waiting_side(clip)
		var hangs: Array[float] = []
		var outs: Array[float] = []

		for moment in _moments(clip):
			var fist: Vector3 = _hand_at(clip, moment, side)

			hangs.append(_poser.bone_origin(SHOULDERS[side]).y - fist.y)
			outs.append((fist.x - _poser.bone_origin(&"spine_03").x) * OUTWARD[side])

		assert_gt(hangs.min(), LEAST_HANG, "%s: under the shoulder" % clip)
		assert_gt(outs.min(), 0.0, "%s: on its own side" % clip)


func test_the_blades_do_not_touch() -> void:
	for clip in _clips():
		var gaps: Array = _moments(clip).map(_gap_at.bind(clip, _length_of_blades(clip)))

		assert_gt(gaps.min(), LEAST_BETWEEN_BLADES, clip)


func test_the_waiting_blade_goes_through_neither_him_nor_the_ground() -> void:
	for clip in _clips() + _cuts_beside_a_second():
		var side: int = _waiting_side(clip)
		var lowest: float = INF
		var nearest: float = INF

		_poser.hand = HANDS[side]

		for moment in _moments(clip):
			_poser.pose(clip, moment)
			lowest = minf(lowest, _poser.blade_point(LONGEST).y + CharacterModel.SOLE_LIFT)

			for part in _body_for(side):
				nearest = minf(nearest, _poser.blade_from(part, LONG_SWORD))

		assert_gt(lowest, 0.0, "%s: metres of the point over the ground" % clip)
		assert_gt(nearest, 0.0, "%s: metres from his body" % clip)


func _assert_in_the_stance(clip: StringName, moment: float) -> void:
	var stance: StringName = &"twin/Guard_Spears" if _is_of_spears(clip) else &"twin/Guard"

	for side in HANDS.size():
		assert_almost_eq(
			_hand_at(clip, moment, side),
			_hand_at(stance, 0.0, side),
			Vector3.ONE * HOME_TOLERANCE,
			"%s at %.2f s, %s" % [clip, moment, HANDS[side]]
		)


func _hand_at(clip: StringName, moment: float, side: int) -> Vector3:
	_poser.pose(clip, moment)

	return _poser.bone_origin(HANDS[side])


## Between the two blades, from the grips to the points (m).
func _gap_at(moment: float, clip: StringName, length: float) -> float:
	var blades: Array[Vector3] = []
	var nearest: PackedVector3Array

	_poser.pose(clip, moment)

	for hand in HANDS:
		_poser.hand = hand
		blades.append_array([_poser.blade_point(0.0), _poser.blade_point(length)])

	nearest = Geometry3D.get_closest_points_between_segments(
		blades[0], blades[1], blades[2], blades[3]
	)

	return nearest[0].distance_to(nearest[1])


func _moments(clip: StringName) -> Array:
	return range(roundi(_poser.length_of(clip) / SAMPLE_SECONDS) + 1).map(
		func(index: int) -> float: return index * SAMPLE_SECONDS
	)


## The blows of the right weapon, those of the left one and the ways back after the last of them.
func _clips() -> Array[StringName]:
	var clips: Array[StringName] = []

	clips.append_array(_clips_by_move().values())
	clips.append_array(FighterMoves.OFF_ANIMATION_BY_MOVE.values())
	clips.append_array(
		ComboFinish.FINISHES.values().map(func(row: Array) -> StringName: return row[1])
	)

	return clips.filter(func(clip: StringName) -> bool: return clip.begins_with(LIBRARY))


func _cuts_beside_a_second() -> Array[StringName]:
	return SwordFlow.every_clip().filter(
		func(clip: StringName) -> bool: return clip.contains("_Dual")
	)


## His body, as the waiting blade may go through it: all but its own arm.
func _body_for(side: int) -> Array:
	return MeleePoser.PARTS.slice(0, -1) + [[FOREARMS[1 - side], HANDS[1 - side], 0.045]]


func _clips_by_move() -> Dictionary:
	return WeaponPoses.move_clips(WeaponPoses.Hold.DUAL)


## The first blow of each combo that is not a sword's (SwordFlow has those), and the held ones.
func _openers() -> Array[FighterMoves.Move]:
	return [
		FighterMoves.Move.SLASH_DIAGONAL,
		FighterMoves.Move.SLASH_SMASH,
		FighterMoves.Move.THRUST,
		FighterMoves.Move.SLASH_HEAVY,
		FighterMoves.Move.SMASH_HEAVY,
		FighterMoves.Move.THRUST_HEAVY,
	]


func _waiting_side(clip: StringName) -> int:
	return HANDS.find(WeaponHands.MAIN_BONE if clip.ends_with("_Off") else WeaponHands.OFF_BONE)


func _length_of_blades(clip: StringName) -> float:
	return SPEAR_LENGTH if _is_of_spears(clip) else LENGTH


func _is_of_spears(clip: StringName) -> bool:
	return clip.contains("Thrust") or clip.contains("Spear")
