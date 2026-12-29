class_name EclipseTaps
extends RefCounted
## The four blows of the taps of the sword of black fire, moment by moment (EclipseBlows).

const WAY = EclipseBlows.Way
const BLOW = EclipseBlows.Blow

const Swing = preload("res://features/magic/eclipse_swing.gd")

## The plane of the cleave: where it comes from, where it strikes and where it goes.
const CLEAVE_FROM: Vector3 = Vector3(-0.6, 0.8, 0.0)
const CLEAVE_AHEAD: Vector3 = Vector3(0.0, -0.06, 1.0)
const CLEAVE_TO: Vector3 = Vector3(0.86, -0.33, 0.0)
## How far round it the blade is at each moment (degrees).
const CLEAVE_ARC: Array[float] = [
	128.0, 140.0, 134.0, 104.0, 52.0, 2.0, -3.0, -48.0, -92.0, -104.0
]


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

	for index in moments.size():
		_point(moments[index], CLEAVE_ARC[index])

	return moments


## Body added to what the clip has: hips (m), lean over the front knee and turn of the shoulders.
static func _weigh(moment: EclipseBlows.Moment, hips: Vector3, lean: float, twist: float) -> void:
	moment.hips += hips
	moment.lean += lean
	moment.twist += twist


## The blade that far (degrees) round the plane of the cleave, 0 straight ahead and + before it.
static func _point(moment: EclipseBlows.Moment, degrees: float) -> void:
	var angle: float = deg_to_rad(degrees)
	var side: Vector3 = CLEAVE_FROM if degrees > 0.0 else -CLEAVE_TO
	var way: Vector3 = CLEAVE_AHEAD * cos(angle) + side * sin(angle)

	moment.edge = moment.chest().inverse() * way.normalized()


## The weight left of the knee becomes the preparation of a sweep back to the right.
static func _reap(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Heavy_Sweep_2H")
	var load_up := swing.sample(6, -4.5, WAY.CREEP, 1)
	var hit := swing.sample(10, 0, WAY.THROUGH, 0)
	load_up.feet[1].y = 0.52
	load_up.hips.y += 0.06
	hit.feet[0].y = -0.22
	hit.grip = hit.grip.normalized() * 0.53
	hit.edge.y *= 0.24
	hit.edge = hit.edge.normalized()
	return [
		swing.sample(3, -9, WAY.GATHER),
		load_up,
		swing.sample(7, -3, WAY.THROW),
		swing.sample(8, -2, WAY.THROUGH),
		swing.sample(9, -1, WAY.THROUGH),
		hit,
		Swing.brace(hit),
		swing.sample(11, 3.5, WAY.THROUGH),
		swing.sample(13, 6, WAY.SETTLE),
		swing.sample(16, 10, WAY.CREEP),
	]


## Continue low on the right. Let the legs start the lift while the blade is still behind him.
static func _rise(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Heavy_Rising_2H")
	var load_up := swing.sample(10, -3.7, WAY.CREEP, 0)
	var hit := swing.sample(15.6, 0, WAY.THROUGH, 1)
	load_up.hips.y -= 0.06
	hit.grip = hit.grip.normalized() * 0.52
	return [
		swing.sample(6, -7.5, WAY.GATHER),
		load_up,
		swing.sample(12, -3, WAY.THROW),
		swing.sample(13, -2, WAY.THROUGH),
		swing.sample(14, -1, WAY.THROUGH),
		hit,
		Swing.brace(hit),
		swing.sample(17, 3.5, WAY.THROUGH),
		swing.sample(18, 5, WAY.SETTLE),
		swing.sample(20, 10, WAY.CREEP),
	]


## Catch the rising cut overhead. Step through, bring the shoulders down, then pull the
## longer sword out of the ground before blending to guard.
static func _crush(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Heavy_Chop_High_2H")
	var gather := swing.sample(5, -12, WAY.GATHER, 0)
	var load_up := swing.sample(9, -5, WAY.CREEP, 1)
	var hit := swing.sample(15, 0, WAY.THROUGH, 0)
	var sink := swing.sample(18, 7, WAY.SETTLE)
	gather.feet[0].y = 0.15
	load_up.feet[1].y = 0.55
	hit.feet[0].y = -0.22
	for moment: EclipseBlows.Moment in [hit, sink]:
		moment.grip.y -= 0.10
		moment.edge = Vector3(0.0, -0.55, 0.84).normalized()
		moment.hips.y -= 0.08
	return [
		gather,
		load_up,
		swing.sample(11, -3.5, WAY.THROW),
		swing.sample(12, -2.5, WAY.THROUGH),
		swing.sample(13, -1.5, WAY.THROUGH),
		swing.sample(14, -0.7, WAY.THROUGH),
		hit,
		Swing.brace(hit, 3),
		sink,
		swing.sample(20, 15, WAY.THROW),
		swing.sample(24, 18, WAY.SETTLE),
	]
