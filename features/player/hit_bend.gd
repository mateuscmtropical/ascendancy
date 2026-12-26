class_name HitBend
extends SkeletonModifier3D
## A blow taken bends the body the way it came: from the left the trunk goes to the right, from
## behind it goes forward, and it twists to one side and the other in turn, over the hit clip (one
## for all blows). The knees give and it springs back. Only the picture: the time without control
## and the push are PlayerStagger's. Numbers of Claude, the owner did not choose them.

## How far (rad) the trunk goes for a blow of strength 1, and how much it twists.
const BEND: float = 0.34
const TWIST: float = 0.24
## The hips go down this much (m).
const DIP: float = 0.07
## Seconds until the furthest point, and until the body is back.
const PEAK_SECONDS: float = 0.07
const BACK_SECONDS: float = 0.5
## The head whips behind the trunk instead of staying in place.
const HEAD_SHARE: float = -0.25

var _turn: Vector3 = Vector3.ZERO
var _dip: float = 0.0
var _seconds: float = INF
var _from: Vector4 = Vector4.ZERO
var _shown: Vector4 = Vector4.ZERO
var _side: float = 1.0


func _ready() -> void:
	active = false


## A blow that travels along `way` (world), as strong as `strength` (1 = a light one).
func take(way: Vector3, strength: float, body: Basis) -> void:
	var local: Vector3 = body.inverse() * Vector3(way.x, 0.0, way.z).normalized()

	_side = -_side
	_from = _shown
	_turn = Vector3(local.z * BEND, _side * TWIST, local.x * BEND) * strength
	_dip = DIP * strength
	_seconds = 0.0
	active = true


## 0 before the blow, 1 at the furthest point, a little past straight on the way back, then 0.
static func share_at(seconds: float) -> float:
	var back: float = (seconds - PEAK_SECONDS) / (BACK_SECONDS - PEAK_SECONDS)

	if seconds < PEAK_SECONDS:
		return sin(seconds / PEAK_SECONDS * PI * 0.5)

	if back >= 1.0:
		return 0.0

	return cos(back * PI * 0.8) * (1.0 - back) * (1.0 - back)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var pelvis: int = skeleton.find_bone(Footwork.HIPS[0])
	var share: float
	var left: float

	_seconds += delta

	if _seconds >= BACK_SECONDS:
		_shown = Vector4.ZERO
		active = false

		return

	share = share_at(_seconds)
	left = 1.0 - minf(_seconds / PEAK_SECONDS, 1.0)
	_shown = Vector4(_turn.x, _turn.y, _turn.z, _dip) * share + _from * left
	skeleton.set_bone_pose_position(
		pelvis,
		(
			skeleton.get_bone_pose_position(pelvis)
			+ BattleBreath.above(skeleton, pelvis) * Vector3.DOWN * maxf(_shown.w, 0.0)
		)
	)
	StrikeShape.bend(skeleton, Vector3(_shown.x, _shown.y, _shown.z), HEAD_SHARE)
