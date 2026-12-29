class_name EclipseTaps
extends RefCounted
## The four blows of the taps of the sword of black fire, moment by moment (EclipseBlows).

const WAY = EclipseBlows.Way
const BLOW = EclipseBlows.Blow

const Swing = preload("res://features/magic/eclipse_swing.gd")


static func write(moments: Dictionary[EclipseBlows.Blow, Array], rig: Skeleton3D) -> void:
	moments[BLOW.CLEAVE] = _cleave(rig)
	moments[BLOW.REAP] = _reap(rig)
	moments[BLOW.RISE] = _rise(rig)
	moments[BLOW.CRUSH] = _crush(rig)


## Heavy_Diagonal_2H. The waist launches the blade on frame 8. Keep the edge behind until the
## shoulder comes round. At frame 12 let the longer blade point into the target, then spend six
## frames carrying its weight down past the opposite knee.
static func _cleave(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Heavy_Diagonal_2H")
	var load_up: EclipseBlows.Moment = swing.sample(5, -7, WAY.GATHER, 1)
	var fall: EclipseBlows.Moment = swing.sample(11, -1, WAY.THROUGH)
	var hit: EclipseBlows.Moment = swing.sample(12, 0, WAY.THROUGH, 0)
	var follow: EclipseBlows.Moment = swing.sample(15, 7, WAY.SETTLE)

	# Bring the rear foot under him before the forward step. The clip was made in place.
	load_up.feet[1].y += 0.43
	fall.edge = Basis(Vector3.UP, -0.74) * fall.edge
	hit.grip = hit.grip.normalized() * 0.51
	hit.edge = Basis(Vector3.UP, -0.82) * hit.edge
	var held: EclipseBlows.Moment = hit.to(swing.sample(12.18, 0, WAY.CREEP), 0.14)
	held.at = 2.0 / Swing.FPS
	held.way = WAY.CREEP
	follow.edge = follow.edge.lerp(Vector3(0.0, 0.42, 1.0), 0.28).normalized()
	return [
		load_up,
		swing.sample(8, -4, WAY.CREEP),
		swing.sample(9, -3, WAY.THROW),
		swing.sample(10, -2, WAY.THROW),
		fall,
		hit,
		held,
		swing.sample(13, 3.6, WAY.THROUGH),
		follow,
		swing.sample(20, 11, WAY.CREEP),
	]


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
