class_name PointGuard
extends SkeletonModifier3D
## No blade goes under the ground: the wrist lifts it by as much as it takes and the point skims the
## floor. The cuts are made for one length of blade, and the hips that sink over the feet, the lean
## of the trunk and a longer sword all take the point lower: two great swords went 7 cm into the
## stone. Runs after the feet (HeroFeet), the last ones to bring the hips down.

## The point stays this much (m) over the ground.
const CLEAR: float = 0.02
## The wrist lifts it no further than this (rad).
const MOST: float = 0.5
const FADE_SECONDS: float = 0.1

## Whose ground it is: the point is held over where this body stands, and not in the air.
var body: Node3D
var is_on_ground: bool = true

## Where the point of the blade in each hand is, seen from its bone.
var _points: Dictionary[StringName, Vector3] = {}
var _weight: float = 0.0


func _ready() -> void:
	active = false


## The blade in that hand from now on; null, none.
func watch(hand: StringName, weapon: Node3D) -> void:
	var tip: Node3D = null

	if weapon != null:
		tip = weapon.find_child(WeaponHands.BLADE_TIP_MARKER, true, false) as Node3D

	if tip == null:
		_points.erase(hand)
	else:
		_points[hand] = weapon.transform * TwoHandGrip.local_position_in(weapon, tip)

	active = not _points.is_empty()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()

	_weight = move_toward(_weight, 1.0 if is_on_ground else 0.0, delta / FADE_SECONDS)

	if _weight <= 0.0 or body == null:
		return

	for hand in _points:
		lift(skeleton, skeleton.find_bone(hand), _points[hand], body.global_position.y, _weight)


## Turns the hand until the point is CLEAR over the ground (its height, m); weight, how much of it.
static func lift(
	skeleton: Skeleton3D, hand: int, point: Vector3, ground: float, weight: float
) -> void:
	var to_world: Transform3D = skeleton.global_transform
	var wrist: Transform3D = to_world * skeleton.get_bone_global_pose(hand)
	var blade: Vector3 = wrist * point - wrist.origin
	var length: float = blade.length()
	var axis: Vector3 = blade.cross(Vector3.UP)
	var least: float = clampf((ground + CLEAR - wrist.origin.y) / maxf(length, 0.01), -1.0, 1.0)
	var angle: float

	if blade.y >= least * length or axis.length() < 0.001:
		return

	angle = asin(least) - asin(blade.y / length)
	CastTension.turn_bone_in_body(
		skeleton, hand, (to_world.basis.inverse() * axis).normalized(), minf(angle, MOST) * weight
	)
