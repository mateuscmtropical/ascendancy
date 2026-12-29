class_name EclipseCharges
extends RefCounted
## The three held blows of the sword of black fire and the coils they are held in (EclipseBlows).

const WAY = EclipseBlows.Way
const BLOW = EclipseBlows.Blow
const Swing = preload("res://features/magic/eclipse_swing.gd")

## How far round its plane the blade is at each moment (degrees, + before the strike).
const CRESCENT_PLANE: Array[Vector3] = [
	Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.1, 0.0)
]
const CRESCENT_ARC: Array[float] = [146.0, 156.0, 136.0, 70.0, 2.0, -4.0, -94.0, -142.0, -154.0]
const SUNDER_PLANE: Array[Vector3] = [
	Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, -1.0, 0.0)
]
const SUNDER_ARC: Array[float] = [112.0, 150.0, 176.0, 84.0, -64.0, -65.0, -66.0, -65.0]


static func write(moments: Dictionary[EclipseBlows.Blow, Array], rig: Skeleton3D) -> void:
	# The point at whoever is ahead, drawn back beside his cheek as an arrow on its string; the other
	# arm goes out before him, below the blade, and shows it the way. All his weight sits behind.
	moments[BLOW.COIL_THRUST] = _coil(
		0.24,
		[Vector3(0.0, -0.2, -0.12), Vector3(0.0, -0.32, -0.2)],
		[Vector4(-0.7, -0.35, 0.02, 0.0), Vector4(-0.82, -0.42, 0.06, 0.0)],
		[Vector3(-0.31, 0.12, -0.2), Vector3(-0.32, 0.14, -0.3)],
		[Vector3(0.02, -0.02, 1.0), Vector3(0.02, -0.05, 1.0)],
		[Vector4(0.16, 0.46, 0.1, 1), Vector4(-0.2, -0.5, -1.1, 1)]
	)
	_reach_out(moments[BLOW.COIL_THRUST], Vector3(0.0, -0.08, 0.78))
	moments[BLOW.THRUST] = _thrust(rig)

	# The blade behind him, low, the back to the enemy; then level through all that is before him.
	moments[BLOW.COIL_CRESCENT] = _coil(
		0.26,
		[Vector3(0.0, -0.22, 0.0), Vector3(0.0, -0.34, -0.03)],
		[Vector4(-0.7, -0.45, 0.16, 0.0), Vector4(-0.82, -0.55, 0.2, 0.0)],
		[Vector3(-0.36, -0.36, -0.16), Vector3(-0.38, -0.36, -0.22)],
		[Vector3(-0.72, 0.02, -0.7), Vector3(-0.62, 0.1, -0.78)],
		[Vector4(0.24, 0.42, 0.1, 1), Vector4(-0.28, -0.44, -1.2, 1)]
	)
	moments[BLOW.CRESCENT] = _crescent(rig)

	# Both fists over his head and the blade straight up to the sky, the feet planted wide, the chest
	# open: a pillar, that sinks as it takes in all it is about to bring down.
	moments[BLOW.COIL_SUNDER] = _coil(
		0.3,
		[Vector3(0.0, -0.05, 0.0), Vector3(0.0, -0.12, 0.0)],
		[Vector4(-0.12, -0.08, -0.04, 0.0), Vector4(-0.14, -0.1, -0.1, 0.0)],
		[Vector3(-0.03, 0.46, 0.18), Vector3(-0.03, 0.52, 0.14)],
		[Vector3(0.0, 1.0, 0.04), Vector3(0.0, 1.0, -0.04)],
		[Vector4(0.36, 0.14, 0.45, 1), Vector4(-0.36, -0.14, -0.6, 1)]
	)
	moments[BLOW.SUNDER] = _sunder(rig)


## Taken up by when, drawn to the very end by TIGHT and held there, trembling (EclipsePose). Hips,
## trunk, fist and blade of the two moments; the hands stay together. The fist and the way of the
## blade are his own, not of the chest: ahead is whoever he strikes, however he is turned.
static func _coil(
	when: float,
	hips: Array[Vector3],
	trunk: Array[Vector4],
	fist: Array[Vector3],
	blade: Array[Vector3],
	feet: Array[Vector4]
) -> Array:
	var made: Array = []

	for index in 2:
		var moment := EclipseBlows.at(
			when if index == 0 else EclipseBlows.TIGHT,
			WAY.GATHER if index == 0 else WAY.CREEP,
			hips[index],
			trunk[index],
			[Vector3.ZERO, Vector3.UP],
			feet
		)

		moment.grip = moment.chest().inverse() * fist[index]
		moment.edge = moment.chest().inverse() * blade[index].normalized()
		made.append(moment)

	made.append(EclipseBlows.later(made[1], 9.0))

	return made


## The left hand lets go and points there.
static func _reach_out(coil: Array, hand: Vector3) -> void:
	for moment: EclipseBlows.Moment in coil:
		moment.both = 0.0
		moment.free = moment.chest().inverse() * hand


## He lets go with the left hand and all of him goes in one line behind the point: the leg he sat on
## drives, the other shoulder is thrown back and the front knee takes what is left.
static func _thrust(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Great_Thrust")
	var moments: Array = [
		swing.sample(6, -6, WAY.GATHER),
		swing.sample(7, -3, WAY.THROW),
		swing.sample(9, -1.2, WAY.THROUGH),
		swing.sample(11, 0, WAY.THROUGH, 0),
		swing.sample(14, 8, WAY.SETTLE),
		swing.sample(16, 14, WAY.CREEP),
	]

	Swing.step(moments[0], Vector4.ZERO, Vector4.ZERO)
	Swing.step(moments[3], Vector4(0.24, -0.78, 0.85, 1.0), Vector4(-0.12, 0.6, -0.12, 1.0))
	Swing.stand(moments[0], Vector3(-0.05, -0.5, -0.16), Vector4(-0.8, -0.5, 0.5, 0.0))
	Swing.stand(moments[1], Vector3(-0.02, -0.42, 0.06), Vector4(-0.5, -0.4, 0.52, 0.0))
	Swing.stand(moments[2], Vector3(0.0, -0.38, 0.16), Vector4(0.1, 0.0, 0.5, 0.0))
	Swing.stand(moments[3], Vector3(0.0, -0.4, 0.2), Vector4(0.55, 0.4, 0.46, 0.0))
	Swing.stand(moments[4], Vector3(0.0, -0.45, 0.25), Vector4(0.6, 0.46, 0.54, 0.0))
	Swing.stand(moments[5], Vector3(0.0, -0.46, 0.24), Vector4(0.58, 0.44, 0.56, 0.0))
	_aim(moments[0], Vector3(-0.32, 0.08, -0.32), 0.0)
	_aim(moments[1], Vector3(-0.3, 0.02, -0.06), 0.0)
	_aim(moments[2], Vector3(-0.2, -0.02, 0.42), 0.0)
	_aim(moments[3], Vector3(-0.09, -0.02, 0.74), 0.0)
	_aim(moments[4], Vector3(-0.09, -0.04, 0.75), 0.0)
	_aim(moments[5], Vector3(-0.09, -0.06, 0.73), 0.0)
	moments.insert(4, Swing.brace(moments[3]))

	return moments


## The hand there from the middle of his shoulders and the point straight ahead of him.
static func _aim(moment: EclipseBlows.Moment, hand: Vector3, both: float) -> void:
	moment.both = both
	moment.grip = moment.chest().inverse() * hand
	moment.edge = moment.chest().inverse() * Vector3(0.0, -0.02, 1.0)
	moment.free = Vector3(0.42, -0.2, -0.4)


## Mirror the two-handed sweep to leave the coil on the right. The flame cuts level at the belt, he
## goes round under it and ends with his back to them, as low as he began.
static func _crescent(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Great_Horizontal")
	var moments: Array = [
		swing.sample(6, -7, WAY.GATHER),
		swing.sample(6.5, -3.6, WAY.CREEP),
		swing.sample(8, -2, WAY.THROW),
		swing.sample(9, -1, WAY.THROUGH),
		swing.sample(10, 0, WAY.THROUGH, 0),
		swing.sample(11, 3.5, WAY.THROUGH),
		swing.sample(13, 7, WAY.SETTLE),
		swing.sample(16, 14, WAY.CREEP),
	]

	for moment: EclipseBlows.Moment in moments:
		moment.grip.x *= -1.0

	Swing.step(moments[0], Vector4.ZERO, Vector4.ZERO)
	Swing.step(moments[1], Vector4.ZERO, Vector4.ZERO)
	Swing.step(moments[4], Vector4(0.36, -0.46, 1.0, 1.0), Vector4(-0.32, 0.46, 0.1, 1.0))
	Swing.stand(moments[0], Vector3(-0.07, -0.54, -0.04), Vector4(-1.05, -0.75, 0.7, -0.16))
	Swing.stand(moments[1], Vector3(-0.08, -0.56, -0.06), Vector4(-1.1, -0.8, 0.74, -0.18))
	Swing.stand(moments[2], Vector3(-0.04, -0.48, 0.04), Vector4(-0.55, -0.75, 0.6, -0.1))
	Swing.stand(moments[3], Vector3(0.0, -0.46, 0.08), Vector4(-0.1, -0.35, 0.5, 0.0))
	Swing.stand(moments[4], Vector3(0.02, -0.48, 0.08), Vector4(0.2, 0.05, 0.5, 0.06))
	Swing.stand(moments[5], Vector3(0.05, -0.5, 0.08), Vector4(0.65, 0.45, 0.52, 0.14))
	Swing.stand(moments[6], Vector3(0.07, -0.53, 0.06), Vector4(0.85, 0.72, 0.58, 0.18))
	Swing.stand(moments[7], Vector3(0.07, -0.54, 0.04), Vector4(0.9, 0.8, 0.6, 0.18))
	moments[4].grip = moments[4].grip.normalized() * 0.55
	moments.insert(5, Swing.brace(moments[4]))
	Swing.draw(moments, CRESCENT_ARC, CRESCENT_PLANE)

	return moments


## Out of the bow he sinks, leaves the ground with the sword hanging down his back and drives it
## into the earth with everything he has. It stays there as the wave travels away.
static func _sunder(rig: Skeleton3D) -> Array:
	var swing := Swing.new(rig, &"Great_Chop")
	var moments: Array = [
		swing.sample(12, -8, WAY.GATHER),
		swing.sample(13, -5, WAY.THROW, 0),
		swing.sample(13, -2.6, WAY.SETTLE, 0),
		swing.sample(15, -1.1, WAY.THROW),
		swing.sample(17, 0, WAY.THROUGH, 0),
		swing.sample(20, 9, WAY.SETTLE),
		swing.sample(23, 18, WAY.CREEP),
	]

	Swing.step(moments[0], Vector4.ZERO, Vector4.ZERO)
	Swing.step(moments[1], Vector4(0.26, 0.24, 0.3, 1.0), Vector4(-0.28, -0.4, -0.5, 1.0))
	Swing.step(moments[2], Vector4(0.28, 0.28, 0.3, 1.0), Vector4(-0.3, -0.46, -0.5, 1.0))
	Swing.step(moments[4], Vector4(0.34, 0.4, 0.4, 1.0), Vector4(-0.34, -0.46, -0.6, 1.0))
	moments[1].leap = 0.36
	moments[2].leap = 0.52
	Swing.stand(moments[0], Vector3(0.0, -0.44, 0.0), Vector4(-0.1, -0.1, 0.2, 0.0))
	Swing.stand(moments[1], Vector3(0.0, 0.3, 0.02), Vector4(-0.1, -0.12, -0.3, 0.0))
	Swing.stand(moments[2], Vector3(0.0, 0.44, 0.0), Vector4(-0.1, -0.14, -0.46, 0.0))
	Swing.stand(moments[3], Vector3(0.0, 0.1, 0.06), Vector4(0.0, 0.0, 0.3, 0.0))
	Swing.stand(moments[4], Vector3(0.0, -0.52, 0.06), Vector4(0.0, 0.0, 0.9, 0.0))
	Swing.stand(moments[5], Vector3(0.0, -0.57, 0.04), Vector4(0.0, 0.0, 0.98, 0.0))
	Swing.stand(moments[6], Vector3(0.0, -0.56, 0.02), Vector4(0.0, 0.0, 0.95, 0.0))

	for index in range(4, 7):
		moments[index].grip = Vector3(-0.02, -0.42, 0.42)

	Swing.clear(moments[2], Vector3(-0.01, 0.09, 0.0))
	Swing.clear(moments[3], Vector3(-0.03, 0.23, 0.19))
	moments.insert(5, Swing.brace(moments[4], 3))
	Swing.draw(moments, SUNDER_ARC, SUNDER_PLANE)

	return moments
