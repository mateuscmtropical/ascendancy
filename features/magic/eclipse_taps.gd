class_name EclipseTaps
extends RefCounted
## The four blows of the taps of the sword of black fire, moment by moment (EclipseBlows).

const WAY = EclipseBlows.Way
const BLOW = EclipseBlows.Blow


static func write(moments: Dictionary[EclipseBlows.Blow, Array]) -> void:
	# From over the right shoulder down to the left, both hands, the whole weight going after it.
	moments[BLOW.CLEAVE] = [
		EclipseBlows.at(
			-0.17,
			WAY.GATHER,
			Vector3(-0.05, -0.08, -0.13),
			Vector4(-0.55, -0.6, -0.2, -0.1),
			[Vector3(-0.2, 0.42, -0.06), Vector3(0.42, 0.2, -0.9)],
			[Vector4(0.17, 0.26, 0.15, 1), Vector4(-0.21, -0.3, -0.8, 0)]
		),
		EclipseBlows.at(
			-0.075,
			WAY.CREEP,
			Vector3(-0.06, -0.13, -0.17),
			Vector4(-0.65, -0.72, -0.27, -0.13),
			[Vector3(-0.21, 0.44, -0.1), Vector3(0.5, -0.02, -0.9)],
			[Vector4(0.17, 0.26, 0.15, 0), Vector4(-0.21, -0.3, -0.8, 0)]
		),
		EclipseBlows.at(
			-0.035,
			WAY.THROW,
			Vector3(-0.02, -0.15, 0.04),
			Vector4(-0.25, -0.35, 0.08, -0.05),
			[Vector3(-0.12, 0.42, 0.3), Vector3(-0.3, 0.95, 0.1)],
			[Vector4(0.15, 0.6, 0.1, 1), Vector4(-0.21, -0.42, -0.6, 0)]
		),
		EclipseBlows.at(
			0.0,
			WAY.THROUGH,
			Vector3(0.02, -0.27, 0.2),
			Vector4(0.12, 0.2, 0.45, 0.06),
			[Vector3(0.0, -0.02, 0.56), Vector3(-0.02, 0.12, 1.0)],
			[Vector4(0.15, 0.6, 0.1, 1), Vector4(-0.21, -0.42, -0.6, 0)]
		),
		EclipseBlows.at(
			0.07,
			WAY.SETTLE,
			Vector3(0.06, -0.36, 0.28),
			Vector4(0.4, 0.55, 0.7, 0.16),
			[Vector3(0.22, -0.4, 0.36), Vector3(0.66, -0.52, -0.2)],
			[Vector4(0.15, 0.6, 0.1, 0), Vector4(-0.21, -0.42, -0.6, 0)]
		),
		EclipseBlows.at(
			0.32,
			WAY.CREEP,
			Vector3(0.06, -0.38, 0.29),
			Vector4(0.46, 0.6, 0.74, 0.17),
			[Vector3(0.23, -0.4, 0.33), Vector3(0.68, -0.46, -0.3)],
			[Vector4(0.15, 0.6, 0.1, 0), Vector4(-0.21, -0.42, -0.6, 0)]
		),
	]
	# The weight of it takes him round himself, low, and comes out level at the height of the belt.
	moments[BLOW.REAP] = [
		EclipseBlows.at(
			-0.29,
			WAY.THROUGH,
			Vector3(0.05, -0.32, 0.2),
			Vector4(1.9, 0.25, 0.42, 0.1),
			[Vector3(-0.12, -0.2, 0.46), Vector3(-0.35, -0.1, 0.9), Vector3(0.45, -0.2, 0.1)],
			[Vector4(0.1, 0.3, 1.6, 0), Vector4(-0.05, 0.0, 1.8, 1)]
		),
		EclipseBlows.at(
			-0.15,
			WAY.THROUGH,
			Vector3(0.0, -0.3, 0.12),
			Vector4(4.35, -0.35, 0.34, -0.1),
			[Vector3(-0.5, -0.16, 0.16), Vector3(-0.86, -0.04, -0.4), Vector3(0.4, -0.12, 0.35)],
			[Vector4(0.16, 0.02, 4.6, 0), Vector4(-0.16, 0.5, 5.9, 1)]
		),
		EclipseBlows.at(
			-0.09,
			WAY.CREEP,
			Vector3(-0.04, -0.33, 0.1),
			Vector4(4.85, -0.65, 0.32, -0.13),
			[Vector3(-0.48, -0.16, 0.02), Vector3(-0.72, -0.02, -0.7), Vector3(0.36, -0.1, 0.4)],
			[Vector4(0.2, -0.32, 5.6, 1), Vector4(-0.16, 0.5, 5.9, 0)]
		),
		EclipseBlows.at(
			0.0,
			WAY.THROW,
			Vector3(0.0, -0.35, 0.24),
			Vector4(6.2, 0.0, 0.36, 0.0),
			[Vector3(-0.1, -0.17, 0.62), Vector3(-0.12, 0.0, 1.0), Vector3(0.46, -0.15, -0.1)],
			[Vector4(0.24, -0.42, 5.7, 0), Vector4(-0.16, 0.5, 5.9, 0)]
		),
		EclipseBlows.at(
			0.08,
			WAY.SETTLE,
			Vector3(0.05, -0.37, 0.26),
			Vector4(6.95, 0.6, 0.38, 0.1),
			[Vector3(0.36, -0.18, 0.34), Vector3(0.93, 0.03, -0.36), Vector3(0.42, -0.2, -0.36)],
			[Vector4(0.24, -0.42, 5.7, 0), Vector4(-0.16, 0.5, 5.9, 0)]
		),
		EclipseBlows.at(
			0.32,
			WAY.CREEP,
			Vector3(0.05, -0.39, 0.26),
			Vector4(7.02, 0.66, 0.42, 0.12),
			[Vector3(0.36, -0.22, 0.3), Vector3(0.9, -0.05, -0.46), Vector3(0.42, -0.24, -0.36)],
			[Vector4(0.24, -0.42, 5.7, 0), Vector4(-0.16, 0.5, 5.9, 0)]
		),
	]
	# Down on his legs, the blade dragged behind, and up through whoever is there with all of them.
	moments[BLOW.RISE] = [
		EclipseBlows.at(
			-0.16,
			WAY.GATHER,
			Vector3(0.06, -0.44, 0.06),
			Vector4(0.85, 0.62, 0.62, 0.16),
			[Vector3(0.3, -0.42, 0.16), Vector3(0.5, -0.5, -0.76)],
			[Vector4(0.24, -0.4, 0.5, 0), Vector4(-0.16, 0.42, 0.0, 0)]
		),
		EclipseBlows.at(
			-0.07,
			WAY.CREEP,
			Vector3(0.07, -0.48, 0.04),
			Vector4(0.95, 0.7, 0.68, 0.18),
			[Vector3(0.3, -0.44, 0.1), Vector3(0.42, -0.45, -0.85)],
			[Vector4(0.24, -0.4, 0.5, 0), Vector4(-0.16, 0.42, 0.0, 0)]
		),
		EclipseBlows.at(
			0.0,
			WAY.THROW,
			Vector3(0.0, -0.2, 0.26),
			Vector4(0.1, 0.0, 0.18, 0.0),
			[Vector3(0.02, -0.14, 0.62), Vector3(0.1, -0.05, 1.0), Vector3(0.2, -0.2, 0.4)],
			[Vector4(0.2, 0.02, 0.4, 1), Vector4(-0.16, 0.5, 0.0, 0)]
		),
		EclipseBlows.at(
			0.07,
			WAY.SETTLE,
			Vector3(-0.03, 0.02, 0.36),
			Vector4(-0.55, -0.5, -0.24, -0.14),
			[Vector3(-0.32, 0.44, 0.22), Vector3(-0.5, 0.86, -0.12), Vector3(0.5, -0.3, -0.22)],
			[Vector4(0.2, 0.02, 0.4, 0), Vector4(-0.16, 0.5, 0.0, 0)]
		),
		EclipseBlows.at(
			0.3,
			WAY.CREEP,
			Vector3(-0.03, 0.01, 0.35),
			Vector4(-0.62, -0.54, -0.28, -0.16),
			[Vector3(-0.32, 0.46, 0.16), Vector3(-0.42, 0.84, -0.34), Vector3(0.5, -0.32, -0.26)],
			[Vector4(0.2, 0.02, 0.4, 0), Vector4(-0.16, 0.5, 0.0, 0)]
		),
	]
	# Everything he has, from behind his back into the ground.
	moments[BLOW.CRUSH] = [
		EclipseBlows.at(
			-0.34,
			WAY.GATHER,
			Vector3(0.0, -0.03, -0.12),
			Vector4(-0.12, -0.16, -0.3, 0.0),
			[Vector3(-0.03, 0.56, 0.0), Vector3(0.05, 0.75, -0.65)],
			[Vector4(0.18, 0.24, 0.1, 1), Vector4(-0.2, -0.3, -0.5, 1)]
		),
		EclipseBlows.at(
			-0.08,
			WAY.SETTLE,
			Vector3(0.0, -0.1, -0.2),
			Vector4(-0.16, -0.2, -0.46, 0.0),
			[Vector3(-0.03, 0.56, -0.12), Vector3(0.06, -0.05, -1.0)],
			[Vector4(0.18, 0.24, 0.1, 0), Vector4(-0.2, -0.3, -0.5, 0)]
		),
		EclipseBlows.at(
			-0.04,
			WAY.THROW,
			Vector3(0.0, -0.12, 0.04),
			Vector4(-0.04, -0.05, 0.02, 0.0),
			[Vector3(-0.01, 0.56, 0.24), Vector3(0.0, 0.96, 0.28)],
			[Vector4(0.17, 0.66, 0.1, 1), Vector4(-0.2, -0.36, -0.3, 0)]
		),
		EclipseBlows.at(
			0.0,
			WAY.THROUGH,
			Vector3(0.0, -0.45, 0.24),
			Vector4(0.04, 0.05, 0.78, 0.0),
			[Vector3(0.0, -0.36, 0.5), Vector3(0.0, -0.32, 0.95)],
			[Vector4(0.17, 0.66, 0.1, 1), Vector4(-0.2, -0.36, -0.2, 0)]
		),
		EclipseBlows.at(
			0.07,
			WAY.SETTLE,
			Vector3(0.0, -0.5, 0.26),
			Vector4(0.05, 0.06, 0.9, 0.0),
			[Vector3(0.0, -0.4, 0.46), Vector3(0.0, -0.36, 0.93)],
			[Vector4(0.17, 0.66, 0.1, 0), Vector4(-0.2, -0.36, -0.2, 0)]
		),
		EclipseBlows.at(
			0.5,
			WAY.CREEP,
			Vector3(0.0, -0.49, 0.26),
			Vector4(0.05, 0.05, 0.86, 0.0),
			[Vector3(0.0, -0.4, 0.46), Vector3(0.0, -0.36, 0.93)],
			[Vector4(0.17, 0.66, 0.1, 0), Vector4(-0.2, -0.36, -0.2, 0)]
		),
		# He tears it out of the ground and throws it open to his right before he stands.
		EclipseBlows.at(
			0.7,
			WAY.GATHER,
			Vector3(0.0, -0.14, 0.12),
			Vector4(-0.3, -0.35, 0.04, 0.0),
			[Vector3(-0.5, -0.22, 0.28), Vector3(-0.95, -0.12, 0.3), Vector3(0.42, -0.45, 0.05)],
			[Vector4(0.17, 0.66, 0.1, 0), Vector4(-0.2, -0.36, -0.2, 0)]
		),
	]
