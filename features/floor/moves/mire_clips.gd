class_name MireClips
extends RefCounted
## Os golpes do Mire (boss_3) em poses (PoseClips), com os tempos do BossCatalog. É lodo, não osso:
## antes de cada golpe ele muda de forma, encolhe antes de saltar, incha antes de cuspir, estica o
## braço antes de chicotear; depois do baque fica esparramado. Tempos e poses do Claude.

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
		"seconds": 3.7,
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
			# Esparramado: a abertura.
			[1.4, "out", {"swell": Vector3(1.64, 0.34, 1.52)}],
			# Onda até a borda. O rosto sobe antes dos braços (slime, 4–5,5 s).
			[
				1.54,
				"out",
				{
					"swell": Vector3(1.46, 0.5, 1.43),
					"head": Vector3(-32, 0, 0),
					"hand.L": Vector3(0.61, 0.75, 0.14),
					"hand.R": Vector3(-0.61, 0.75, 0.14)
				}
			],
			[1.7, "ease", {"swell": Vector3(1.5, 0.42, 1.4)}],
			[2.0, "ease", {"swell": Vector3(1.6, 0.37, 1.48)}],
			[
				2.19,
				"ease",
				{
					"head": Vector3(-21, 0, 0),
					"hand.L": Vector3(0.45, 0.8, 0.1),
					"hand.R": Vector3(-0.45, 0.8, 0.1)
				}
			],
			[2.5, "ease", {"swell": Vector3(1.5, 0.42, 1.4)}],
			[2.85, "ease", {"swell": Vector3(1.5, 0.42, 1.4)}],
			[
				3.15,
				"out",
				{
					"swell": Vector3(0.88, 1.2, 0.88),
					"hips": Vector3(4, 0, 0),
					"hips_at": Vector3(0, 0, 0),
					"chest": Vector3(0, 0, 0),
					"head": Vector3(0, 0, 0),
					"hand.L": Vector3(0.36, 0.6, 0.1),
					"hand.R": Vector3(-0.36, 0.6, 0.1),
					"foot.L": Vector3(0.03, 0, 0.03),
					"foot.R": Vector3(-0.03, 0, -0.02)
				}
			],
			[3.7, "ease", READY],
		],
	},
	&"tendril_lash":
	{
		"seconds": 3.0,
		"keys":
		[
			[0.0, "ease", READY],
			# O braço estica alto e largo para trás (ref: Green Monster of the Swamp 0:41/0:44).
			[
				0.5,
				"out",
				{
					"swell": Vector3(1.08, 0.92, 1.08),
					"hips": Vector3(4, -22, 0),
					"hips_at": Vector3(-0.05, -0.07, -0.07),
					"chest": Vector3(-4, -42, -6),
					"head": Vector3(0, 30, 0),
					"hand.L": Vector3(0.46, 0.58, 0.24),
					"hand.R": Vector3(-0.82, 0.86, -0.32)
				}
			],
			[
				0.76,
				"ease",
				{
					"swell": Vector3(1.12, 0.88, 1.12),
					"chest": Vector3(-6, -50, -8),
					"hand.R": Vector3(-1.02, 0.96, -0.48)
				}
			],
			[
				0.83,
				"in",
				{
					"hips": Vector3(8, 12, 0),
					"chest": Vector3(2, -26, -8),
					"hand.R": Vector3(-0.98, 0.84, 0.48)
				}
			],
			[
				0.9,
				"line",
				{
					"swell": Vector3(0.92, 1.04, 1.18),
					"hips": Vector3(10, 16, 0),
					"hips_at": Vector3(0.04, -0.08, 0.14),
					"chest": Vector3(10, 22, 4),
					"head": Vector3(0, 0, 0),
					"hand.L": Vector3(0.48, 0.52, -0.08),
					"hand.R": Vector3(-0.36, 0.78, 1.24),
					"foot.L": Vector3(0.04, 0, 0.18)
				}
			],
			[1.0, "out", {"chest": Vector3(8, 54, 8), "hand.R": Vector3(-0.04, 0.62, 1.06)}],
			[
				1.35,
				"ease",
				{
					"swell": Vector3(1.08, 0.92, 1.08),
					"hips": Vector3(4, 24, 0),
					"hips_at": Vector3(0.05, -0.07, -0.03),
					"chest": Vector3(-4, 44, 6),
					"head": Vector3(0, -30, 0),
					"hand.L": Vector3(0.84, 0.88, -0.32),
					"hand.R": Vector3(-0.44, 0.52, 0.18)
				}
			],
			[
				1.62,
				"ease",
				{
					"swell": Vector3(1.13, 0.87, 1.13),
					"chest": Vector3(-6, 52, 8),
					"hand.L": Vector3(1.04, 0.98, -0.5)
				}
			],
			[
				1.7,
				"in",
				{
					"hips": Vector3(8, -12, 0),
					"chest": Vector3(2, 26, 8),
					"hand.L": Vector3(0.98, 0.84, 0.48)
				}
			],
			[
				1.78,
				"line",
				{
					"swell": Vector3(0.91, 1.04, 1.2),
					"hips": Vector3(12, -16, 0),
					"hips_at": Vector3(-0.04, -0.09, 0.2),
					"chest": Vector3(12, -22, -4),
					"head": Vector3(0, 0, 0),
					"hand.L": Vector3(0.36, 0.78, 1.28),
					"hand.R": Vector3(-0.48, 0.52, -0.08),
					"foot.R": Vector3(-0.04, 0, 0.2)
				}
			],
			[1.88, "out", {"chest": Vector3(10, -56, -8), "hand.L": Vector3(0.04, 0.68, 1.1)}],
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
		"seconds": 3.6,
		"keys":
		[
			[0.0, "ease", READY],
			# Os dois braços viram um martelo no alto (empina alto, ref: Swamp Monster 0:41).
			[
				0.55,
				"out",
				{
					"swell": Vector3(0.88, 1.22, 0.88),
					"hips": Vector3(-12, 0, 0),
					"hips_at": Vector3(0, 0.05, -0.06),
					"chest": Vector3(-18, 0, 0),
					"head": Vector3(-16, 0, 0),
					"hand.L": Vector3(0.24, 1.2, -0.04),
					"hand.R": Vector3(-0.24, 1.2, -0.04)
				}
			],
			[
				1.08,
				"ease",
				{
					"swell": Vector3(0.82, 1.32, 0.82),
					"hips": Vector3(-16, 0, 0),
					"hips_at": Vector3(0, 0.07, -0.1),
					"chest": Vector3(-24, 0, 0),
					"hand.L": Vector3(0.18, 1.34, -0.16),
					"hand.R": Vector3(-0.18, 1.34, -0.16)
				}
			],
			[
				1.2,
				"in",
				{
					"hips": Vector3(12, 0, 0),
					"hips_at": Vector3(0, -0.04, 0.08),
					"chest": Vector3(-8, 0, 0),
					"hand.L": Vector3(0.18, 1.3, 0.48),
					"hand.R": Vector3(-0.18, 1.3, 0.48)
				}
			],
			[
				1.3,
				"line",
				{
					"swell": Vector3(1.24, 0.74, 1.26),
					"hips": Vector3(24, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.16),
					"chest": Vector3(28, 0, 0),
					"head": Vector3(-14, 0, 0),
					"hand.L": Vector3(0.14, 0.9, 0.98),
					"hand.R": Vector3(-0.14, 0.9, 0.98),
					"foot.L": Vector3(0.05, 0, 0.2),
					"foot.R": Vector3(-0.05, 0, 0.12)
				}
			],
			[1.4, "out", {"swell": Vector3(1.3, 0.68, 1.32), "hips_at": Vector3(0, -0.16, 0.14)}],
			# Pântano, 65–67 s. Um lado solta antes de o outro sair da lama.
			[
				1.58,
				"out",
				{
					"chest": Vector3(19, 9, -7),
					"head": Vector3(-22, -7, 0),
					"swell": Vector3(1.08, 0.92, 1.14),
					"hand.L": Vector3(0.32, 1.04, 0.75),
					"hand.R": Vector3(-0.18, 0.89, 0.94)
				}
			],
			# Puxa os punhos do lodo.
			[
				1.95,
				"ease",
				{
					"swell": Vector3(1.1, 0.86, 1.12),
					"hips": Vector3(12, 0, 0),
					"hips_at": Vector3(0, -0.09, 0),
					"chest": Vector3(18, 6, 0)
				}
			],
			[
				2.3,
				"ease",
				{
					"swell": Vector3(1.18, 0.78, 1.2),
					"hips": Vector3(18, 0, 0),
					"hips_at": Vector3(0, -0.12, 0.1),
					"chest": Vector3(22, -6, 0)
				}
			],
			[
				2.7,
				"ease",
				{
					"swell": Vector3(1.08, 0.88, 1.1),
					"hips": Vector3(10, 0, 0),
					"hips_at": Vector3(0, -0.08, -0.04),
					"chest": Vector3(14, 0, 0)
				}
			],
			[
				2.95,
				"in",
				{
					"swell": Vector3(0.94, 1.1, 0.94),
					"hips": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, 0, -0.08),
					"chest": Vector3(-8, 0, 0),
					"head": Vector3(-8, 0, 0),
					"hand.L": Vector3(0.36, 0.66, 0.2),
					"hand.R": Vector3(-0.36, 0.66, 0.2),
					"foot.L": Vector3(0.03, 0, 0.03),
					"foot.R": Vector3(-0.03, 0, -0.02)
				}
			],
			[3.6, "ease", READY],
		],
	},
	&"undertow":
	{
		"seconds": 4.6,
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
			[3.5, "ease", {"swell": Vector3(1.4, 0.52, 1.4)}],
			[4.0, "ease", {"swell": Vector3(1.44, 0.5, 1.44)}],
			[4.6, "ease", READY],
		],
	},
}


static func clips() -> Dictionary:
	return STRIKES.merged(MireFeats.CLIPS).merged(MireStates.CLIPS).merged(MireArms.CLIPS)
