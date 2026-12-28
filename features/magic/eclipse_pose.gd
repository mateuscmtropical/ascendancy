class_name EclipsePose
extends SkeletonModifier3D
## Sword choreography in shoulder space (+X left, +Z ahead). Both wrists are solved
## over the stride. The grip and the point of the blade never lead the drawn hand.

const RIGHT: Array[StringName] = [&"upperarm_r", &"lowerarm_r", &"hand_r"]
const LEFT: Array[StringName] = [&"upperarm_l", &"lowerarm_l", &"hand_l"]
const SPINE: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03"]
## The hands stay together this long (s), the fire gathering between them, before they part: the
## blade is whole when the great blow of the theme falls (EclipseMotion.BORN).
const GATHER: float = 0.54
const MET: float = 0.46
const DRAW_TIME: float = 1.47 + GATHER
## When the hands begin to part (s).
const TOUCHED: float = MET + GATHER
## At rest he holds it upright at his side, as a king his sceptre: the fist before the hip, the
## elbow out and the blade straight up past his head. Running it trails out behind the arm.
const LOW: Vector3 = Vector3(-0.47, -0.42, 0.24)
const LOW_EDGE: Vector3 = Vector3(-0.2, 0.97, -0.12)
const TRAILING: Vector3 = Vector3(-0.5, -0.46, -0.24)
const TRAILING_EDGE: Vector3 = Vector3(-0.5, -0.02, -0.86)
const FREE: Vector3 = Vector3(0.49, -0.5, 0.13)
const MEET: Vector3 = Vector3(0, -0.28, 0.56)
## Where the blade points on its way from between his hands to rest: a cut open to his right.
const SETTLING: Array[Vector3] = [
	Vector3(1.0, 0.0, 0.0),
	Vector3(0.25, -0.05, 1.0),
	Vector3(-0.8, 0.1, 0.62),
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

## After a blow with nothing behind it he takes this long to stand as he stood (s), and the feet
## go back one after the other.
const RETURN: float = 0.42
## How fast hips and feet become those of the blow (1/s).
const ROOTING: float = 9.0
## Faster than this (m/s of his pace) or off the ground, the legs stay the clip's.
const MOVING: float = 0.35
## How much the fists shake at the end of a coil (m).
const STRAIN: float = 0.016
## The other hand on the grip: how far below the first (m).
const BELOW: float = 0.12

var age: float = 0.0
## Where everything is now; at rest too.
var now: EclipseBlows.Moment = _rest()
var grip: Vector3 = LOW
var axis: Vector3 = LOW_EDGE
var free_hand: Vector3 = FREE
## 0 to 1: the hands lie palm to palm.
var joined: float = 0.0
## 0 to 1: bowed over the fire that gathers, and chest out.
var bowed: float = 0.0
var proud: float = 1.0
var fist: float = 1.0
var free_fist: float = 1.0
## 0 standing, 1 walking, 2 running and 3 flat out.
var pace: float = 0.0
var grown: float = 0.0
var is_grounded: bool = true
## The blow of now and its clock (s, 0 at the strike).
var blow: EclipseBlows.Blow = EclipseBlows.Blow.CLEAVE
var clock: float = 0.0
## How many blows he has begun.
var count: int = 0
var is_striking: bool = false
var _from: EclipseBlows.Moment
var _from_at: float = 0.0
## The moment of the blow he is going to: one past the last, he goes back to rest.
var _next: int = 0
var _bearing: EclipseBearing = EclipseBearing.new()


func _process_modification_with_delta(delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var center: Vector3
	var before: Array[Quaternion]
	var is_rooted: bool = is_striking and is_grounded and pace < MOVING

	if skeleton == null or skeleton.find_bone(RIGHT[0]) < 0:
		return

	pose()

	if not is_striking:
		_walk(skeleton)
	elif is_rooted:
		_step(skeleton)

	_bearing.rooted = move_toward(_bearing.rooted, float(is_rooted), ROOTING * delta)
	_bearing.grown = grown
	_bearing.proud = proud
	_bearing.bowed = bowed
	_bearing.pace = pace
	_bearing.hold(
		skeleton, delta, maxf(lerpf(0.94, 0.72, clampf(pace, 0.0, 1.0)), _blow_share()), now
	)
	center = (_root(skeleton, RIGHT) + _root(skeleton, LEFT)) * 0.5
	_reach(skeleton, RIGHT, center + grip, _right_hand, Vector3(-0.8, -0.1, -0.7))
	before = _rotations(skeleton, LEFT)
	_reach(
		skeleton,
		LEFT,
		center + free_hand.lerp(grip - axis * BELOW, now.both),
		_left_hand,
		Vector3(0.8, -0.1, -0.7)
	)
	# Running, that arm is the clip's: it drives him on.
	_give_back(skeleton, LEFT, before, clampf(pace - 1.0, 0.0, 1.0) * float(not is_striking))
	EclipseFists.close_hand(skeleton, "r", fist)
	EclipseFists.close_hand(skeleton, "l", free_fist)


## A blow begins, that many seconds before it strikes, out of however he is now.
func strike_up(of_blow: EclipseBlows.Blow, seconds: float) -> void:
	_from = now.to(now, 0.0)
	_from.yaw = wrapf(now.yaw, -PI, PI)
	_from_at = -seconds
	_next = 0
	blow = of_blow
	clock = -seconds
	is_striking = true
	count += 1
	_bearing.set_off()


## Nothing is struck: he goes back to rest from where he is.
func let_go() -> void:
	if not is_striking or _next >= EclipseBlows.moments(blow).size():
		return

	_from = now.to(now, 0.0)
	_from.yaw = wrapf(now.yaw, -PI, PI)
	_from_at = maxf(clock, EclipseBlows.held_until(blow))
	clock = _from_at
	_next = EclipseBlows.moments(blow).size()
	_bearing.set_off()


## How long (s) the blow of now takes from the strike until he is himself again.
func whole_seconds() -> float:
	return EclipseBlows.held_until(blow) + RETURN


## 1 while he strikes, to 0 as he goes back.
func _blow_share() -> float:
	if not is_striking:
		return 0.0

	return 1.0 - smoothstep(0.0, RETURN, clock - EclipseBlows.held_until(blow))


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
	joined = 0.0
	bowed = 0.0
	proud = 1.0
	fist = 1.0
	free_fist = 1.0

	if age < DRAW_TIME and not is_striking:
		now = _rest()
		_draw_sword()
		return

	if is_striking:
		_strike()
	else:
		now = _rest()

	_tremble()
	grip = now.chest() * now.grip
	axis = (now.chest() * now.edge).normalized()
	free_hand = now.chest() * now.free


## Where the clock has got to between the moments of the blow.
func _strike() -> void:
	var all: Array = EclipseBlows.moments(blow)
	var next: EclipseBlows.Moment

	while _next < all.size() and clock >= all[_next].at:
		_from = all[_next]
		_from_at = _from.at
		_next += 1
		if not _from.feet.is_empty():
			_bearing.arrive(get_skeleton(), _from)

		if _next == all.size():
			_from = _from.to(_from, 0.0)
			_from.yaw = wrapf(_from.yaw, -PI, PI)

	if _next < all.size():
		next = all[_next]
		now = _from.to(next, EclipseBlows.eased(next.way, _share_to(next.at)))
		proud = 1.0 - smoothstep(0.0, 0.12, clock - _from_at) if _next == 0 else 0.0
		return

	now = _from.to(_rest(), smoothstep(0.0, 1.0, _share_to(_from_at + RETURN)))
	proud = 1.0 - _blow_share()

	if clock >= _from_at + RETURN:
		is_striking = false
		now = _rest()


## Held in a coil he strains against it, more and more.
func _tremble() -> void:
	if not is_striking or blow not in EclipseBlows.COILS:
		return

	var strain: float = STRAIN * smoothstep(0.1, EclipseBlows.TIGHT, clock)
	var shake: Vector3 = Vector3(
		sin(clock * 67.0), sin(clock * 53.0 + 1.0), sin(clock * 59.0 + 2.0)
	)

	now.grip += shake * strain
	now.free -= shake * strain
	now.hips += Vector3(shake.y, 0.0, shake.x) * strain * 0.3
	now.edge = (now.edge + shake * strain * 1.6).normalized()


func _share_to(at: float) -> float:
	return clampf((clock - _from_at) / maxf(at - _from_at, 0.001), 0.0, 1.0)


## The feet of the moment he goes to, or back under him, one and then the other.
func _step(skeleton: Skeleton3D) -> void:
	var all: Array = EclipseBlows.moments(blow)

	# An arm key does not start a new footstep. Keep a single plant across the cut.
	var next: int = _next
	while next < all.size() and all[next].feet.is_empty():
		next += 1
	if next < all.size():
		var last: int = _next - 1
		while last >= 0 and all[last].feet.is_empty():
			last -= 1
		var start: float = all[last].at if last >= 0 else _from_at
		_bearing.step_to(skeleton, all[next], inverse_lerp(start, all[next].at, clock))
	elif _next >= all.size():
		_bearing.step_back(skeleton, _share_to(_from_at + RETURN))


static func _rest() -> EclipseBlows.Moment:
	var rest: EclipseBlows.Moment = EclipseBlows.Moment.new()

	rest.grip = LOW
	rest.edge = LOW_EDGE.normalized()
	rest.free = FREE

	return rest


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
	bowed = smoothstep(0.05, 0.42, age) * (1.0 - smoothstep(0.62, 1.12, parting()))
	# The chest goes out with the sword, past where it stays.
	proud = 1.0 + 0.75 * sin(PI * smoothstep(0.75, DRAW_TIME - GATHER, parting()))
	fist = 1.0 - joined
	free_fist = smoothstep(0.35, 0.9, lower)
	now.grip = grip
	now.edge = axis
	now.free = free_hand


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

	if age < DRAW_TIME:
		return

	grip = grip.lerp(TRAILING, rush) + Vector3.BACK * STRIDE.x * swing_share
	axis = axis.normalized().slerp(TRAILING_EDGE.normalized(), rush)
	free_hand += Vector3.FORWARD * STRIDE.y * swing_share
	now.grip = grip
	now.edge = axis
	now.free = free_hand


## The fist round the blade; before, the palm down against the other.
func _right_hand(forearm: Vector3) -> Basis:
	# In a thrust the forearm is one line with the blade, and what is left across it is all rounding.
	var hold: Basis = (
		LeftArmGrip.grip_hand_basis(axis.normalized(), forearm, Vector3.DOWN).orthonormalized()
	)

	return hold.slerp(_palm(PALM_RIGHT), joined) if joined > 0.0 else hold


## The palm that lets go of the blade stays open towards it, and hangs closed in the end.
func _left_hand(forearm: Vector3) -> Basis:
	var thumb: Vector3 = now.chest() * Vector3(-0.35, 0.0, 1.0)
	var hanging: Basis = LeftArmGrip.grip_hand_basis(thumb, forearm).orthonormalized()
	var share: float = 1.0 - free_fist

	if now.both > 0.0:
		hanging = hanging.slerp(
			LeftArmGrip.grip_hand_basis(axis, forearm, Vector3.DOWN).orthonormalized(), now.both
		)

	return hanging.slerp(_palm(PALM_LEFT), share) if share > 0.0 else hanging


## A hand whose palm faces the other one, with the fingers that way.
static func _palm(fingers: Vector3) -> Basis:
	var along: Vector3 = fingers.normalized()
	var back: Vector3 = (Vector3.LEFT - along * along.dot(Vector3.LEFT)).normalized()

	return Basis(back, along, back.cross(along))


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
