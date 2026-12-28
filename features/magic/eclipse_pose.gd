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
## When the hands begin to part (s).
const TOUCHED: float = MET + GATHER
## At rest the arm hangs straight and the fist holds the sword turned: the blade goes up behind the
## arm, past his shoulder. Running it trails.
const LOW: Vector3 = Vector3(-0.43, -0.61, -0.03)
const LOW_EDGE: Vector3 = Vector3(-0.42, 0.82, -0.4)
const TRAILING: Vector3 = Vector3(-0.45, -0.52, -0.26)
const TRAILING_EDGE: Vector3 = Vector3(-0.3, 0.4, -0.86)
const FREE: Vector3 = Vector3(0.43, -0.6, 0.04)
const MEET: Vector3 = Vector3(0, -0.28, 0.56)
const COIL: Vector3 = Vector3(-0.53, -0.08, 0.19)
const HIGH: Vector3 = Vector3(-0.08, 0.55, 0.25)
const RAISED: Vector3 = Vector3(-0.74, 0.64, -0.21)
## Where the blade points on its way from between his hands to rest: a cut open to his right.
const SETTLING: Array[Vector3] = [
	Vector3(1.0, 0.0, 0.0),
	Vector3(0.0, -0.12, 1.0),
	Vector3(-0.95, -0.22, 0.2),
	Vector3(-0.62, 0.36, -0.7),
	LOW_EDGE,
]
## The palms against each other, one up and one down: where the fingers of each point.
const PALM_LEFT: Vector3 = Vector3(-0.12, 0.62, 0.78)
const PALM_RIGHT: Vector3 = Vector3(0.12, -0.72, 0.69)
## From the wrist to the heel of the palm, where the hands touch (m), in the frame of the right one.
const HEEL: Vector3 = Vector3(-0.026, 0.036, 0.0)
## How far (m) the arms go with the stride, the one of the sword and the free one.
const STRIDE: Vector2 = Vector2(0.09, 0.17)
const STEP_METRES: float = 0.62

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
## 0 to 1: the hands lie palm to palm; the blade comes out under the fist instead of over it.
var joined: float = 0.0
var turned: float = 1.0
## 0 to 1: bowed over the fire that gathers, and chest out.
var bowed: float = 0.0
var proud: float = 1.0
var fist: float = 1.0
var free_fist: float = 1.0
## 0 standing, 1 walking, 2 running and 3 flat out.
var pace: float = 0.0
var grown: float = 0.0
var _bearing: EclipseBearing = EclipseBearing.new()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var center: Vector3
	var before: Array[Quaternion]

	if skeleton == null or skeleton.find_bone(RIGHT[0]) < 0:
		return

	pose()
	_walk(skeleton)
	_bearing.grown = grown
	_bearing.hold(skeleton, delta, lerpf(0.94, 0.72, clampf(pace, 0.0, 1.0)), proud, bowed, pace)
	_turn(skeleton)
	center = (_root(skeleton, RIGHT) + _root(skeleton, LEFT)) * 0.5
	_reach(skeleton, RIGHT, center + grip, _right_hand, Vector3(-0.8, -0.1, -0.7))
	before = _rotations(skeleton, LEFT)
	_reach(skeleton, LEFT, center + free_hand, _left_hand, Vector3(0.8, -0.1, -0.7))
	# Running, that arm is the clip's: it drives him on.
	_give_back(skeleton, LEFT, before, clampf(pace - 1.0, 0.0, 1.0) * (1.0 - wind))
	EclipseBearing.close_hand(skeleton, "r", fist)
	EclipseBearing.close_hand(skeleton, "l", free_fist)


## The hilt is born in the right fist. Until the tip clears the other palm its
## length comes from the palms themselves, including shorter or longer arms.
func blade_transform() -> Transform3D:
	var skeleton: Skeleton3D = get_skeleton()
	var bone: Transform3D = (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(RIGHT[2]))
	)
	var frame: Basis = bone.basis.orthonormalized()

	return Transform3D(
		frame * Basis(Vector3.UP, turned * PI) * WeaponHands.MAIN_GRIP_BASIS,
		bone.origin + frame * WeaponHands.MAIN_GRIP_OFFSET
	)


func free_palm() -> Vector3:
	var skeleton: Skeleton3D = get_skeleton()
	var hand: Transform3D = (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(LEFT[2]))
	)

	return hand.origin + hand.basis.orthonormalized() * WeaponHands.OFF_GRIP_OFFSET


func length_share(hilt: Vector3) -> float:
	var amount: float

	if parting() < MET:
		return 0.0

	if parting() > 1.24:
		return 1.0

	amount = hilt.distance_to(free_palm()) / EclipseBlade.TIP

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
	turned = 1.0
	bowed = 0.0
	proud = 1.0
	fist = 1.0
	free_fist = 1.0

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
	turned = 1.0 - smoothstep(0.0, 0.55, power)
	proud = 1.0 - power


func _draw_sword() -> void:
	var apart: float = smoothstep(0.49, 1.13, parting())
	var lower: float = smoothstep(1.12, DRAW_TIME - GATHER, parting())
	var distance: float = 0.012 + 0.66 * apart
	var middle: Vector3 = MEET + Vector3(0.0, 0.04, -0.27) * apart
	# The fire between them fights the hands that hold it in, and then the ones that pull it out.
	var strain: float = smoothstep(MET, TOUCHED, age) * (1.0 - apart)

	middle += (
		Vector3(sin(age * 97.0), sin(age * 83.0 + 1.0), sin(age * 71.0 + 2.0)) * 0.005 * strain
	)
	joined = 1.0 - smoothstep(0.49, 0.68, parting())
	grip = (middle + Vector3.LEFT * distance).lerp(LOW, lower)
	free_hand = (middle + Vector3.RIGHT * distance).lerp(FREE, lower)
	grip += Vector3(-0.2, 0.16, 0.12) * sin(PI * lower)
	axis = _through(SETTLING, lower)
	turned = smoothstep(0.45, 1.0, lower)
	bowed = smoothstep(0.05, 0.42, age) * (1.0 - smoothstep(0.62, 1.12, parting()))
	# The chest goes out with the sword, past where it stays.
	proud = 1.0 + 0.75 * sin(PI * smoothstep(0.75, DRAW_TIME - GATHER, parting()))
	fist = 1.0 - joined
	free_fist = smoothstep(0.35, 0.9, lower)


## The way through each of the points, eased by who calls it.
static func _through(points: Array[Vector3], share: float) -> Vector3:
	var at: float = clampf(share, 0.0, 1.0) * (points.size() - 1)
	var index: int = mini(int(at), points.size() - 2)

	return points[index].normalized().slerp(points[index + 1].normalized(), at - index)


## The arms go with the legs of the clip, and running the sword trails.
func _walk(skeleton: Skeleton3D) -> void:
	var stride: float = (
		skeleton.get_bone_global_pose(skeleton.find_bone(&"foot_l")).origin.z
		- skeleton.get_bone_global_pose(skeleton.find_bone(&"foot_r")).origin.z
	)
	var swing_share: float = clampf(stride / STEP_METRES, -1.2, 1.2) * clampf(pace, 0.0, 1.0)
	var rush: float = clampf(pace - 1.0, 0.0, 1.0)
	var free: float = 1.0 - wind

	if age < DRAW_TIME:
		return

	grip = grip.lerp(TRAILING, rush * free) + Vector3.BACK * STRIDE.x * swing_share * free
	axis = axis.normalized().slerp(TRAILING_EDGE.normalized(), rush * free)
	free_hand += Vector3.FORWARD * STRIDE.y * swing_share * free


## The fist round the blade, over or under it; before, the palm down against the other.
func _right_hand(forearm: Vector3) -> Basis:
	var hold: Basis = (
		LeftArmGrip.grip_hand_basis(axis.normalized(), forearm, Vector3.DOWN)
		* Basis(Vector3.UP, -turned * PI)
	)

	return hold.slerp(_palm(PALM_RIGHT), joined) if joined > 0.0 else hold


## The palm that lets go of the blade stays open towards it, and hangs closed in the end.
func _left_hand(forearm: Vector3) -> Basis:
	var hanging: Basis = LeftArmGrip.grip_hand_basis(Vector3(-0.35, 0.0, 1.0), forearm)
	var share: float = 1.0 - free_fist if age < DRAW_TIME else 0.0

	if wind > 0.0:
		hanging = hanging.slerp(LeftArmGrip.grip_hand_basis(Vector3.UP, forearm), wind)

	return hanging.slerp(_palm(PALM_LEFT), share) if share > 0.0 else hanging


## A hand whose palm faces the other one, with the fingers that way.
static func _palm(fingers: Vector3) -> Basis:
	var along: Vector3 = fingers.normalized()
	var back: Vector3 = (Vector3.LEFT - along * along.dot(Vector3.LEFT)).normalized()

	return Basis(back, along, back.cross(along))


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


static func _rotations(skeleton: Skeleton3D, bones: Array[StringName]) -> Array[Quaternion]:
	var turns: Array[Quaternion] = []

	for bone in bones:
		turns.append(skeleton.get_bone_pose_rotation(skeleton.find_bone(bone)))

	return turns


static func _give_back(
	skeleton: Skeleton3D, bones: Array[StringName], turns: Array[Quaternion], share: float
) -> void:
	if share <= 0.0:
		return

	for index in bones.size():
		var bone: int = skeleton.find_bone(bones[index])

		skeleton.set_bone_pose_rotation(
			bone, skeleton.get_bone_pose_rotation(bone).slerp(turns[index], share)
		)


## The palm (its heel, while the hands are joined) at that point, turned as hand_for says for the
## way of the forearm.
func _reach(
	skeleton: Skeleton3D, bones: Array[StringName], palm: Vector3, hand_for: Callable, pole: Vector3
) -> void:
	var upper: int = skeleton.find_bone(bones[0])
	var lower: int = skeleton.find_bone(bones[1])
	var wrist: int = skeleton.find_bone(bones[2])
	var size: float = skeleton.get_bone_global_pose(upper).basis.get_scale().x
	var first: float = skeleton.get_bone_rest(lower).origin.length() * size
	var second: float = skeleton.get_bone_rest(wrist).origin.length() * size
	var root: Vector3 = _root(skeleton, bones)
	var is_right: bool = bones == RIGHT
	var offset: Vector3 = (
		(WeaponHands.MAIN_GRIP_OFFSET if is_right else WeaponHands.OFF_GRIP_OFFSET)
		. lerp(HEEL * Vector3(1.0 if is_right else -1.0, 1.0, 1.0), joined)
	)
	var forearm: Vector3 = root.direction_to(palm)
	var hand: Basis
	var joints: PackedVector3Array
	var hinge: Vector3

	for iteration in 4:
		hand = hand_for.call(forearm)
		joints = LeftArmGrip.solve_two_bone(root, palm - hand * offset, first, second, pole)
		forearm = joints[0].direction_to(joints[1])

	hinge = (joints[0] - root).cross(forearm).normalized()
	LeftArmGrip._set_bone_global_basis(
		skeleton, upper, LeftArmGrip.frame_from(hinge, root.direction_to(joints[0]))
	)
	LeftArmGrip._set_bone_global_basis(skeleton, lower, LeftArmGrip.frame_from(hinge, forearm))
	LeftArmGrip._set_bone_global_basis(skeleton, wrist, hand)
