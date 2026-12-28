class_name EclipsePose
extends SkeletonModifier3D
## Sword choreography in shoulder space (+X left, +Z ahead). Both wrists are solved
## over the stride. The grip and the point of the blade never lead the drawn hand.

const RIGHT: Array[StringName] = [&"upperarm_r", &"lowerarm_r", &"hand_r"]
const LEFT: Array[StringName] = [&"upperarm_l", &"lowerarm_l", &"hand_l"]
const SPINE: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03"]
## The hands stay together this long (s), the fire gathering between them, before they part.
const GATHER: float = 0.38
const MET: float = 0.46
const DRAW_TIME: float = 1.55 + GATHER
const LOW: Vector3 = Vector3(-0.43, -0.49, 0.19)
const LOW_EDGE: Vector3 = Vector3(-0.65, -0.52, 0.55)
const FREE: Vector3 = Vector3(0.39, -0.48, 0.17)
const MEET: Vector3 = Vector3(0, -0.28, 0.56)
const COIL: Vector3 = Vector3(-0.53, -0.08, 0.19)
const HIGH: Vector3 = Vector3(-0.08, 0.55, 0.25)
const RAISED: Vector3 = Vector3(-0.74, 0.64, -0.21)

var age: float = 0.0
var wind: float = 0.0
var charge: float = 0.0
var swing: float = 0.0
var recovery: float = 0.0
var stroke: BlackFireHit.Stroke = BlackFireHit.Stroke.SWING
var step: int = 0
var grip: Vector3 = LOW
var axis: Vector3 = LOW_EDGE
var free_hand: Vector3 = FREE
var twist: float = 0.0
var lean: float = 0.0
var joined: float = 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var center: Vector3

	if skeleton == null or skeleton.find_bone(RIGHT[0]) < 0:
		return

	pose()
	_turn(skeleton)
	center = (_root(skeleton, RIGHT) + _root(skeleton, LEFT)) * 0.5
	_reach(skeleton, RIGHT, center + grip, axis.normalized(), Vector3(-0.85, -0.6, -0.3))
	_reach(
		skeleton,
		LEFT,
		center + free_hand,
		Vector3.UP.slerp(Vector3.LEFT, joined),
		Vector3(0.92, -0.55, -0.4)
	)


## The hilt is born in the right fist. Until the tip clears the other palm its
## length comes from the palms themselves, including shorter or longer arms.
func blade_transform() -> Transform3D:
	var skeleton: Skeleton3D = get_skeleton()
	var bone: Transform3D = (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(RIGHT[2]))
	)
	var frame: Basis = bone.basis.orthonormalized()

	return Transform3D(
		frame * WeaponHands.MAIN_GRIP_BASIS, bone.origin + frame * WeaponHands.MAIN_GRIP_OFFSET
	)


func length_share(hilt: Vector3) -> float:
	var skeleton: Skeleton3D = get_skeleton()
	var hand: Transform3D
	var palm: Vector3
	var amount: float

	if parting() < MET:
		return 0.0

	if parting() > 1.24:
		return 1.0

	hand = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(LEFT[2]))
	palm = hand.origin + hand.basis.orthonormalized() * WeaponHands.OFF_GRIP_OFFSET
	amount = hilt.distance_to(palm) / EclipseBlade.TIP

	return lerpf(amount * smoothstep(MET, 0.54, parting()), 1.0, smoothstep(1.06, 1.24, parting()))


## The clock of the drawing of the sword, which stands still while the hands are together.
func parting() -> float:
	return age if age < MET else maxf(MET, age - GATHER)


func pose() -> void:
	grip = LOW
	axis = LOW_EDGE.normalized()
	free_hand = FREE
	twist = 0.0
	lean = 0.0
	joined = 0.0

	if age < DRAW_TIME:
		_draw_sword()
		return

	if wind <= 0.0:
		return

	var power: float = wind * (1.0 - recovery)
	var backhand: bool = stroke == BlackFireHit.Stroke.SWING and step == 1 and charge <= 0.0
	var overhead: bool = stroke == BlackFireHit.Stroke.SUNDER or _finisher()
	var lift: float = smoothstep(0.6, 0.98, charge)

	if overhead:
		lift = 1.0

	grip = COIL.lerp(HIGH, lift)
	axis = RAISED.normalized().slerp(Vector3.UP, lift)
	twist = -0.64 * (1.0 - lift)
	lean = -0.19 * lift
	free_hand = Vector3(0.29, -0.18, 0.43)

	if backhand:
		grip = Vector3(0.18, -0.2, 0.41)
		axis = Vector3(0.89, 0.4, 0.21).normalized()
		twist = 0.52

	if swing > 0.0:
		_drive(backhand)

	grip = LOW.lerp(grip, power)
	axis = LOW_EDGE.normalized().slerp(axis.normalized(), power)
	free_hand = FREE.lerp(free_hand, power)
	lean *= power
	twist *= power


func _draw_sword() -> void:
	var apart: float = smoothstep(0.49, 1.13, parting())
	var lower: float = smoothstep(1.12, DRAW_TIME - GATHER, parting())
	var distance: float = 0.034 + 0.64 * apart
	var middle: Vector3 = MEET + Vector3(0.0, 0.13, -0.24) * apart

	joined = 1.0 - lower
	grip = (middle + Vector3.LEFT * distance).lerp(LOW, lower)
	free_hand = (middle + Vector3.RIGHT * distance).lerp(FREE, lower)
	# Pass through the front instead of flipping back through the body.
	axis = Vector3.RIGHT.slerp(Vector3.BACK, smoothstep(0.0, 0.56, lower))
	axis = axis.slerp(LOW_EDGE.normalized(), smoothstep(0.56, 1.0, lower))
	lean = 0.09 * sin(PI * apart)


func _drive(backhand: bool) -> void:
	var t: float = smoothstep(0.0, 1.0, swing)
	var through: float = sin(t * PI)
	var side: float = -1.0 if backhand else 1.0

	free_hand = free_hand.lerp(Vector3(0.55, -0.32, -0.19), t)
	lean = lerpf(lean, 0.25, t)
	twist = lerpf(twist, side * 0.68, t)

	if _finisher():
		grip = HIGH.lerp(Vector3(0.18, -0.4, 0.44), t) + Vector3.BACK * through * 0.36
		axis = Vector3.UP.rotated(Vector3.RIGHT, t * 2.46).rotated(Vector3.BACK, -0.42)
		lean = lerpf(-0.2, 0.48, t)
		return

	match stroke:
		BlackFireHit.Stroke.THRUST:
			grip = grip.lerp(Vector3(-0.12, -0.13, 0.79), t)
			axis = axis.slerp(Vector3(0.0, -0.06, 1.0).normalized(), t)
		BlackFireHit.Stroke.SUNDER:
			grip = HIGH.lerp(Vector3(-0.07, -0.48, 0.54), t)
			grip.z += through * 0.38
			axis = Vector3.UP.rotated(Vector3.RIGHT, t * 2.72)
			lean = lerpf(-0.19, 0.51, t)
			twist = 0.16 * t
		_:
			var lateral: bool = stroke == BlackFireHit.Stroke.CRESCENT
			var end: Vector3 = Vector3(0.26, -0.22, 0.46) if not backhand else COIL
			var cut: float = lerpf(-1.75, 1.43, t) * side
			var slope: float = lerpf(0.64, -0.44, t)
			var edge: Vector3 = Vector3(sin(cut), 0.0 if lateral else slope, cos(cut))

			axis = axis.slerp(edge.normalized(), smoothstep(0.0, 0.36, swing))
			grip = grip.lerp(end, t) + Vector3.BACK * through * 0.36
			lean = 0.12 + 0.23 * through


func _finisher() -> bool:
	return stroke == BlackFireHit.Stroke.SWING and step == 2 and charge <= 0.0


func _turn(skeleton: Skeleton3D) -> void:
	for bone in SPINE:
		CastTension.turn_in_body(skeleton, bone, Vector3.UP, twist / SPINE.size())
		CastTension.turn_in_body(skeleton, bone, Vector3.RIGHT, lean / SPINE.size())

	CastTension.turn_in_body(skeleton, &"neck_01", Vector3.UP, -twist * 0.68)


static func _root(skeleton: Skeleton3D, bones: Array[StringName]) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bones[0])).origin


static func _reach(
	skeleton: Skeleton3D, bones: Array[StringName], palm: Vector3, blade: Vector3, pole: Vector3
) -> void:
	var upper: int = skeleton.find_bone(bones[0])
	var lower: int = skeleton.find_bone(bones[1])
	var wrist: int = skeleton.find_bone(bones[2])
	var first: float = skeleton.get_bone_rest(lower).origin.length()
	var second: float = skeleton.get_bone_rest(wrist).origin.length()
	var root: Vector3 = _root(skeleton, bones)
	var offset: Vector3 = (
		WeaponHands.MAIN_GRIP_OFFSET if bones == RIGHT else WeaponHands.OFF_GRIP_OFFSET
	)
	var forearm: Vector3 = root.direction_to(palm)
	var hand: Basis
	var joints: PackedVector3Array
	var hinge: Vector3

	for iteration in 4:
		hand = LeftArmGrip.grip_hand_basis(blade, forearm, Vector3.DOWN)
		joints = LeftArmGrip.solve_two_bone(root, palm - hand * offset, first, second, pole)
		forearm = joints[0].direction_to(joints[1])

	hinge = (joints[0] - root).cross(forearm).normalized()
	LeftArmGrip._set_bone_global_basis(
		skeleton, upper, LeftArmGrip.frame_from(hinge, root.direction_to(joints[0]))
	)
	LeftArmGrip._set_bone_global_basis(skeleton, lower, LeftArmGrip.frame_from(hinge, forearm))
	LeftArmGrip._set_bone_global_basis(skeleton, wrist, hand)
