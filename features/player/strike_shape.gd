class_name StrikeShape
extends SkeletonModifier3D
## The trunk behind each cut: it coils against the blade, lets go through the strike and follows it
## past, and leans to a side that changes from cut to cut, so the same clip draws another arc and a
## combo pressed twice is not the same combo twice. Only the picture: times, reach and damage are
## the blow's. Numbers of Claude, the owner did not choose them.

## Side lean of the trunk (rad, positive to its left) of each cut in a row; seven, so a combo of
## three or four only comes out the same after seven of them.
const SLANTS: Array[float] = [0.0, 0.2, -0.16, 0.08, -0.24, 0.14, -0.08]
## Turn of the trunk against the cut and past it, and how far it goes down with one from above.
const COIL: float = 0.2
const FOLD: float = 0.2
## Seconds around the strike: the coil is full here, unwound here and forgotten here.
const COILED_AT: float = -0.09
const LOOSE_AT: float = 0.05
const OVER_AT: float = 0.4
const WIND_UP: float = 0.22
const FOLLOW: float = 26.0
const REST: float = 0.004
const TRUNK: Dictionary[StringName, float] = {
	&"spine_01": 0.25, &"spine_02": 0.4, &"spine_03": 0.35
}
## The head stays on the enemy: it gives back this share.
const HEAD_SHARE: float = 0.7

# gdlint: disable=constant-name
const Move = FighterMoves.Move
# gdlint: enable=constant-name
## The cuts from above: the trunk goes down with them instead of turning.
const FROM_ABOVE: Array[Move] = [
	Move.SLASH_CHOP,
	Move.SLASH_CHOP_HIGH,
	Move.SLASH_SMASH,
	Move.SMASH_HEAVY,
	Move.GREAT_CHOP,
	Move.GREAT_CHOP_HIGH,
	Move.GREAT_SMASH,
	Move.TWIN_SMASH,
	Move.TWIN_HEAVY_SMASH,
]

## Preparação e continuação do ataque sem arma, na direção definida por LimbArc.
var unarmed_turn: Vector3

## x = down to the front, y = turn to the left, z = lean to the left (rad).
var _wanted: Vector3 = Vector3.ZERO
var _shown: Vector3 = Vector3.ZERO
var _motion := preload("res://features/player/weapon_motion.gd").new()
var _cuts: int = 0
var _last_seconds: float = INF


func _ready() -> void:
	active = false


## The blow of now, each physics frame.
func follow(fighter: UnarmedFighter) -> void:
	var move: Move = fighter.current_move()
	var pace: float = fighter.animation_speed_of(move)
	var strike: float = UnarmedFighter.STRIKE_SECONDS_BY_MOVE[move]
	var is_cut: bool = (
		fighter.is_attacking()
		and FighterMoves.SLASH_MOVES.has(move)
		and not fighter.is_plunging()
		and pace > 0.0
	)

	_wanted = Vector3.ZERO

	if is_cut:
		if fighter.move_seconds() < _last_seconds:
			_cuts += 1

		_wanted = shape(
			(fighter.move_seconds() - strike) / pace,
			slant_of(_cuts),
			FROM_ABOVE.has(move),
			BlowFlourish.is_rightward(fighter)
		)

		if TidewakeMove.applies(fighter):
			_wanted += TidewakeMove.coil(move, fighter.move_seconds() / strike)

	elif (
		fighter.is_attacking()
		and fighter.current_attack() in [UnarmedFighter.Attack.PUNCH, UnarmedFighter.Attack.KICK]
	):
		if fighter.animation_of(move) == FighterMoves.ANIMATION_BY_MOVE[move]:
			var after := (fighter.move_seconds() - strike) / pace
			var coil := smoothstep(-0.21, -0.09, after)
			var release := smoothstep(-0.095, 0.015, after)
			var settle := 1.0 - smoothstep(0.045, 0.21, after)
			_wanted = unarmed_turn * lerpf(-0.86, 1.0, release) * coil * settle

	if _motion.follow(fighter, is_cut):
		_wanted = _motion.trunk

	_last_seconds = fighter.move_seconds() if is_cut else INF
	active = active or not _wanted.is_zero_approx()


static func slant_of(cut: int) -> float:
	return SLANTS[cut % SLANTS.size()]


## The trunk `after` seconds from the strike (before it, negative).
static func shape(after: float, slant: float, is_from_above: bool, is_rightward: bool) -> Vector3:
	var wound: float = smoothstep(COILED_AT - WIND_UP, COILED_AT, after)
	var loose: float = smoothstep(COILED_AT, LOOSE_AT, after)
	var gone: float = 1.0 - smoothstep(LOOSE_AT, OVER_AT, after)
	var turn: float = (loose * 2.0 - 1.0) * wound * gone

	if is_from_above:
		return Vector3(loose * gone * FOLD, 0.0, slant * wound * gone)

	return Vector3(0.0, turn * COIL * (-1.0 if is_rightward else 1.0), slant * wound * gone)


func _process_modification_with_delta(delta: float) -> void:
	_shown = _shown.lerp(_wanted, 1.0 - exp(-FOLLOW * delta))

	var moving := _motion.apply(get_skeleton(), 1.0 - exp(-48.0 * delta))
	if not moving and _wanted.is_zero_approx() and _shown.length() < REST:
		_shown = Vector3.ZERO
		active = false

		return

	bend(get_skeleton(), _shown, HEAD_SHARE)
	_motion.guide(get_skeleton())


## Bends the trunk (x down to the front, y turn to the left, z lean to the left, rad), the head
## giving back head_share of it.
static func bend(skeleton: Skeleton3D, turn: Vector3, head_share: float) -> void:
	# The body looks along +Z and its left is +X: leaning to it turns against +Z.
	var axis: Vector3 = Vector3(turn.x, turn.y, -turn.z)
	var angle: float = axis.length()

	if angle < 0.0001:
		return

	axis /= angle

	for bone in TRUNK:
		CastTension.turn_in_body(skeleton, bone, axis, angle * TRUNK[bone])

	CastTension.turn_in_body(skeleton, &"neck_01", axis, -angle * head_share)
