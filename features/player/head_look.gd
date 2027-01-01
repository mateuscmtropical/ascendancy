class_name HeadLook
extends LookAtModifier3D
## The head turns a little into the curve he runs, standing to where the camera looks, and to the
## enemy the aim is locked on. Never past the limits of a neck: what falls behind him is let go, and
## the head comes back to the front, or goes over it to the other side; never round his back.
## BodyAccents adds the head that leads a curve on top. Numbers in MotionTuning.

const HEAD_BONE: StringName = &"Head"
const AIM_NODE: StringName = &"Aim"
## The point looked at (m from the head) when it is only a direction.
const AIM_DISTANCE: float = 4.0
## From the front of the body: it starts to let go, and does not look any more (rad).
const FADE_ANGLES: Vector2 = Vector2(1.3, 2.0)
## The furthest to a side (rad) he is turned to. Half a turn away from his chest the neck would flip
## from one of its limits to the other.
const WIDEST_LOOK: float = PI * 0.5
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
## Where he looks: how far to the left of the front of his body and how far up (rad).
var _look: Vector2 = Vector2.ZERO
## The front of his body in the last frame; zero when he looked at nothing.
var _front: Vector3 = Vector3.ZERO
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

	if not active:
		_front = Vector3.ZERO

		return

	_untold_seconds += delta

	if _untold_seconds > LOOSE_SECONDS:
		_wanted_influence = 0.0

	_turn_to_wanted(follow_share)
	_aim.global_position = _head_point() + _looked_way() * AIM_DISTANCE
	primary_limit_angle = deg_to_rad(tuning.head_side_limit * 2.0)
	secondary_limit_angle = deg_to_rad(tuning.head_height_limit * 2.0)
	influence = lerpf(influence, _wanted_influence, follow_share)

	if influence < REST and _wanted_influence < REST:
		influence = 0.0
		active = false


## The eyes stay on their spot of the world as the body turns under them, as far as the neck lets
## them, and go to what he wants to see that share of the way.
func _turn_to_wanted(share: float) -> void:
	var front: Vector3 = get_skeleton().global_basis.z.slide(Vector3.UP).normalized()
	var wanted: Vector2 = _seen_from(front, _wanted_way.normalized())

	if _front.is_zero_approx():
		_look = wanted
	else:
		_look.x += front.signed_angle_to(_front, Vector3.UP)
		_look.x = clampf(_look.x, -WIDEST_LOOK, WIDEST_LOOK)

		# what is behind him is not looked for over the other shoulder
		if absf(wanted.x) > FADE_ANGLES.y:
			wanted.x = signf(_look.x) * WIDEST_LOOK

		_look = _look.lerp(wanted, share)

	_front = front


static func _seen_from(front: Vector3, way: Vector3) -> Vector2:
	return Vector2(front.signed_angle_to(way.slide(Vector3.UP), Vector3.UP), asin(way.y))


func _looked_way() -> Vector3:
	return _front.rotated(Vector3.UP, _look.x) * cos(_look.y) + Vector3.UP * sin(_look.y)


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
