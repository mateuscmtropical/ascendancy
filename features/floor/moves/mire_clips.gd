class_name MireClips
extends RefCounted
## Os golpes do Mire (boss_3) em poses (PoseClips), com os tempos do BossCatalog. É lodo, não osso:
## antes de cada golpe ele muda de forma, encolhe antes de saltar, incha antes de cuspir, estica o
## braço antes de chicotear; depois do baque retoma a forma. Tempos e poses do Claude.

const RIG: Dictionary = PoseClips.SLIME
const BULK: Dictionary[String, float] = {}

const READY: Dictionary = {
	"swell": Vector3(1.04, 0.96, 1.04),
	"hips": Vector3(6, 0, 0),
	"hips_at": Vector3(0, -0.03, 0),
	"chest": Vector3(6, 0, 0),
	"head": Vector3(0, 0, 0),
	"hand.L": Vector3(0.4, 0.42, 0.14),
	"hand.R": Vector3(-0.4, 0.42, 0.14),
	"foot.L": Vector3(0.03, 0, 0.03),
	"foot.R": Vector3(-0.03, 0, -0.02)
}

const STRIKES: Dictionary[StringName, Dictionary] = {
	&"body_flop":
	{
		"seconds": 1.69,
		"keys":
		[
			[0.0, "ease", READY],
			# Encolhe como mola.
			[
				0.45,
				"out",
				{
					"swell": Vector3(1.16, 0.72, 1.16),
					"hips": Vector3(10, 0, 0),
					"hips_at": Vector3(0, -0.1, -0.05),
					"chest": Vector3(8, 0, 0),
					"head": Vector3(10, 0, 0),
					"hand.L": Vector3(0.42, 0.46, -0.16),
					"hand.R": Vector3(-0.42, 0.46, -0.16)
				}
			],
			[
				0.74,
				"ease",
				{"swell": Vector3(1.24, 0.62, 1.24), "hips_at": Vector3(0, -0.13, -0.07)}
			],
			[
				0.88,
				"in",
				{
					"swell": Vector3(0.8, 1.32, 0.8),
					"hips": Vector3(-8, 0, 0),
					"hips_at": Vector3(0, 0.05, 0.04),
					"chest": Vector3(-6, 0, 0),
					"head": Vector3(-14, 0, 0),
					"hand.L": Vector3(0.24, 0.93, 0.06),
					"hand.R": Vector3(-0.24, 0.93, 0.06),
					"foot.L": Vector3(0, 0.05, -0.06),
					"foot.R": Vector3(0, 0.05, -0.06)
				}
			],
			[
				1.1,
				"line",
				{
					"swell": Vector3(1.06, 1, 1.06),
					"hips": Vector3(50, 0, 0),
					"hips_at": Vector3(0, 0.04, 0.06),
					"chest": Vector3(8, 0, 0),
					"head": Vector3(-20, 0, 0),
					"hand.L": Vector3(0.42, 0.86, 0.1),
					"hand.R": Vector3(-0.42, 0.86, 0.1)
				}
			],
			[
				1.25,
				"in",
				{
					"swell": Vector3(1.46, 0.44, 1.36),
					"hips": Vector3(64, 0, 0),
					"hips_at": Vector3(0, -0.14, 0.02),
					"foot.L": Vector3(0.05, 0, -0.12),
					"foot.R": Vector3(-0.05, 0, -0.12)
				}
			],
			[1.4, "out", {"swell": Vector3(1.64, 0.34, 1.52)}],
			[1.69, "ease", READY],
		],
	},
	&"tendril_lash":
	{
		"seconds": 3.0,
		"keys":
		[
			[0.0, "ease", READY],
			# O braço estica para trás.
			[
				0.5,
				"out",
				{
					"swell": Vector3(1.05, 0.95, 1.05),
					"hips": Vector3(4, -16, 0),
					"hips_at": Vector3(-0.03, -0.05, -0.05),
					"chest": Vector3(2, -34, 0),
					"head": Vector3(0, 24, 0),
					"hand.L": Vector3(0.34, 0.5, 0.2),
					"hand.R": Vector3(-0.66, 0.76, -0.24)
				}
			],
			[
				0.76,
				"ease",
				{
					"swell": Vector3(1.08, 0.92, 1.08),
					"chest": Vector3(0, -42, 0),
					"hand.R": Vector3(-0.86, 0.86, -0.4)
				}
			],
			[
				0.83,
				"in",
				{
					"hips": Vector3(6, 8, 0),
					"chest": Vector3(0, -24, -6),
					"hand.R": Vector3(-0.88, 0.8, 0.42)
				}
			],
			[
				0.9,
				"line",
				{
					"swell": Vector3(0.96, 1.02, 1.1),
					"hips": Vector3(8, 10, 0),
					"hips_at": Vector3(0.02, -0.06, 0.1),
					"chest": Vector3(8, 14, 0),
					"head": Vector3(0, 0, 0),
					"hand.L": Vector3(0.4, 0.5, 0),
					"hand.R": Vector3(-0.41, 0.78, 1.05),
					"foot.L": Vector3(0.03, 0, 0.14)
				}
			],
			[1.0, "out", {"chest": Vector3(6, 46, 6), "hand.R": Vector3(-0.1, 0.62, 0.95)}],
			[
				1.35,
				"ease",
				{
					"swell": Vector3(1.06, 0.94, 1.06),
					"hips": Vector3(4, 18, 0),
					"hips_at": Vector3(0.03, -0.05, -0.02),
					"chest": Vector3(2, 36, 0),
					"head": Vector3(0, -24, 0),
					"hand.L": Vector3(0.7, 0.78, -0.24),
					"hand.R": Vector3(-0.36, 0.46, 0.14)
				}
			],
			[
				1.62,
				"ease",
				{
					"swell": Vector3(1.09, 0.91, 1.09),
					"chest": Vector3(0, 44, 0),
					"hand.L": Vector3(0.9, 0.88, -0.42)
				}
			],
			[
				1.7,
				"in",
				{
					"hips": Vector3(6, -8, 0),
					"chest": Vector3(0, 24, 6),
					"hand.L": Vector3(0.88, 0.8, 0.42)
				}
			],
			[
				1.78,
				"line",
				{
					"swell": Vector3(0.95, 1.02, 1.12),
					"hips": Vector3(10, -10, 0),
					"hips_at": Vector3(-0.02, -0.07, 0.16),
					"chest": Vector3(10, -14, 0),
					"head": Vector3(0, 0, 0),
					"hand.L": Vector3(0.41, 0.78, 1.12),
					"hand.R": Vector3(-0.4, 0.5, 0),
					"foot.R": Vector3(-0.03, 0, 0.16)
				}
			],
			[1.88, "out", {"chest": Vector3(8, -48, -6), "hand.L": Vector3(0.1, 0.68, 1)}],
			[
				2.4,
				"ease",
				{
					"swell": Vector3(1.12, 0.86, 1.12),
					"hips": Vector3(10, 0, 0),
					"hips_at": Vector3(0, -0.07, 0.02),
					"chest": Vector3(14, 0, 0),
					"head": Vector3(12, 0, 0),
					"hand.L": Vector3(0.42, 0.36, 0.2),
					"hand.R": Vector3(-0.42, 0.36, 0.2)
				}
			],
			[3.0, "ease", READY],
		],
	},
	&"bog_hammer":
	{
		"seconds": 1.74,
		"keys":
		[
			[0.0, "ease", READY],
			# Os dois braços viram um martelo no alto.
			[
				0.55,
				"out",
				{
					"swell": Vector3(0.92, 1.14, 0.92),
					"hips": Vector3(-8, 0, 0),
					"hips_at": Vector3(0, 0.03, -0.05),
					"chest": Vector3(-12, 0, 0),
					"head": Vector3(-14, 0, 0),
					"hand.L": Vector3(0.16, 1.1, -0.02),
					"hand.R": Vector3(-0.16, 1.1, -0.02)
				}
			],
			[
				1.08,
				"ease",
				{
					"swell": Vector3(0.88, 1.2, 0.88),
					"hips": Vector3(-12, 0, 0),
					"hips_at": Vector3(0, 0.04, -0.08),
					"chest": Vector3(-18, 0, 0),
					"hand.L": Vector3(0.12, 1.24, -0.12),
					"hand.R": Vector3(-0.12, 1.24, -0.12)
				}
			],
			[
				1.2,
				"in",
				{
					"hips": Vector3(9, 0, 0),
					"hips_at": Vector3(0, -0.03, 0.06),
					"chest": Vector3(-9, 0, 0),
					"hand.L": Vector3(0.18, 1.26, 0.42),
					"hand.R": Vector3(-0.18, 1.26, 0.42)
				}
			],
			[
				1.3,
				"line",
				{
					"swell": Vector3(1.16, 0.82, 1.2),
					"hips": Vector3(20, 0, 0),
					"hips_at": Vector3(0, -0.1, 0.14),
					"chest": Vector3(24, 0, 0),
					"head": Vector3(-14, 0, 0),
					"hand.L": Vector3(0.14, 0.9, 0.9),
					"hand.R": Vector3(-0.14, 0.9, 0.9),
					"foot.L": Vector3(0.04, 0, 0.16),
					"foot.R": Vector3(-0.04, 0, 0.1)
				}
			],
			[1.4, "out", {"swell": Vector3(1.2, 0.76, 1.24), "hips_at": Vector3(0, -0.13, 0.12)}],
			[1.74, "ease", READY],
		],
	},
	&"undertow":
	{
		"seconds": 3.24,
		"keys":
		[
			[0.0, "ease", READY],
			# Três baques, três ondas.
			[
				0.55,
				"out",
				{
					"swell": Vector3(0.82, 1.3, 0.82),
					"hips": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, 0.04, 0),
					"chest": Vector3(-8, 0, 0),
					"head": Vector3(-16, 0, 0),
					"hand.L": Vector3(0.26, 1.1, 0),
					"hand.R": Vector3(-0.26, 1.1, 0)
				}
			],
			[1.2, "ease", {"swell": Vector3(0.76, 1.42, 0.76)}],
			[
				1.4,
				"in",
				{
					"swell": Vector3(1.32, 0.62, 1.32),
					"hips": Vector3(16, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.04),
					"chest": Vector3(18, 0, 0),
					"head": Vector3(-10, 0, 0),
					"hand.L": Vector3(0.5, 0.36, 0.5),
					"hand.R": Vector3(-0.5, 0.36, 0.5)
				}
			],
			[
				1.75,
				"out",
				{
					"swell": Vector3(0.82, 1.3, 0.82),
					"hips": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, 0.04, 0),
					"chest": Vector3(-8, 0, 0),
					"head": Vector3(-16, 0, 0),
					"hand.L": Vector3(0.26, 1.1, 0),
					"hand.R": Vector3(-0.26, 1.1, 0)
				}
			],
			[1.92, "ease", {"swell": Vector3(0.78, 1.38, 0.78)}],
			[
				2.1,
				"in",
				{
					"swell": Vector3(1.32, 0.62, 1.32),
					"hips": Vector3(16, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.04),
					"chest": Vector3(18, 0, 0),
					"head": Vector3(-10, 0, 0),
					"hand.L": Vector3(0.5, 0.36, 0.5),
					"hand.R": Vector3(-0.5, 0.36, 0.5)
				}
			],
			[
				2.45,
				"out",
				{
					"swell": Vector3(0.82, 1.3, 0.82),
					"hips": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, 0.04, 0),
					"chest": Vector3(-8, 0, 0),
					"head": Vector3(-16, 0, 0),
					"hand.L": Vector3(0.26, 1.1, 0),
					"hand.R": Vector3(-0.26, 1.1, 0)
				}
			],
			[2.62, "ease", {"swell": Vector3(0.76, 1.42, 0.76)}],
			[
				2.8,
				"in",
				{
					"swell": Vector3(1.32, 0.62, 1.32),
					"hips": Vector3(16, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.04),
					"chest": Vector3(18, 0, 0),
					"head": Vector3(-10, 0, 0),
					"hand.L": Vector3(0.5, 0.36, 0.5),
					"hand.R": Vector3(-0.5, 0.36, 0.5)
				}
			],
			[3.0, "out", {"swell": Vector3(1.5, 0.46, 1.5), "hips_at": Vector3(0, -0.18, 0.04)}],
			[3.24, "ease", READY],
		],
	},
}


static func clips() -> Dictionary:
	return STRIKES.merged(MireFeats.CLIPS).merged(MireStates.CLIPS).merged(MireArms.CLIPS)
