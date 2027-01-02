class_name MoveShift
extends RefCounted
## What the hero does between one step and another, whole and once: he brakes on the front foot,
## turns back low over a planted foot, pushes off from the rest, jumps and lands (clips of
## tools_src/hero_moves.py, one for each foot in front and each grip). It only shows: anything that
## asks for the body (blow, dash, spell, another key) has it in the same frame, and the numbers of
## his speed stay in GroundGait; only the turn back waits TURN_PUSHES for the way back.

enum Kind { NONE, STOP, PIVOT, START, CUT }

const LIBRARY: String = "moves/"
const SUFFIX_BY_HOLD: Dictionary[WeaponPoses.Hold, String] = {
	WeaponPoses.Hold.SHIELD: "_Armed",
	WeaponPoses.Hold.FREE: "_Armed_Free",
	WeaponPoses.Hold.TWO_HAND: "_Armed_2H",
	WeaponPoses.Hold.SHIELD_ONLY: "_Armed",
	WeaponPoses.Hold.SHIELD_TWO_HAND: "_Shield_2H",
	WeaponPoses.Hold.DUAL: "_Dual",
}
## Slower than this (m/s) he just settles, or just turns; faster than FAST_SPEED he skids.
const MOVING_SPEED: float = 3.6
const FAST_SPEED: float = 6.6
## From a rest at most this fast (m/s) he pushes off.
const RESTING_SPEED: float = 1.2
## The turn back: he brakes until TURN_PUSHES (s) and his body turns between the other two. The
## same numbers are PUSHES and turned() of the clips.
const TURN_PUSHES: float = 0.22
const TURN_FROM: float = 0.15
const TURN_TO: float = 0.4
## Asked to go further than this (cosine) from where the turn goes, the turn is off.
const TURN_COSINE: float = 0.5
## Asked this far (cosine) from the way he runs, or further, he throws the outer foot and cuts.
const CUT_COSINE: float = 0.64
## Closer than this (rad) to straight back he turns over the leg that comes, whichever it is.
const EITHER_WAY: float = 0.35
const BLEND_SECONDS: float = 0.08
const LAND_BLEND: float = 0.05
## The stride goes on this long (s) before the end, so the queue never comes in with its own.
const LAST_SECONDS: float = 0.04
## Where the stride goes on (0 = left foot furthest ahead) after each move with the left foot in
## front, or whose step is the right one's (the push off).
const STRIDE_AFTER: Dictionary[Kind, float] = {Kind.START: 0.6, Kind.PIVOT: 0.73, Kind.CUT: 0.6}
const STRIDE_AFTER_JUMP: float = 0.1
## The foot that comes down next is the left one from the first to the second of these (stride).
const LEFT_COMES: Vector2 = Vector2(0.6, 1.1)

var kind: Kind = Kind.NONE
## The left foot is (or lands) in front.
var is_left: bool = true
var is_fast: bool = false

var _model: CharacterModel
var _hands: WeaponHands
var _ease: Callable
var _clip: StringName
var _seconds: float = 0.0
var _length: float = 0.0
var _from_yaw: float = 0.0
var _turn: float = 0.0
var _way: Vector3 = Vector3.ZERO


## ease_pose: eases the pose that shows into the one that comes, in so many seconds (HeroMotion).
func setup(model: CharacterModel, hands: WeaponHands, ease_pose: Callable) -> void:
	_model = model
	_hands = hands
	_ease = ease_pose


## Each physics step on foot. Its clip gone (another one has the body), the move is over; at its
## end the stride goes on from the foot it left on the ground.
func advance(stance: PlayerController.Stance, delta: float) -> void:
	if kind == Kind.NONE:
		return

	_seconds += delta

	if not is_passing(_model, _clip):
		kind = Kind.NONE
	elif _seconds >= _length - LAST_SECONDS:
		if is_leaving() and StrideTree.POINT_BY_STANCE.has(stance):
			_go_on(stance, STRIDE_AFTER[kind] + (0.0 if is_left else 0.5))

		kind = Kind.NONE


func is_on() -> bool:
	return kind != Kind.NONE


func is_turning() -> bool:
	return kind == Kind.PIVOT


## It ends in a step: the keys may go from the run to the sprint without taking the body from it.
func is_leaving() -> bool:
	return kind in STRIDE_AFTER


## The turn back still brakes: nobody pushes him the other way yet.
func is_braking() -> bool:
	return kind == Kind.PIVOT and _seconds < TURN_PUSHES


## The feet are the clip's: it nails and drags them where it wants.
func has_feet() -> bool:
	return kind == Kind.STOP


## The clip has all the lean of the body. In the push off the start leans it as always (RunLean).
func has_lean() -> bool:
	return kind == Kind.STOP or kind == Kind.PIVOT or kind == Kind.CUT


## The front foot scrapes the ground now, and where (world).
func is_scraping() -> bool:
	return kind != Kind.NONE and kind != Kind.START and _seconds > 0.05 and _seconds < 0.24


func front_foot() -> Vector3:
	return _model.hand_point(&"ball_l" if is_left else &"ball_r")


## The run ends (from stance, at speed m/s). Returns whether it is a brake; slower, he settles.
func stop(stance: PlayerController.Stance, rest: StringName, speed: float) -> bool:
	if speed < MOVING_SPEED or not StrideTree.POINT_BY_STANCE.has(stance) or kind == Kind.PIVOT:
		return false

	is_left = _left_comes(stance) if kind != Kind.START else false
	_brake(rest, speed, BLEND_SECONDS)

	return true


## From a standstill (at speed m/s) to the run or the sprint. Returns whether he pushes off.
func start(stance: PlayerController.Stance, speed: float) -> bool:
	if speed > RESTING_SPEED or stance == PlayerController.Stance.WALK:
		return false

	is_left = true
	is_fast = stance == PlayerController.Stance.SPRINT
	_play(Kind.START, "Start_Sprint" if is_fast else "Start", "", _step_clip(stance), 0.06)

	return true


## Asked at asked (m, world) while he runs the other way at velocity: starts the turn back, or keeps
## the one under way. Returns whether he is in it. Hunted, he does not start it: its brake keeps his
## back 0.2 s longer to who comes for him, and the shield goes up late.
func turn_back(
	stance: PlayerController.Stance, velocity: Vector3, asked: Vector3, is_hunted: bool
) -> bool:
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var is_back: bool = HeroFeet.brakes_to_turn(velocity, asked)

	if kind == Kind.PIVOT:
		if asked.is_zero_approx():
			return false

		if asked.normalized().dot(_way) < TURN_COSINE:
			kind = Kind.NONE
			_go_on(stance, STRIDE_AFTER[Kind.PIVOT])

		return kind == Kind.PIVOT

	if speed < MOVING_SPEED or not StrideTree.POINT_BY_STANCE.has(stance):
		return false

	if stance == PlayerController.Stance.WALK or asked.is_zero_approx():
		return false

	if not is_back:
		_cut(stance, velocity, asked)

	if not is_back or is_hunted:
		return false

	_way = Vector3(asked.x, 0.0, asked.z).normalized()
	_from_yaw = _model.global_rotation.y
	_turn = angle_difference(_from_yaw, atan2(_way.x, _way.z))
	is_left = _turn < 0.0

	if PI - absf(_turn) < EITHER_WAY:
		is_left = _left_comes(stance)

	# The left foot in front, he turns over his right shoulder.
	if is_left == (_turn > 0.0):
		_turn -= TAU * signf(_turn)

	is_fast = speed > FAST_SPEED
	_play(
		Kind.PIVOT,
		"Pivot_Sprint" if is_fast else "Pivot",
		_side(),
		_step_clip(stance),
		BLEND_SECONDS
	)

	return true


## The body turns with the clip.
func turn_model() -> void:
	var share: float = smoothstep(TURN_FROM, TURN_TO, _seconds)

	_model.global_rotation.y = _from_yaw + _turn * share


## Off the ground from stance at speed (m/s): on the run over the leg that comes, else from both.
## blends: how long (s) the jump takes to come in, and the fall after it.
func leap(stance: PlayerController.Stance, speed: float, blends: Vector2) -> void:
	var is_running: bool = speed > MOVING_SPEED

	is_left = true if not is_running else _left_comes(stance)
	kind = Kind.NONE
	_show(
		_name("Bound" if is_running else "Jump", _side() if is_running else ""),
		_name("Fall", ""),
		blends.x,
		blends.y
	)


func fall(blend_seconds: float) -> void:
	is_left = true
	_model.play_animation(_name("Fall", ""), 1.0, 0.0)
	_ease.call(blend_seconds)


## Down on the ground and nobody asks for a step: he takes the weight on his knees, or brakes.
func land(rest: StringName, speed: float) -> void:
	if speed > MOVING_SPEED:
		_brake(rest, speed, LAND_BLEND)

		return

	kind = Kind.NONE
	_hands.animation_for(rest)
	_show(_name("Land", ""), _hands.clip_for(rest), LAND_BLEND)


## The stride of stance from at_stride of its cycle (0 = left foot furthest ahead).
func _go_on(stance: PlayerController.Stance, at_stride: float) -> void:
	var point: StrideTree.Point = StrideTree.POINT_BY_STANCE[stance]

	_model.play_animation(
		_step_clip(stance), 1.0, BLEND_SECONDS, StrideTree.seconds_at(point, at_stride)
	)


## Running on from a jump, the foot that was in front is the one on the ground.
func run_on(stance: PlayerController.Stance) -> void:
	_go_on(stance, STRIDE_AFTER_JUMP + (0.0 if is_left else 0.5))


## Square to a side he throws the outer foot out and leaves by it; the body turns as always.
func _cut(stance: PlayerController.Stance, velocity: Vector3, asked: Vector3) -> void:
	var way: Vector3 = Vector3(velocity.x, 0.0, velocity.z).normalized()

	if kind == Kind.CUT or way.dot(asked.normalized()) > CUT_COSINE:
		return

	is_left = way.cross(asked).y < 0.0
	is_fast = velocity.length() > FAST_SPEED
	_play(Kind.CUT, "Cut_Sprint" if is_fast else "Cut", _side(), _step_clip(stance), BLEND_SECONDS)


func _brake(rest: StringName, speed: float, blend_seconds: float) -> void:
	is_fast = speed > FAST_SPEED
	_play(
		Kind.STOP, "Skid" if is_fast else "Stop", _side(), _hands.animation_for(rest), blend_seconds
	)


func _play(what: Kind, move: String, side: String, next: StringName, blend_seconds: float) -> void:
	kind = what
	_clip = _name(move, side)
	_seconds = 0.0
	_length = _model.animation_length(_clip)
	_show(_clip, next, blend_seconds)


## The clip has the body whole and PoseFade eases it: under a blend of the player it does not see
## how far each leg has to go.
func _show(
	clip: StringName, next: StringName, blend_seconds: float, next_blend: float = 0.0
) -> void:
	_model.play_animation_then(clip, next, 1.0, 0.0, 0.0, next_blend)
	_ease.call(blend_seconds)


func _name(move: String, side: String) -> StringName:
	return StringName(LIBRARY + move + side + _suffix(_hands))


func _side() -> String:
	return "_L" if is_left else "_R"


func _step_clip(stance: PlayerController.Stance) -> StringName:
	return _hands.animation_for(PlayerController.ANIMATION_BY_STANCE[stance])


func _left_comes(stance: PlayerController.Stance) -> bool:
	if not StrideTree.POINT_BY_STANCE.has(stance):
		return true

	var phase: float = StrideTree.PHASES[StrideTree.POINT_BY_STANCE[stance]]

	return (
		fposmod(_model.animation_phase() - phase - LEFT_COMES.x, 1.0) < LEFT_COMES.y - LEFT_COMES.x
	)


## That clip has the body of model in this very frame, and not only the queue
## (CharacterModel.play_animation_then).
static func is_passing(model: CharacterModel, clip: StringName) -> bool:
	return model._animation_player.current_animation == clip


## The ending of the clips of what these hands hold.
static func _suffix(hands: WeaponHands) -> String:
	return SUFFIX_BY_HOLD[hands.hold()] + hands.clip_ending() if hands.is_armed() else ""
