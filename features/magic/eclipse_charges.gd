class_name EclipseCharges
extends RefCounted
## The three held blows of the sword of black fire and the coils they are held in (EclipseBlows).

const WAY = EclipseBlows.Way
const BLOW = EclipseBlows.Blow


static func write(moments: Dictionary[EclipseBlows.Blow, Array]) -> void:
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
		EclipseBlows.tight(draw, Vector3(0.0, -0.09, -0.07), 0.06, Vector3(0.0, 0.0, -0.09)),
		EclipseBlows.later(
			EclipseBlows.tight(draw, Vector3(0.0, -0.09, -0.07), 0.06, Vector3(0.0, 0.0, -0.09)),
			9.0
		)
	]
	moments[BLOW.THRUST] = [
		EclipseBlows.later(draw, -0.1),
		EclipseBlows.at(
			-0.06,
			WAY.CREEP,
			Vector3(-0.05, -0.29, -0.22),
			Vector4(-0.85, -0.55, 0.06, 0.0),
			[Vector3(-0.28, -0.02, -0.32), Vector3(0.98, 0.02, 0.17), Vector3(0.54, -0.03, 0.16)],
			[Vector4(0.13, 0.34, 0.1, 0), Vector4(-0.18, -0.34, -1.1, 0)]
		),
		EclipseBlows.at(
			0.0,
			WAY.THROW,
			Vector3(0.0, -0.33, 0.3),
			Vector4(0.45, 0.4, 0.3, 0.0),
			[Vector3(-0.6, 0.0, 0.42), Vector3(-0.751, 0.0, 0.66), Vector3(0.45, -0.18, -0.42)],
			[Vector4(0.13, 0.74, 0.1, 1), Vector4(-0.2, -0.5, -0.7, 0)]
		),
		EclipseBlows.at(
			0.42,
			WAY.CREEP,
			Vector3(0.0, -0.36, 0.32),
			Vector4(0.47, 0.42, 0.34, 0.0),
			[Vector3(-0.6, 0.0, 0.42), Vector3(-0.77, 0.0, 0.63), Vector3(0.45, -0.18, -0.42)],
			[Vector4(0.13, 0.74, 0.1, 0), Vector4(-0.2, -0.5, -0.7, 0)]
		),
	]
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
		EclipseBlows.tight(wound, Vector3(0.0, -0.1, -0.04), 0.08, Vector3(0.02, -0.04, -0.1)),
		EclipseBlows.later(
			EclipseBlows.tight(wound, Vector3(0.0, -0.1, -0.04), 0.08, Vector3(0.02, -0.04, -0.1)),
			9.0
		)
	]
	moments[BLOW.CRESCENT] = [
		EclipseBlows.later(wound, -0.14),
		EclipseBlows.at(
			-0.09,
			WAY.CREEP,
			Vector3(-0.08, -0.38, -0.1),
			Vector4(-1.2, -0.88, 0.36, -0.14),
			[Vector3(-0.42, -0.2, -0.12), Vector3(-0.36, 0.0, -0.93), Vector3(0.28, -0.12, 0.42)],
			[Vector4(0.22, 0.3, 0.1, 0), Vector4(-0.24, -0.26, -1.2, 0)]
		),
		EclipseBlows.at(
			0.0,
			WAY.THROW,
			Vector3(0.0, -0.36, 0.2),
			Vector4(0.05, 0.0, 0.34, 0.0),
			[Vector3(-0.08, -0.17, 0.64), Vector3(-0.05, 0.0, 1.0), Vector3(0.46, -0.15, -0.1)],
			[Vector4(0.2, 0.52, 0.2, 1), Vector4(-0.24, -0.36, -0.7, 0)]
		),
		EclipseBlows.at(
			0.09,
			WAY.SETTLE,
			Vector3(0.08, -0.4, 0.24),
			Vector4(0.95, 0.75, 0.36, 0.12),
			[Vector3(0.38, -0.16, 0.34), Vector3(0.9, 0.0, -0.44), Vector3(0.42, -0.2, -0.38)],
			[Vector4(0.2, 0.52, 0.2, 0), Vector4(-0.24, -0.36, -0.4, 0)]
		),
		EclipseBlows.at(
			0.46,
			WAY.CREEP,
			Vector3(0.08, -0.41, 0.24),
			Vector4(1.0, 0.8, 0.4, 0.13),
			[Vector3(0.38, -0.18, 0.3), Vector3(0.86, -0.04, -0.52), Vector3(0.42, -0.22, -0.38)],
			[Vector4(0.2, 0.52, 0.2, 0), Vector4(-0.24, -0.36, -0.4, 0)]
		),
	]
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
		EclipseBlows.tight(raised, Vector3(0.0, -0.05, -0.05), -0.12, Vector3(0.0, 0.05, -0.05)),
		EclipseBlows.later(
			EclipseBlows.tight(
				raised, Vector3(0.0, -0.05, -0.05), -0.12, Vector3(0.0, 0.05, -0.05)
			),
			9.0
		)
	]
	moments[BLOW.SUNDER] = [
		EclipseBlows.later(raised, -0.16),
		EclipseBlows.at(
			-0.08,
			WAY.CREEP,
			Vector3(0.0, 0.02, -0.12),
			Vector4(-0.12, -0.14, -0.3, 0.0),
			[Vector3(-0.08, 0.62, -0.06), Vector3(0.0, 0.93, -0.36)],
			[Vector4(0.2, 0.16, 0.2, 0), Vector4(-0.22, -0.2, -0.5, 0)]
		),
		EclipseBlows.at(
			-0.03,
			WAY.THROW,
			Vector3(0.0, -0.1, 0.1),
			Vector4(0.0, 0.0, 0.2, 0.0),
			[Vector3(-0.02, 0.3, 0.52), Vector3(0.0, 0.5, 0.86)],
			[Vector4(0.18, 0.62, 0.1, 1), Vector4(-0.22, -0.34, -0.3, 0)]
		),
		EclipseBlows.at(
			0.0,
			WAY.THROUGH,
			Vector3(0.0, -0.34, 0.26),
			Vector4(0.0, 0.0, 0.62, 0.0),
			[Vector3(0.0, -0.46, 0.44), Vector3(0.0, -0.93, 0.36)],
			[Vector4(0.18, 0.62, 0.1, 1), Vector4(-0.22, -0.34, -0.2, 0)]
		),
		EclipseBlows.at(
			0.6,
			WAY.SETTLE,
			Vector3(0.0, -0.4, 0.27),
			Vector4(0.0, 0.0, 0.7, 0.0),
			[Vector3(0.0, -0.48, 0.42), Vector3(0.0, -0.94, 0.33)],
			[Vector4(0.18, 0.62, 0.1, 0), Vector4(-0.22, -0.34, -0.2, 0)]
		),
	]
