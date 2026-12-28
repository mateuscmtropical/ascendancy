class_name KingFeats
extends RefCounted
## Os golpes do rei goblin que cobrem o salão (PoseClips): a corrida do touro, o cutelo que vai e
## volta, o rugido e o salto. Poses do Claude.

const READY: Dictionary = KingClips.READY
const FLAT: Vector3 = PoseClips.UPRIGHT
const OVER: Vector3 = PoseClips.ACROSS

const CLIPS: Dictionary[StringName, Dictionary] = {
	&"bull_charge":
	{
		"seconds": 3.6,
		"keys":
		[
			[0.0, "ease", READY],
			# Raspa o pé duas vezes, o escudo na frente.
			[
				0.3,
				"out",
				{
					"hips": Vector3(16, 14, 0),
					"chest": Vector3(26, 20, 0),
					"@head": Vector3(4, 0, 0),
					"hips_at": Vector3(0, -0.13, -0.08),
					"hand": Vector3(-0.5, 0.6, -0.12),
					"blade": Vector3(-0.4, 0.1, -0.9),
					"left": Vector3(0.2, 0.76, 0.44),
					"foot.R": Vector3(-0.05, 0.12, -0.2)
				}
			],
			[0.42, "in", {"foot.R": Vector3(-0.05, 0, -0.3)}],
			[
				0.58,
				"out",
				{"foot.R": Vector3(-0.05, 0.12, -0.16), "hips_at": Vector3(0, -0.15, -0.1)}
			],
			[0.7, "in", {"foot.R": Vector3(-0.05, 0, -0.32), "hips_at": Vector3(0, -0.17, -0.14)}],
			[0.8, "ease", {"chest": Vector3(32, 24, 0), "@head": Vector3(-6, 0, 0)}],
			[
				0.92,
				"line",
				{
					"hips_at": Vector3(0, -0.13, 0.1),
					"foot.R": Vector3(0, 0.02, -0.24),
					"foot.L": Vector3(0, 0.13, 0.24)
				}
			],
			[
				1.05,
				"line",
				{
					"hips_at": Vector3(0, -0.1, 0.1),
					"foot.R": Vector3(0, 0.13, 0.24),
					"foot.L": Vector3(0, 0.02, -0.24)
				}
			],
			[
				1.1800000000000002,
				"line",
				{
					"hips_at": Vector3(0, -0.13, 0.1),
					"foot.R": Vector3(0, 0.02, -0.24),
					"foot.L": Vector3(0, 0.13, 0.24)
				}
			],
			[
				1.31,
				"line",
				{
					"hips_at": Vector3(0, -0.1, 0.1),
					"foot.R": Vector3(0, 0.13, 0.24),
					"foot.L": Vector3(0, 0.02, -0.24)
				}
			],
			[
				1.44,
				"line",
				{
					"hips_at": Vector3(0, -0.13, 0.1),
					"foot.R": Vector3(0, 0.02, -0.24),
					"foot.L": Vector3(0, 0.13, 0.24)
				}
			],
			[
				1.57,
				"line",
				{
					"hips_at": Vector3(0, -0.1, 0.1),
					"foot.R": Vector3(0, 0.13, 0.24),
					"foot.L": Vector3(0, 0.02, -0.24)
				}
			],
			[
				1.7,
				"in",
				{
					"hips": Vector3(16, -20, 0),
					"chest": Vector3(22, -34, 0),
					"@head": Vector3(0, 0, 0),
					"hips_at": Vector3(0, -0.12, 0.2),
					"left": Vector3(0.1, 0.8, 0.56),
					"hand": Vector3(-0.5, 0.56, -0.02),
					"foot.L": Vector3(0.05, 0, 0.3),
					"foot.R": Vector3(-0.05, 0, -0.16)
				}
			],
			[
				1.9,
				"out",
				{
					"chest": Vector3(34, -40, 6),
					"@head": Vector3(16, -10, 8),
					"hips_at": Vector3(0.03, -0.16, 0.18),
					"left": Vector3(0.08, 0.5, 0.5)
				}
			],
			# Tonto do próprio peso.
			[
				2.4,
				"ease",
				{
					"hips": Vector3(10, -6, 8),
					"chest": Vector3(26, -6, 12),
					"@head": Vector3(24, 8, 12),
					"hips_at": Vector3(0.07, -0.13, 0),
					"left": Vector3(0.42, 0.46, 0.2),
					"hand": Vector3(-0.4, 0.48, 0.3),
					"blade": Vector3(-0.7, 0.2, 0.6),
					"foot.L": Vector3(0.06, 0, 0.1)
				}
			],
			[
				2.9,
				"ease",
				{
					"chest": Vector3(20, 4, -8),
					"@head": Vector3(20, -8, -10),
					"hips_at": Vector3(-0.05, -0.12, 0)
				}
			],
			[3.6, "ease", READY],
		],
	},
	&"cleaver_hurl":
	{
		"seconds": 3.95,
		"keys":
		[
			[0.0, "ease", READY],
			# O escudo aponta para onde ela vai.
			[
				0.5,
				"out",
				{
					"hips": Vector3(-2, -40, 0),
					"chest": Vector3(-6, -58, -10),
					"@head": Vector3(2, -4, 0),
					"hips_at": Vector3(-0.05, -0.05, -0.12),
					"hand": Vector3(-0.6, 0.84, -0.2),
					"blade": Vector3(-0.7, 0.3, -0.65),
					"plane": FLAT,
					"left": Vector3(0.14, 0.84, 0.5),
					"foot.R": Vector3(-0.05, 0, -0.2)
				}
			],
			[
				0.9,
				"ease",
				{
					"chest": Vector3(-8, -72, -12),
					"hips_at": Vector3(-0.07, -0.08, -0.16),
					"hand": Vector3(-0.62, 0.88, -0.26)
				}
			],
			[
				1.05,
				"in",
				{
					"hips": Vector3(12, 20, 0),
					"chest": Vector3(16, 34, 8),
					"@head": Vector3(4, 0, 0),
					"hips_at": Vector3(0.02, -0.1, 0.16),
					"hand": Vector3(-0.1, 0.76, 0.54),
					"blade": Vector3(0.1, 0, 1),
					"left": Vector3(0.46, 0.5, -0.1),
					"foot.R": Vector3(-0.03, 0, 0.2)
				}
			],
			[
				1.3,
				"out",
				{
					"chest": Vector3(20, 52, 8),
					"hand": Vector3(0.12, 0.6, 0.4),
					"blade": Vector3(0.8, -0.3, 0.4)
				}
			],
			# De mão vazia, à espera dela.
			[
				1.75,
				"ease",
				{
					"hips": Vector3(4, -6, 0),
					"chest": Vector3(4, -10, 0),
					"hips_at": Vector3(0, -0.05, 0),
					"hand": Vector3(-0.4, 0.78, 0.36),
					"blade": Vector3(-0.2, 0.6, 0.7),
					"left": Vector3(0.32, 0.56, 0.24),
					"foot.L": Vector3(0.05, 0, 0.08),
					"foot.R": Vector3(-0.05, 0, -0.06)
				}
			],
			[
				2.4,
				"ease",
				{
					"chest": Vector3(-4, -24, 0),
					"hand": Vector3(-0.46, 0.94, 0.36),
					"hips_at": Vector3(0, -0.02, -0.06)
				}
			],
			# O peso dela o puxa para trás.
			[
				2.55,
				"in",
				{
					"hips": Vector3(2, -30, 0),
					"chest": Vector3(-10, -50, -8),
					"@head": Vector3(0, 6, 0),
					"hips_at": Vector3(-0.05, -0.05, -0.16),
					"hand": Vector3(-0.56, 0.82, -0.06),
					"blade": Vector3(-0.7, 0.35, -0.6),
					"foot.R": Vector3(-0.05, 0, -0.2)
				}
			],
			[
				3.0,
				"ease",
				{
					"hips": Vector3(10, -10, 0),
					"chest": Vector3(20, -14, 0),
					"@head": Vector3(20, 0, 0),
					"hips_at": Vector3(0, -0.1, 0),
					"hand": Vector3(-0.38, 0.5, 0.26),
					"blade": Vector3(-0.64, 0.25, 0.66),
					"plane": OVER
				}
			],
			[3.95, "ease", READY],
		],
	},
	&"king_roar":
	{
		"seconds": 3.1,
		"keys":
		[
			[0.0, "ease", READY],
			# Enche o peito.
			[
				0.45,
				"out",
				{
					"hips": Vector3(10, 0, 0),
					"chest": Vector3(26, 0, 0),
					"@head": Vector3(30, 0, 0),
					"hips_at": Vector3(0, -0.16, 0),
					"hand": Vector3(-0.36, 0.56, 0.3),
					"blade": Vector3(-0.6, 0.16, 0.66),
					"left": Vector3(0.34, 0.54, 0.34)
				}
			],
			[
				0.95,
				"ease",
				{
					# Lift through the breastplate while keeping the chin over it.
					"hips": Vector3(0, 0, 0),
					"chest": Vector3(-12, 0, 0),
					"@head": Vector3(-8, 0, 0),
					"hips_at": Vector3(0, -0.01, -0.04),
					"hand": Vector3(-0.56, 1.04, 0),
					"blade": Vector3(-0.6, 0.75, -0.2),
					"left": Vector3(0.56, 1, 0.04)
				}
			],
			[
				1.2,
				"in",
				{
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(16, 0, 0),
					"@head": Vector3(-14, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.1),
					"hand": Vector3(-0.6, 0.72, 0.3),
					"blade": Vector3(-0.75, 0.1, 0.6),
					"left": Vector3(0.6, 0.7, 0.3)
				}
			],
			[1.35, "line", {"@head": Vector3(-18, 8, 0)}],
			[1.5, "line", {"@head": Vector3(-12, -8, 0)}],
			[1.65, "line", {"@head": Vector3(-18, 8, 0)}],
			[
				2.2,
				"ease",
				{
					"chest": Vector3(26, 0, 0),
					"@head": Vector3(24, 0, 0),
					"hips_at": Vector3(0, -0.12, 0),
					"hand": Vector3(-0.4, 0.54, 0.3),
					"blade": Vector3(-0.64, 0.25, 0.66),
					"left": Vector3(0.36, 0.5, 0.3)
				}
			],
			[3.1, "ease", READY],
		],
	},
	&"throne_leap":
	{
		"seconds": 3.5,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.45,
				"out",
				{
					"hips": Vector3(16, 0, 0),
					"chest": Vector3(24, -8, 0),
					"@head": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, -0.24, -0.04),
					"hand": Vector3(-0.5, 0.6, -0.12),
					"blade": Vector3(-0.4, 0.2, -0.85),
					"left": Vector3(0.34, 0.5, 0.3)
				}
			],
			[0.68, "ease", {"hips_at": Vector3(0, -0.28, -0.05)}],
			[
				0.85,
				"in",
				{
					"hips": Vector3(-8, 0, 0),
					"chest": Vector3(-28, 0, 0),
					"@head": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, 0.06, 0),
					"hand": Vector3(-0.26, 1.18, -0.06),
					"blade": Vector3(0, 0.6, -0.8),
					"left": Vector3(0.3, 1, 0.2),
					"foot.L": Vector3(0.05, -0.05, -0.14),
					"foot.R": Vector3(-0.05, -0.02, -0.2)
				}
			],
			[
				1.1,
				"ease",
				{
					"chest": Vector3(-34, 0, 0),
					"hand": Vector3(-0.36, 1.2, -0.1),
					"blade": Vector3(0, 0.35, -0.94),
					"foot.L": Vector3(0.06, 0.16, 0.16),
					"foot.R": Vector3(-0.06, 0.18, 0.1)
				}
			],
			[
				1.3,
				"in",
				{
					"hips": Vector3(18, 0, 0),
					"spine": Vector3(14, 0, 0),
					"chest": Vector3(38, 0, 0),
					"@head": Vector3(14, 0, 0),
					"hips_at": Vector3(0, -0.22, 0.12),
					"hand": Vector3(-0.32, 0.78, 0.36),
					"blade": Vector3(0.03, 0.82, 0.57),
					"left": Vector3(0.46, 0.62, -0.04),
					"foot.L": Vector3(0.08, 0, 0.26),
					"foot.R": Vector3(-0.08, 0, -0.14)
				}
			],
			[1.5, "out", {"chest": Vector3(34, 0, 0), "hips_at": Vector3(0, -0.21, 0.1)}],
			[
				2.4,
				"ease",
				{
					"chest": Vector3(28, 6, 0),
					"@head": Vector3(26, 0, 0),
					"hips_at": Vector3(0.02, -0.2, 0.02)
				}
			],
			[2.7, "ease", {"chest": Vector3(18, -4, 0), "hips_at": Vector3(0, -0.17, -0.04)}],
			[3.5, "ease", READY],
		],
	},
}
