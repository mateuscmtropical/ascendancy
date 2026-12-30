extends RefCounted
## Read the actual two-handed clip on the hero's bind skeleton once. The same samples drive the
## hands, the body and the fire crescent. EclipseBearing keeps the feet in world space as the
## character advances. No second skeleton, animation player or per-frame track lookups.

const MELEE: AnimationLibrary = preload("res://art/animations/melee.glb")
const FPS: float = 30.0
const HIPS: StringName = &"pelvis"
const CHEST: StringName = &"spine_03"
const PALM: StringName = &"hand_r"
const LEGS: Array[StringName] = [&"foot_l", &"foot_r"]

var _rig: Skeleton3D
var _clip: Animation
var _turns: Dictionary[int, int] = {}
var _places: Dictionary[int, int] = {}
var _pose: Dictionary[int, Transform3D] = {}


func _init(rig: Skeleton3D, name: StringName) -> void:
	_rig = rig
	_clip = MELEE.get_animation(name)
	for index in _clip.get_track_count():
		var path: NodePath = _clip.track_get_path(index)
		if path.get_subname_count() != 1:
			continue
		var bone: int = rig.find_bone(path.get_subname(0))
		if bone < 0:
			continue
		match _clip.track_get_type(index):
			Animation.TYPE_ROTATION_3D:
				_turns[bone] = index
			Animation.TYPE_POSITION_3D:
				_places[bone] = index


## Source frames are fractional. A negative destination frame leads up to the hit at zero.
func sample(frame: float, at: float, way: EclipseBlows.Way, step: int = -1) -> EclipseBlows.Moment:
	_pose.clear()
	var seconds: float = frame / FPS
	var hips: Transform3D = _bone(HIPS, seconds)
	var waist: Basis = _turn(HIPS, hips)
	var trunk: Basis = _turn(CHEST, _bone(CHEST, seconds))
	var yaw: float = atan2(waist.z.x, waist.z.z)
	var facing: float = atan2(trunk.z.x, trunk.z.z)
	var local: Basis = Basis(Vector3.UP, -facing)
	var lean: float = asin(clampf(-trunk.z.y, -1.0, 1.0))
	var hand: Transform3D = _bone(PALM, seconds)
	var shoulders: Vector3 = (
		(_bone(&"upperarm_l", seconds).origin + _bone(&"upperarm_r", seconds).origin) * 0.5
	)
	var hips_shift: Vector3 = hips.origin - _rig.get_bone_global_rest(_rig.find_bone(HIPS)).origin
	# QuickCast already travels with this cut. Keep the crouch and only the reach over the knee.
	hips_shift.z *= 0.55
	hips_shift.y *= 0.82
	var feet: Array[Vector4] = []
	if step >= 0:
		for index in LEGS.size():
			var foot: Transform3D = _bone(LEGS[index], seconds)
			var turn: Basis = _turn(LEGS[index], foot)
			feet.append(
				Vector4(
					foot.origin.x, foot.origin.z, atan2(turn.z.x, turn.z.z), float(index == step)
				)
			)

	return EclipseBlows.at(
		at / FPS,
		way,
		hips_shift,
		Vector4(yaw, wrapf(facing - yaw, -PI, PI), lean, asin(clampf(-trunk.x.y, -1.0, 1.0))),
		[local * (hand.origin - shoulders), local * (hand.basis * WeaponHands.MAIN_GRIP_BASIS).y],
		feet
	)


## The sword bears on the contact for a couple of frames even on a miss. HitFreeze adds
## the pause only on impact. Holding the arm does not repeat the landing of the foot.
static func brace(hit: EclipseBlows.Moment, frames: int = 2) -> EclipseBlows.Moment:
	var held := EclipseBlows.later(hit, frames / FPS)
	held.feet = []
	held.way = EclipseBlows.Way.CREEP
	return held


## Hips (m), and turn, twist, lean and side of the trunk, whatever the clip has.
static func stand(moment: EclipseBlows.Moment, hips: Vector3, body: Vector4) -> void:
	moment.hips = hips
	moment.yaw = body.x
	moment.twist = body.y
	moment.lean = body.z
	moment.side = body.w


## The fists carried that much farther (m): the blade goes round his head, not through it.
static func clear(moment: EclipseBlows.Moment, farther: Vector3) -> void:
	moment.grip += farther


## Where each foot goes (EclipseBlows.Moment.feet); nothing, and it stands where it stood.
static func step(moment: EclipseBlows.Moment, left: Vector4, right: Vector4) -> void:
	moment.feet = [left, right]


## The point goes round that plane (from, ahead, to), that far at each moment.
static func draw(moments: Array, arc: Array[float], plane: Array[Vector3]) -> void:
	for index in moments.size():
		var angle: float = deg_to_rad(arc[index])
		var side: Vector3 = plane[0] if arc[index] > 0.0 else -plane[2]
		var way: Vector3 = plane[1] * cos(angle) + side * sin(angle)

		moments[index].edge = moments[index].chest().inverse() * way.normalized()


func _turn(bone: StringName, pose: Transform3D) -> Basis:
	return (
		(pose.basis * _rig.get_bone_global_rest(_rig.find_bone(bone)).basis.inverse())
		. orthonormalized()
	)


func _bone(name: StringName, seconds: float) -> Transform3D:
	return _global(_rig.find_bone(name), seconds)


func _global(bone: int, seconds: float) -> Transform3D:
	if bone < 0:
		return Transform3D.IDENTITY
	if not _pose.has(bone):
		var from: Transform3D = _rig.get_bone_rest(bone)
		if _turns.has(bone):
			from.basis = Basis(_clip.rotation_track_interpolate(_turns[bone], seconds))
		if _places.has(bone):
			from.origin = _clip.position_track_interpolate(_places[bone], seconds)
		_pose[bone] = _global(_rig.get_bone_parent(bone), seconds) * from
	return _pose[bone]
