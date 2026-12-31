class_name BowPose
extends SkeletonModifier3D
## The arms of who holds the spirit bow (BowSpell), over whatever the body is doing: the left one
## carries it low and, to shoot, goes out straight to where the sight looks, up and down included;
## the right one takes the string, draws it to the cheek and flies open behind him as it lets go.
## The trunk leans with the aim, and the whole body turns round itself or over backwards when the
## shot asks for it (BowDance). Solved in the frame it is drawn, last of the modifiers, with the
## arms of LeftArmGrip.

const CHEST_BONES: Array[StringName] = [&"spine_01", &"spine_02", &"spine_03"]
const HEAD_BONES: Array[StringName] = [&"neck_01", &"Head"]
const LEFT: Array[StringName] = [&"upperarm_l", &"lowerarm_l", &"hand_l"]
const RIGHT: Array[StringName] = [&"upperarm_r", &"lowerarm_r", &"hand_r"]
## How much of the arm is stretched, pushing the bow.
const STRETCH: float = 0.965
## Where the bow hangs with nothing to shoot, and which way its top points (+X left,
## +Z ahead): out to the side, where the back does not hide it.
const LOW_WAY: Vector3 = Vector3(0.72, -0.68, 0.26)
const LOW_UP: Vector3 = Vector3(0.2, 0.62, 0.76)
const LOW_STRETCH: float = 0.9
## The bow leans to the right when it shoots, as every archer holds it, and here enough for the top
## of it to come out from behind him: upright, his back hid all of it from the camera (rad).
const CANT: float = 0.8
## The bend of the elbows, in the body: the left one out and down. The right one goes back along the
## arrow, a little up and out: pointing to the side the arm ended at the shoulder for who saw him
## from there.
const LEFT_POLE: Vector3 = Vector3(0.7, -0.7, 0.1)
const RIGHT_POLE: Vector3 = Vector3(-0.3, 0.32, 0.0)
## How far over the shoulder (m) the fist of the bow goes, for the string to come to the cheek.
const AIM_RISE: float = 0.13
## Where the right hand flies to when the string is gone, from its shoulder: behind, a little up.
const FLUNG_BACK: float = 0.86
const FLUNG_UP: float = 0.28
const HIPS: StringName = &"pelvis"
## How far the trunk turns the right shoulder back when the clip under it did not (rad).
const TWIST: float = 0.8

## 0 to 1: the bow is in the hand; it is aimed; the string is drawn (the hand, that comes back later
## than the string).
var held: float = 0.0
var aim: float = 0.0
var pull: float = 0.0
## 0 to 1: the right hand let go and is thrown open.
var flung: float = 0.0
## How far (rad) the body has turned round itself and over backwards.
var spin: float = 0.0
var flip: float = 0.0
var tilt: Vector2
## Where it shoots, in the world.
var way: Vector3 = Vector3.FORWARD


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton: Skeleton3D = get_skeleton()
	var turn: Basis
	var ahead: Vector3
	var bow_up: Vector3
	var before: Array[Quaternion]

	if skeleton == null or held <= 0.0 or skeleton.find_bone(LEFT[0]) < 0:
		return

	_turn_over(skeleton)
	turn = skeleton.global_basis.orthonormalized()
	ahead = (turn.inverse() * way).normalized()
	_lean(skeleton, ahead)
	bow_up = _up_of(ahead)
	before = _rotations(skeleton, LEFT)
	_reach(
		skeleton,
		LEFT,
		(
			_shoulder(skeleton, LEFT)
			+ _low(ahead) * _length(skeleton, LEFT) * lerpf(LOW_STRETCH, STRETCH, aim)
			+ Vector3.UP * AIM_RISE * aim
		),
		LOW_UP.normalized().slerp(bow_up, aim) if aim > 0.0 else LOW_UP.normalized(),
		LEFT_POLE,
		_low(ahead)
	)
	_mix(skeleton, LEFT, before, held)

	if aim <= 0.0:
		return

	before = _rotations(skeleton, RIGHT)
	_reach(
		skeleton,
		RIGHT,
		_nock(skeleton).lerp(_thrown(skeleton, ahead), flung),
		bow_up,
		RIGHT_POLE - ahead
	)
	_mix(skeleton, RIGHT, before, aim)


## The whole body round its own hips, whatever the clip has in them.
func _turn_over(skeleton: Skeleton3D) -> void:
	if not is_zero_approx(spin):
		CastTension.turn_in_body(skeleton, HIPS, Vector3.UP, spin)

	if not is_zero_approx(flip):
		CastTension.turn_in_body(skeleton, HIPS, Vector3.RIGHT, flip)


func _thrown(skeleton: Skeleton3D, ahead: Vector3) -> Vector3:
	return (
		_shoulder(skeleton, RIGHT)
		+ (
			(Vector3.UP * FLUNG_UP - ahead * FLUNG_BACK + Vector3.LEFT * 0.25).normalized()
			* _length(skeleton, RIGHT)
			* 0.94
		)
	)


## The transform of the bow in the world: its grip in the fist, +Y up the bow, -Z ahead.
static func bow_transform(skeleton: Skeleton3D) -> Transform3D:
	var hand: Transform3D = (
		skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(LEFT[2]))
	)
	var bone: Basis = hand.basis.orthonormalized()

	return Transform3D(
		Basis(bone.x, bone.z, -bone.y), hand.origin + bone * WeaponHands.OFF_GRIP_OFFSET
	)


func _low(ahead: Vector3) -> Vector3:
	return LOW_WAY.normalized().slerp(ahead, smoothstep(0.0, 1.0, aim)).normalized()


## The trunk leans up and down with the aim and, if it is square to it, turns the shoulder back;
## the head looks along the arrow.
func _lean(skeleton: Skeleton3D, ahead: Vector3) -> void:
	var pitch: float = asin(clampf(ahead.y, -0.9, 0.9))
	var side: Vector3 = ahead.cross(Vector3.UP).normalized()
	var chest: Vector3 = _across(skeleton)
	var missing: float = clampf(TWIST - absf(asin(clampf(-chest.z, -1.0, 1.0))), 0.0, TWIST)

	for bone in CHEST_BONES:
		CastTension.turn_in_body(skeleton, bone, ahead, tilt.y * aim / CHEST_BONES.size())
		CastTension.turn_in_body(skeleton, bone, side, pitch * 0.55 / CHEST_BONES.size() * aim)
		CastTension.turn_in_body(skeleton, bone, Vector3.UP, -missing / CHEST_BONES.size() * aim)

	for bone in HEAD_BONES:
		var look: Vector3 = _face(skeleton)
		var turn: Quaternion = Quaternion(look, ahead)

		CastTension.turn_in_body(
			skeleton,
			bone,
			turn.get_axis().normalized() if turn.get_angle() > 0.01 else Vector3.UP,
			clampf(turn.get_angle(), 0.0, 1.0) * 0.5 * aim
		)


## From the right shoulder to the left one.
func _across(skeleton: Skeleton3D) -> Vector3:
	return _shoulder(skeleton, RIGHT).direction_to(_shoulder(skeleton, LEFT))


func _face(skeleton: Skeleton3D) -> Vector3:
	var head: int = skeleton.find_bone(HEAD_BONES[1])
	var turned: Basis = (
		skeleton.get_bone_global_pose(head).basis.orthonormalized()
		* skeleton.get_bone_global_rest(head).basis.orthonormalized().inverse()
	)

	return (turned * Vector3.BACK).normalized()


func _up_of(ahead: Vector3) -> Vector3:
	var side: Vector3 = ahead.cross(Vector3.UP).normalized()

	return side.cross(ahead).normalized().rotated(ahead, CANT + tilt.x)


## Where the string is now, behind the grip.
func _nock(skeleton: Skeleton3D) -> Vector3:
	var hand: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(LEFT[2]))
	var bone: Basis = hand.basis.orthonormalized()
	var behind: float = BowShape.REST_METRES + pull * MagicArrow.DRAW_METRES

	return hand.origin + bone * WeaponHands.OFF_GRIP_OFFSET - bone.y * behind


## The palm of that arm at point, its fingers across `up`, the elbow to pole. The fist goes on along
## the forearm or, with `along`, that way whatever the forearm does: the bow shoots straight.
func _reach(
	skeleton: Skeleton3D,
	bones: Array[StringName],
	point: Vector3,
	up: Vector3,
	pole: Vector3,
	along: Vector3 = Vector3.ZERO
) -> void:
	var shoulder: Vector3 = _shoulder(skeleton, bones)
	var lengths: Vector2 = _lengths(skeleton, bones)
	var forearm: Vector3 = shoulder.direction_to(point)
	var palm: Vector3 = (
		WeaponHands.OFF_GRIP_OFFSET if bones == LEFT else WeaponHands.MAIN_GRIP_OFFSET
	)
	var hand: Basis
	var bend: PackedVector3Array
	var hinge: Vector3

	for _round in 5:
		hand = LeftArmGrip.grip_hand_basis(up, forearm if along.is_zero_approx() else along)
		bend = LeftArmGrip.solve_two_bone(
			shoulder, point - hand * palm, lengths.x, lengths.y, pole.normalized()
		)
		forearm = bend[0].direction_to(bend[1])

	hinge = (bend[0] - (shoulder + bend[1]) * 0.5).cross(bend[1] - shoulder)

	if hinge.length_squared() < 0.000001:
		hinge = pole.cross(forearm)

	hinge = hinge.normalized()
	LeftArmGrip._set_bone_global_basis(
		skeleton,
		skeleton.find_bone(bones[0]),
		LeftArmGrip.frame_from(hinge, shoulder.direction_to(bend[0]))
	)
	LeftArmGrip._set_bone_global_basis(
		skeleton, skeleton.find_bone(bones[1]), LeftArmGrip.frame_from(hinge, forearm)
	)
	LeftArmGrip._set_bone_global_basis(
		skeleton,
		skeleton.find_bone(bones[2]),
		LeftArmGrip.grip_hand_basis(up, forearm if along.is_zero_approx() else along)
	)


static func _shoulder(skeleton: Skeleton3D, bones: Array[StringName]) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bones[0])).origin


static func _lengths(skeleton: Skeleton3D, bones: Array[StringName]) -> Vector2:
	return Vector2(
		skeleton.get_bone_rest(skeleton.find_bone(bones[1])).origin.length(),
		skeleton.get_bone_rest(skeleton.find_bone(bones[2])).origin.length()
	)


static func _length(skeleton: Skeleton3D, bones: Array[StringName]) -> float:
	var lengths: Vector2 = _lengths(skeleton, bones)

	return lengths.x + lengths.y


static func _rotations(skeleton: Skeleton3D, bones: Array[StringName]) -> Array[Quaternion]:
	var turns: Array[Quaternion] = []

	for bone in bones:
		turns.append(skeleton.get_bone_pose_rotation(skeleton.find_bone(bone)))

	return turns


## From what the clip had to what was solved, that much of the way.
static func _mix(
	skeleton: Skeleton3D, bones: Array[StringName], before: Array[Quaternion], share: float
) -> void:
	if share >= 1.0:
		return

	for index in bones.size():
		var bone: int = skeleton.find_bone(bones[index])

		skeleton.set_bone_pose_rotation(
			bone, before[index].slerp(skeleton.get_bone_pose_rotation(bone), share)
		)
