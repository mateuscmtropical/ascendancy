class_name BowDance
## How the body shoots the spirit bow (BowSpell): the clip of each arrow (tools_src/bow_moves.py),
## its times, and the turns the whole body gives meanwhile, that no clip holds (BowPose turns the
## skeleton round the hips). Three arrows of a chain, three ways: sunk in a lunge, out of a full
## turn on one foot, from the top of a jump. A held one, by its level: the string throws him back;
## it throws him over backwards; he leaps, turning, and shoots hanging in the air.
## Times and gestures of Claude.

## A turn of the body: how much (rad), from when to when in the gesture (s). x, y and z.
const NO_TURN: Vector3 = Vector3.ZERO

var gesture: QuickGesture
## Round himself, and backwards over his own head.
var spin: Vector3 = NO_TURN
var flip: Vector3 = NO_TURN
## How long the arms stay on the bow after the arrow left (s).
var hold_seconds: float = 0.3


static func call_out(seconds: float, whole: float) -> BowDance:
	return _make(&"bow/Bow_Call", seconds, seconds, whole)


static func put_down(whole: float) -> BowDance:
	return _make(&"bow/Bow_Away", INF, whole * 0.5, whole)


static func of_chain(step: int) -> BowDance:
	var dance: BowDance

	match step % QuickSpell.CHAIN:
		0:
			return _make(&"bow/Bow_Low", 0.17, 0.36, 0.84)
		1:
			dance = _make(&"bow/Bow_Turn", 0.3, 0.52, 0.94)
			dance.spin = Vector3(-TAU, 0.0, 0.24)
		_:
			dance = _make(&"bow/Bow_Leap", 0.3, 0.66, 1.04)

	return dance


static func of_level(level: int) -> BowDance:
	var dance: BowDance

	match level:
		1, 2:
			return _make(&"bow/Bow_Loose", 0.03, 0.42, 0.74)
		3:
			dance = _make(&"bow/Bow_Over", 0.04, 0.72, 1.27)
			dance.flip = Vector3(-TAU, 0.12, 0.56)
			dance.hold_seconds = 0.08
		_:
			dance = _make(&"bow/Bow_Sky", 0.46, 1.0, 1.67)
			dance.spin = Vector3(-TAU, 0.08, 0.36)
			dance.hold_seconds = 0.36

	return dance


## How far a turn has gone after that many seconds: it starts and ends softly.
static func turned(turn: Vector3, seconds: float) -> float:
	if turn.z <= turn.y:
		return 0.0

	return turn.x * smoothstep(turn.y, turn.z, seconds)


## Arco baixo, giro e salto do vídeo bow-fighting. Inclinação do arco em torno da
## flecha e do peito em torno da mira (rad). A corda solta antes do recuo do corpo.
func tilt(seconds: float) -> Vector2:
	var after := seconds - gesture.strike_seconds
	var draw := smoothstep(0.0, gesture.strike_seconds, seconds)
	var recoil := smoothstep(0.0, 0.08, after)
	var settle := (
		1.0 - smoothstep(0.08, minf(0.34, gesture.chain_seconds - gesture.strike_seconds), after)
	)
	var pose: Vector2
	match gesture.clip:
		&"bow/Bow_Low":
			pose = Vector2(0.35, 0.16)
		&"bow/Bow_Turn":
			pose = Vector2(-0.23, -0.13)
		&"bow/Bow_Leap":
			pose = Vector2(0.18, -0.16)
		&"bow/Bow_Loose":
			pose = Vector2(0.21, 0.09) * recoil
		&"bow/Bow_Over":
			pose = Vector2(-0.25, -0.13) * recoil
		&"bow/Bow_Sky":
			pose = Vector2(0.31, 0.19)
		_:
			return Vector2.ZERO
	return pose * Vector2(1.0 - recoil * 0.55, 1.0 - recoil * 1.45) * draw * settle


## The arms can be on the bow: not while the body is turning under them.
func can_aim(seconds: float) -> bool:
	return not (_is_in(spin, seconds, 0.07) or _is_in(flip, seconds, 0.0))


static func _is_in(turn: Vector3, seconds: float, early: float) -> bool:
	return turn.z > turn.y and seconds >= turn.y and seconds < turn.z - early


static func _make(clip: StringName, strike: float, chain: float, whole: float) -> BowDance:
	var dance: BowDance = BowDance.new()

	dance.gesture = QuickGesture.new(clip, strike, chain, whole)

	return dance
