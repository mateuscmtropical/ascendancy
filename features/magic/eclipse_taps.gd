class_name EclipseTaps
extends RefCounted
## The four blows of the taps of the sword of black fire, moment by moment (EclipseBlows).

const WAY = EclipseBlows.Way
const BLOW = EclipseBlows.Blow

const Swing = preload("res://features/magic/eclipse_swing.gd")

## The plane of each blow: where the point comes from, where it strikes and where it goes. How far
## round it the blade is at each moment (degrees, + before the strike).
const CLEAVE_PLANE: Array[Vector3] = [
	Vector3(-0.6, 0.8, 0.0), Vector3(0.0, -0.06, 1.0), Vector3(0.86, -0.33, 0.0)
]
const CLEAVE_ARC: Array[float] = [128.0, 140.0, 134.0, 104.0, 52.0, 2.0, -3.0, -48.0, -92.0, -104.0]
const REAP_PLANE: Array[Vector3] = [
	Vector3(0.96, -0.2, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-0.98, 0.12, 0.0)
]
const REAP_ARC: Array[float] = [120.0, 142.0, 138.0, 66.0, 4.0, -2.0, -82.0, -132.0, -146.0]
const RISE_PLANE: Array[Vector3] = [
	Vector3(-0.62, -0.42, 0.0), Vector3(0.0, 0.1, 1.0), Vector3(0.34, 0.94, 0.0)
]
const RISE_ARC: Array[float] = [118.0, 132.0, 120.0, 52.0, 4.0, -2.0, -84.0, -112.0, -120.0]
const CRUSH_PLANE: Array[Vector3] = [
	Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, -1.0, 0.0)
]
const CRUSH_ARC: Array[float] = [118.0, 150.0, 172.0, 128.0, 48.0, -30.0, -32.0, -33.0, -32.0, 14.0]


static func write(moments: Dictionary[EclipseBlows.Blow, Array], rig: Skeleton3D) -> void:
	moments[BLOW.CLEAVE] = _cleave(rig)
	moments[BLOW.REAP] = _reap(rig)
	moments[BLOW.RISE] = _rise(rig)
	moments[BLOW.CRUSH] = _crush(rig)


## Heavy_Diagonal_2H, driven far past the clip. He sits on the rear leg with his back half turned,
## lunges with both feet, and the trunk falls over the front knee behind the blade. The point goes
## round one slanted plane, from over his right shoulder to the ground by his left foot.
static func _cleave(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Heavy_Diagonal_2H")
	var load_up: EclipseBlows.Moment = swing.sample(5, -7, WAY.GATHER, 1)
	var wound: EclipseBlows.Moment = swing.sample(7, -4, WAY.CREEP)
	var hit: EclipseBlows.Moment = swing.sample(12, 0, WAY.THROUGH, 0)
	var follow: EclipseBlows.Moment = swing.sample(15, 6, WAY.SETTLE)
	var low: EclipseBlows.Moment = swing.sample(16, 13, WAY.CREEP)

	load_up.feet[1] = Vector4(-0.27, -0.42, -0.95, 1.0)
	_weigh(load_up, Vector3(-0.06, -0.15, -0.14), -0.04, -0.3)
	_weigh(wound, Vector3(-0.07, -0.2, -0.16), 0.02, -0.42)
	# Wound up he stands on both feet until the hips let go.
	wound.feet = [Vector4.ZERO, Vector4.ZERO]
	# Both feet leave the ground in the lunge. The rear one lands dragged behind him.
	hit.feet[1] = Vector4(-0.26, -0.66, -0.7, 1.0)
	hit.grip = hit.grip.normalized() * 0.54
	_weigh(hit, Vector3(0.0, -0.14, 0.06), 0.26, 0.12)
	_weigh(follow, Vector3(0.03, -0.17, 0.1), 0.42, 0.2)
	_weigh(low, Vector3(0.03, -0.19, 0.1), 0.45, 0.2)

	var held: EclipseBlows.Moment = Swing.brace(hit)
	var moments: Array = [
		load_up,
		wound,
		swing.sample(9, -3, WAY.THROW),
		swing.sample(10, -2, WAY.THROW),
		swing.sample(11, -1, WAY.THROUGH),
		hit,
		held,
		swing.sample(13, 3.5, WAY.THROUGH),
		follow,
		low,
	]
	_weigh(moments[2], Vector3(-0.03, -0.14, -0.08), 0.08, -0.25)
	_weigh(moments[3], Vector3(0.0, -0.08, 0.0), 0.14, 0.0)
	_weigh(moments[4], Vector3(0.0, -0.11, 0.04), 0.2, 0.1)
	_weigh(moments[7], Vector3(0.02, -0.14, 0.08), 0.34, 0.16)

	_draw(moments, CLEAVE_ARC, CLEAVE_PLANE)

	return moments


## Body added to what the clip has: hips (m), lean over the front knee and turn of the shoulders.
static func _weigh(moment: EclipseBlows.Moment, hips: Vector3, lean: float, twist: float) -> void:
	moment.hips += hips
	moment.lean += lean
	moment.twist += twist


## Out of the low end of the cleave: he sinks on the knee he is on and winds his back up round it,
## then the hips let go, the other leg goes through and the blade is dragged all round him.
static func _reap(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Heavy_Sweep_2H")
	var moments: Array = [
		swing.sample(3, -8, WAY.GATHER),
		swing.sample(5, -4.6, WAY.CREEP),
		swing.sample(7, -2.8, WAY.THROW),
		swing.sample(9, -1.1, WAY.THROUGH),
		swing.sample(10, 0, WAY.THROUGH, 1),
		swing.sample(11, 3.5, WAY.THROUGH),
		swing.sample(13, 7, WAY.SETTLE),
		swing.sample(16, 12, WAY.CREEP),
	]

	_step(moments[0], Vector4.ZERO, Vector4.ZERO)
	_step(moments[1], Vector4.ZERO, Vector4.ZERO)
	_step(moments[4], Vector4(0.27, -0.62, 0.75, 1.0), Vector4(-0.17, 0.5, -0.3, 1.0))
	moments[4].grip = moments[4].grip.normalized() * 0.53
	_stand(moments[0], Vector3(0.06, -0.42, 0.08), Vector4(0.6, 0.55, 0.6, 0.12))
	_stand(moments[1], Vector3(0.08, -0.47, 0.04), Vector4(0.78, 0.7, 0.68, 0.16))
	_stand(moments[2], Vector3(0.04, -0.36, 0.14), Vector4(0.25, 0.68, 0.5, 0.06))
	_stand(moments[3], Vector3(0.0, -0.33, 0.14), Vector4(-0.1, 0.38, 0.42, -0.04))
	_stand(moments[4], Vector3(-0.02, -0.37, 0.12), Vector4(-0.3, 0.12, 0.44, -0.1))
	_stand(moments[5], Vector3(-0.05, -0.4, 0.14), Vector4(-0.55, -0.35, 0.5, -0.14))
	_stand(moments[6], Vector3(-0.07, -0.43, 0.12), Vector4(-0.68, -0.62, 0.55, -0.18))
	_stand(moments[7], Vector3(-0.07, -0.44, 0.1), Vector4(-0.72, -0.7, 0.58, -0.18))
	moments.insert(5, Swing.brace(moments[4]))
	_draw(moments, REAP_ARC, REAP_PLANE)

	return moments


## Up from the ground behind him: the legs drive it, the blade comes last and takes him up on his
## toes with it.
static func _rise(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Heavy_Rising_2H")
	var moments: Array = [
		swing.sample(7, -7.2, WAY.GATHER),
		swing.sample(10, -4, WAY.CREEP),
		swing.sample(12, -2.6, WAY.THROW),
		swing.sample(14, -1, WAY.THROUGH),
		swing.sample(15.6, 0, WAY.THROUGH, 0),
		swing.sample(17, 3, WAY.THROUGH),
		swing.sample(18, 5.5, WAY.SETTLE),
		swing.sample(20, 10, WAY.CREEP),
	]

	_step(moments[0], Vector4.ZERO, Vector4.ZERO)
	_step(moments[1], Vector4.ZERO, Vector4.ZERO)
	_step(moments[4], Vector4(0.18, 0.44, 0.2, 1.0), Vector4(-0.26, -0.56, -0.7, 1.0))
	moments[4].grip = moments[4].grip.normalized() * 0.52
	_stand(moments[0], Vector3(-0.07, -0.42, 0.02), Vector4(-0.74, -0.62, 0.62, -0.17))
	_stand(moments[1], Vector3(-0.07, -0.46, -0.02), Vector4(-0.82, -0.68, 0.7, -0.18))
	_stand(moments[2], Vector3(-0.03, -0.3, 0.08), Vector4(-0.45, -0.6, 0.44, -0.12))
	_stand(moments[3], Vector3(0.0, -0.2, 0.14), Vector4(-0.2, -0.3, 0.2, -0.04))
	_stand(moments[4], Vector3(0.0, -0.13, 0.16), Vector4(-0.02, -0.05, 0.06, 0.02))
	_stand(moments[5], Vector3(0.02, -0.05, 0.16), Vector4(0.25, 0.25, -0.12, 0.08))
	_stand(moments[6], Vector3(0.03, -0.02, 0.14), Vector4(0.35, 0.4, -0.22, 0.12))
	_stand(moments[7], Vector3(0.03, -0.04, 0.12), Vector4(0.36, 0.42, -0.26, 0.12))
	moments.insert(5, Swing.brace(moments[4]))
	_draw(moments, RISE_ARC, RISE_PLANE)

	return moments


## The raised blade is not let down: he sinks under it, leaves the ground with it hanging down his
## back and comes down with all of himself on it, to one knee. It stays in the ground until he
## wrenches it out.
static func _crush(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Heavy_Chop_High_2H")
	var moments: Array = [
		swing.sample(6, -13, WAY.GATHER),
		swing.sample(9, -8, WAY.THROW, 0),
		swing.sample(10, -4, WAY.SETTLE, 0),
		swing.sample(12, -2, WAY.THROW),
		swing.sample(14, -0.8, WAY.THROUGH),
		swing.sample(15, 0, WAY.THROUGH, 0),
		swing.sample(18, 8, WAY.SETTLE),
		swing.sample(18, 14, WAY.CREEP),
		swing.sample(24, 19, WAY.SETTLE),
	]

	_step(moments[0], Vector4.ZERO, Vector4.ZERO)
	_step(moments[1], Vector4(0.15, 0.3, 0.1, 1.0), Vector4(-0.17, -0.34, -0.3, 1.0))
	moments[1].leap = 0.3
	_step(moments[2], Vector4(0.16, 0.36, 0.1, 1.0), Vector4(-0.18, -0.36, -0.3, 1.0))
	moments[2].leap = 0.42
	_step(moments[5], Vector4(0.2, 0.42, 0.15, 1.0), Vector4(-0.2, -0.5, -0.35, 1.0))
	_stand(moments[0], Vector3(0.0, -0.3, 0.02), Vector4(0.1, 0.15, 0.1, 0.0))
	_stand(moments[1], Vector3(0.0, 0.24, 0.02), Vector4(-0.06, -0.1, -0.24, 0.0))
	_stand(moments[2], Vector3(0.0, 0.34, 0.0), Vector4(-0.1, -0.16, -0.4, 0.0))
	_stand(moments[3], Vector3(0.0, 0.16, 0.06), Vector4(-0.04, -0.08, 0.1, 0.0))
	_stand(moments[4], Vector3(0.0, -0.18, 0.1), Vector4(0.0, 0.0, 0.5, 0.0))
	_stand(moments[5], Vector3(0.0, -0.44, 0.08), Vector4(0.04, 0.05, 0.78, 0.0))
	_stand(moments[6], Vector3(0.0, -0.47, 0.06), Vector4(0.04, 0.05, 0.84, 0.0))
	_stand(moments[7], Vector3(0.0, -0.45, 0.0), Vector4(0.0, 0.05, 0.7, 0.0))
	_stand(moments[8], Vector3(0.0, -0.2, -0.02), Vector4(-0.2, -0.1, 0.2, 0.0))
	moments.insert(6, Swing.brace(moments[5], 3))
	_draw(moments, CRUSH_ARC, CRUSH_PLANE)

	return moments


## Hips (m), and turn, twist, lean and side of the trunk, whatever the clip has.
static func _stand(moment: EclipseBlows.Moment, hips: Vector3, body: Vector4) -> void:
	moment.hips = hips
	moment.yaw = body.x
	moment.twist = body.y
	moment.lean = body.z
	moment.side = body.w


## Where each foot goes (EclipseBlows.Moment.feet); nothing, and it stands where it stood.
static func _step(moment: EclipseBlows.Moment, left: Vector4, right: Vector4) -> void:
	moment.feet = [left, right]


## The point goes round that plane (from, ahead, to), that far at each moment.
static func _draw(moments: Array, arc: Array[float], plane: Array[Vector3]) -> void:
	for index in moments.size():
		var angle: float = deg_to_rad(arc[index])
		var side: Vector3 = plane[0] if arc[index] > 0.0 else -plane[2]
		var way: Vector3 = plane[1] * cos(angle) + side * sin(angle)

		moments[index].edge = moments[index].chest().inverse() * way.normalized()
