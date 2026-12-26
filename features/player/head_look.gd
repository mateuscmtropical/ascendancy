class_name HeadLook
extends LookAtModifier3D
## The head turns a little into the curve he runs, standing to where the camera looks, and to the
## enemy the aim is locked on. Never past the limits of a neck: what falls behind him is let go, and
## the head comes back to the front. BodyAccents adds the head that leads a curve on top. Numbers in
## MotionTuning.

const HEAD_BONE: StringName = &"Head"
const AIM_NODE: StringName = &"Aim"
## The point looked at (m from the head) when it is only a direction.
const AIM_DISTANCE: float = 4.0
## From the front of the body: it starts to let go, and does not look any more (rad).
const FADE_ANGLES: Vector2 = Vector2(1.3, 2.0)
## At this speed (m/s) he looks where he goes, not where the camera looks: ahead of the body by
## what it turns in this long (s), no further than this (rad).
const TRAVEL_SPEED: float = 1.6
const CURVE_AHEAD_SECONDS: float = 0.15
const MAX_CURVE_AHEAD: float = 1.0
## The camera looks at him from above; this much of its height is his own.
const CAMERA_HEIGHT_SHARE: float = 0.4
const LOOSE_SECONDS: float = 0.1
const REST: float = 0.001

@export var tuning: MotionTuning

var _aim: Node3D = Node3D.new()
## From the head, in the world.
var _wanted_way: Vector3 = Vector3.BACK
var _way: Vector3 = Vector3.ZERO
var _wanted_influence: float = 0.0
var _untold_seconds: float = 0.0


func _init(shared_tuning: MotionTuning = null) -> void:
	tuning = shared_tuning
	name = &"HeadLook"
	active = false
	influence = 0.0
	bone_name = HEAD_BONE
	forward_axis = BONE_AXIS_PLUS_Z
	primary_rotation_axis = Vector3.AXIS_Y
	use_angle_limitation = true
	symmetry_limitation = true
	_aim.name = AIM_NODE
	_aim.top_level = true
	add_child(_aim)
	target_node = NodePath(AIM_NODE)


## Each physics step: the body moves at speed (m/s) facing front, turning at turn_rate (rad/s);
## target is the point of the locked enemy, or Vector3.INF.
func follow(
	speed: float, front: Vector3, turn_rate: float, target: Vector3, is_acting: bool
) -> void:
	var is_locked: bool = target.is_finite()
	var share: float = tuning.head_target_influence if is_locked else tuning.head_influence
	var away: float

	_untold_seconds = 0.0
	_wanted_way = target - _head_point() if is_locked else _way_ahead(speed, front, turn_rate)

	if _wanted_way.length_squared() < REST:
		_wanted_way = front

	away = Vector2(front.x, front.z).angle_to(Vector2(_wanted_way.x, _wanted_way.z))
	share *= 1.0 - smoothstep(FADE_ANGLES.x, FADE_ANGLES.y, absf(away))
	_wanted_influence = share * (tuning.acting_influence if is_acting else 1.0)
	active = active or _wanted_influence > REST


func _process(delta: float) -> void:
	var follow_share: float = 1.0 - exp(-delta / tuning.head_seconds)
	var is_new: bool = _way.is_zero_approx()

	if not active:
		_way = Vector3.ZERO

		return

	_untold_seconds += delta

	if _untold_seconds > LOOSE_SECONDS:
		_wanted_influence = 0.0

	_way = _wanted_way.normalized() if is_new else _way.lerp(_wanted_way.normalized(), follow_share)
	_aim.global_position = _head_point() + _way * AIM_DISTANCE
	primary_limit_angle = deg_to_rad(tuning.head_side_limit * 2.0)
	secondary_limit_angle = deg_to_rad(tuning.head_height_limit * 2.0)
	influence = lerpf(influence, _wanted_influence, follow_share)

	if influence < REST and _wanted_influence < REST:
		influence = 0.0
		active = false


## Standing, where the camera looks; on the move, where he goes.
func _way_ahead(speed: float, front: Vector3, turn_rate: float) -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var travel: float = clampf(speed / TRAVEL_SPEED, 0.0, 1.0)
	var ahead: float = clampf(turn_rate * CURVE_AHEAD_SECONDS, -MAX_CURVE_AHEAD, MAX_CURVE_AHEAD)
	var looked: Vector3 = front if camera == null else -camera.global_basis.z

	looked.y *= CAMERA_HEIGHT_SHARE

	return looked.lerp(front.rotated(Vector3.UP, ahead), travel)


func _head_point() -> Vector3:
	var skeleton: Skeleton3D = get_skeleton()

	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
