class_name EclipseCharges
extends RefCounted
## The three held blows of the sword of black fire and the coils they are held in (EclipseBlows).

const WAY = EclipseBlows.Way
const BLOW = EclipseBlows.Blow
const Swing = preload("res://features/magic/eclipse_swing.gd")


static func write(moments: Dictionary[EclipseBlows.Blow, Array], rig: Skeleton3D) -> void:
	# The point at whoever is ahead and the arm drawn back as a bow; then all of him behind the point.
	var draw: EclipseBlows.Moment = EclipseBlows.at(
		0.22,
		WAY.GATHER,
		Vector3(-0.04, -0.24, -0.16),
		Vector4(-0.75, -0.45, 0.1, 0.0),
		[Vector3(-0.3, -0.02, -0.26), Vector3(0.93, 0.02, 0.36), Vector3(0.52, -0.03, 0.2)],
		[Vector4(0.13, 0.34, 0.1, 1), Vector4(-0.18, -0.34, -1.1, 1)]
	)
	moments[BLOW.COIL_THRUST] = [
		draw,
		EclipseBlows.tight(draw, Vector3(0.0, -0.13, -0.13), 0.12, Vector3(0.0, 0.0, -0.13)),
		EclipseBlows.later(
			EclipseBlows.tight(draw, Vector3(0.0, -0.13, -0.13), 0.12, Vector3(0.0, 0.0, -0.13)),
			9.0
		)
	]
	moments[BLOW.THRUST] = _thrust(rig)

	# The blade behind him, low, the back to the enemy; then level through all that is before him.
	var wound: EclipseBlows.Moment = EclipseBlows.at(
		0.25,
		WAY.GATHER,
		Vector3(-0.06, -0.33, -0.08),
		Vector4(-1.05, -0.75, 0.34, -0.12),
		[Vector3(-0.44, -0.2, -0.06), Vector3(-0.5, 0.0, -0.87), Vector3(0.3, -0.12, 0.42)],
		[Vector4(0.22, 0.3, 0.1, 1), Vector4(-0.24, -0.26, -1.2, 1)]
	)
	moments[BLOW.COIL_CRESCENT] = [
		wound,
		EclipseBlows.tight(wound, Vector3(0.0, -0.17, -0.09), 0.2, Vector3(0.04, -0.08, -0.16)),
		EclipseBlows.later(
			EclipseBlows.tight(wound, Vector3(0.0, -0.17, -0.09), 0.2, Vector3(0.04, -0.08, -0.16)),
			9.0
		)
	]
	moments[BLOW.CRESCENT] = _crescent(rig)

	# The arm straight up, the point to the sky, tall; and straight down until it points to the ground.
	var raised: EclipseBlows.Moment = EclipseBlows.at(
		0.3,
		WAY.GATHER,
		Vector3(0.0, 0.0, -0.02),
		Vector4(-0.1, -0.12, -0.16, 0.0),
		[Vector3(-0.12, 0.62, 0.02), Vector3(0.0, 1.0, 0.0), Vector3(0.42, -0.42, 0.12)],
		[Vector4(0.2, 0.16, 0.2, 1), Vector4(-0.22, -0.2, -0.5, 1)]
	)
	moments[BLOW.COIL_SUNDER] = [
		raised,
		EclipseBlows.tight(raised, Vector3(0.0, -0.17, -0.12), -0.2, Vector3(0.0, 0.08, -0.16)),
		EclipseBlows.later(
			EclipseBlows.tight(raised, Vector3(0.0, -0.17, -0.12), -0.2, Vector3(0.0, 0.08, -0.16)),
			9.0
		)
	]
	moments[BLOW.SUNDER] = _sunder(rig)


## As the thrust launches, let go with the left hand and drive the right arm straight out.
static func _thrust(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Great_Thrust")
	var draw := swing.sample(6, -4, WAY.GATHER, 1)
	var hit := swing.sample(11, 0, WAY.THROUGH, 0)
	var push := swing.sample(14, 8, WAY.SETTLE)
	draw.feet[1].y = 0.09
	for moment: EclipseBlows.Moment in [hit, push]:
		moment.both = 0.0
		moment.grip = moment.chest().inverse() * Vector3(-0.11, -0.04, 0.72)
		moment.edge = moment.chest().inverse() * Vector3.BACK
		moment.free = Vector3(0.41, -0.23, -0.27)
	return [
		draw,
		swing.sample(7, -3, WAY.THROW),
		swing.sample(8, -2, WAY.THROUGH),
		swing.sample(9, -1, WAY.THROUGH),
		hit,
		Swing.brace(hit),
		push,
		swing.sample(16, 13, WAY.THROW),
	]


## Mirror the two-handed sweep to leave the coil on the right. The flame cuts horizontally,
## so the edge passes through the belt instead of tilting up across the face.
static func _crescent(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Great_Horizontal")
	var hit := swing.sample(10, 0, WAY.THROUGH, 0)
	var arc := [
		swing.sample(6, -4, WAY.GATHER, 1),
		swing.sample(7, -3, WAY.THROW),
		swing.sample(8, -2, WAY.THROUGH),
		swing.sample(9, -1, WAY.THROUGH),
		hit,
		swing.sample(11, 3.5, WAY.THROUGH),
		swing.sample(13, 6, WAY.SETTLE),
		swing.sample(16, 12, WAY.CREEP),
	]
	for moment: EclipseBlows.Moment in arc:
		moment.hips.x *= -1.0
		moment.yaw *= -1.0
		moment.twist *= -1.0
		moment.side *= -1.0
		moment.grip.x *= -1.0
		moment.edge = Vector3(-moment.edge.x, 0.0, moment.edge.z).normalized()
	arc[0].feet[1].y = 0.03
	hit.grip = hit.grip.normalized() * 0.55
	arc.insert(5, Swing.brace(hit))
	return arc


## From the upright charge to a two-handed blow. The last turn of the wrists drives the
## point into the earth and holds it there as the wave travels away.
static func _sunder(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Great_Chop")
	var back := swing.sample(13, -4, WAY.GATHER, 1)
	var hit := swing.sample(17, 0, WAY.THROUGH, 0)
	var deep := swing.sample(20, 8, WAY.SETTLE)
	var end := swing.sample(23, 17, WAY.CREEP)
	back.feet[1].y = 0.05
	back.grip.y += 0.14
	for moment: EclipseBlows.Moment in [hit, deep, end]:
		moment.hips.y -= 0.11
		moment.grip.y -= 0.22
		moment.edge = moment.chest().inverse() * Vector3(0.0, -0.94, 0.34).normalized()
	return [
		back,
		swing.sample(14, -3, WAY.THROW),
		swing.sample(15, -2, WAY.THROUGH),
		swing.sample(16, -1, WAY.THROUGH),
		hit,
		Swing.brace(hit, 3),
		deep,
		end,
	]
