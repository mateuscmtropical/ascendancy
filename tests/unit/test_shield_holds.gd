extends GutTest
## The buckler without a sword (owner: "Igual no dark souls ou elden ring, da pra fazer tudo isso
## que comentei com o escudo"): alone on the left arm with the right hand punching, and held in
## both hands to block and bash. The clips are measured on the skeleton (MeleePoser).

# gdlint: disable=constant-name
const Move = UnarmedFighter.Move
# gdlint: enable=constant-name
const BASHES: Array[UnarmedFighter.Move] = [Move.BASH_1, Move.BASH_2, Move.BASH_HEAVY]
const TWO_HAND_CLIPS: Array[StringName] = [
	&"melee/Sword_Idle_Shield_2H",
	&"melee/Idle_Shield_2H",
	&"melee/Walk_Shield_2H",
	&"melee/Run_Shield_2H",
	&"melee/Sprint_Shield_2H",
	&"melee/Jump_Air_Shield_2H",
	&"melee/Jump_Land_Shield_2H",
	&"melee/Block_Shield_2H",
	&"melee/Block_Walk_Shield_2H",
	&"melee/Block_Run_Shield_2H",
	&"melee/Shield_Hit_2H",
	&"melee/Bash_Shield_1",
	&"melee/Bash_Shield_2",
	&"melee/Bash_Shield_Heavy",
]
const RIGHT_HAND: StringName = &"hand_r"
const LEFT_HAND: StringName = &"hand_l"
const CHEST: StringName = &"spine_03"
## The right palm sits on the rim 17 cm from the left fist (sword_rig.RIM_REACH), which puts the
## wrists 0.31 to 0.32 m apart (measured); a hand that let go hangs more than 40 cm away.
const MAX_HANDS_APART: float = 0.36
const SAMPLE_SECONDS: float = 1.0 / 60.0
## How far ahead of its wind-up the striking hand is when the blow lands.
const MIN_PUNCH_REACH: float = 0.2
const MIN_BASH_REACH: float = 0.1
## Behind the buckler the left hand stays this close to the chest while the right one punches.
const MAX_BUCKLER_FROM_CHEST: float = 0.5

var _poser: MeleePoser


func before_each() -> void:
	_poser = MeleePoser.new()
	add_child_autofree(_poser)


func test_every_shield_clip_is_in_the_library(
	clip: StringName = use_parameters(ShieldPoses.every_clip())
) -> void:
	assert_true(_poser.has_clip(clip), "%s is not in melee.glb" % clip)


func test_both_hands_stay_on_the_buckler(clip: StringName = use_parameters(TWO_HAND_CLIPS)) -> void:
	var widest: float = 0.0

	for seconds in _poser.moments_of(clip):
		_poser.pose(clip, seconds)
		widest = maxf(
			widest, _poser.bone_origin(RIGHT_HAND).distance_to(_poser.bone_origin(LEFT_HAND))
		)

	assert_lt(widest, MAX_HANDS_APART, "%s: the right hand lets go" % clip)


func test_the_bash_times_are_the_clip_times(
	bash: UnarmedFighter.Move = use_parameters(BASHES)
) -> void:
	var length: float = _poser.length_of(UnarmedFighter.ANIMATION_BY_MOVE[bash])

	assert_almost_eq(UnarmedFighter.LENGTH_SECONDS_BY_MOVE[bash], length, SAMPLE_SECONDS)


func test_the_buckler_is_farthest_ahead_as_the_bash_lands(
	bash: UnarmedFighter.Move = use_parameters(BASHES)
) -> void:
	var clip: StringName = UnarmedFighter.ANIMATION_BY_MOVE[bash]

	assert_gt(
		_ahead_at(clip, UnarmedFighter.STRIKE_SECONDS_BY_MOVE[bash], LEFT_HAND), MIN_BASH_REACH
	)


func test_the_right_fist_lands_as_the_punch_strikes_and_the_buckler_stays_home(
	punch: UnarmedFighter.Move = use_parameters(ShieldPoses.ONLY_MOVE_CLIPS.keys())
) -> void:
	var clip: StringName = ShieldPoses.ONLY_MOVE_CLIPS[punch]
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[punch]

	assert_almost_eq(
		_poser.length_of(clip), UnarmedFighter.LENGTH_SECONDS_BY_MOVE[punch], 2.0 * SAMPLE_SECONDS
	)
	assert_gt(_ahead_at(clip, strike, RIGHT_HAND), MIN_PUNCH_REACH, "%s: the fist" % clip)
	assert_lt(
		_poser.bone_origin(LEFT_HAND).distance_to(_poser.bone_origin(CHEST)),
		MAX_BUCKLER_FROM_CHEST,
		"%s: the buckler arm" % clip
	)


## How far ahead (+Z of the body) the hand is at `seconds` of the farthest back it was drawn on
## the way there (a second blow starts where the first one ended, already out in front).
func _ahead_at(clip: StringName, seconds: float, hand: StringName) -> float:
	var farthest_back: float = INF

	for moment in _poser.moments_of(clip):
		_poser.pose(clip, minf(moment, seconds))
		farthest_back = minf(farthest_back, _poser.bone_origin(hand).z)

	return _poser.bone_origin(hand).z - farthest_back
