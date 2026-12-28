class_name KingStates
extends RefCounted
## O rei goblin fora dos golpes (PoseClips): sentado no trono, no fundo do salão, com o corpo a
## THRONE do lugar onde luta; o salto do trono para o meio; de joelhos; e a lâmina no escudo que
## chama os guardas. Poses do Claude.

const READY: Dictionary = KingClips.READY
const OVER: Vector3 = PoseClips.ACROSS
const SEATED: Dictionary = {
	"hips": Vector3(-6, 0, 0),
	"chest": Vector3(-4, 0, 0),
	"@head": Vector3(8, 0, 0),
	"hips_at": Vector3(0, -0.22, -0.06),
	"hand": Vector3(-0.42, 0.72, 0.22),
	"blade": Vector3(-0.12, -0.97, 0.14),
	"plane": OVER,
	"free": 1.0,
	"left": Vector3(0.34, 0.72, 0.24),
	"foot.L": Vector3(0.09, -0.06, 0.24),
	"foot.R": Vector3(-0.09, -0.06, 0.24),
	"root_at": Vector3(0, 0.56, -4.26)
}

const CLIPS: Dictionary[StringName, Dictionary] = {
	&"Waiting":
	{
		"seconds": 4.0,
		"loop": true,
		"keys":
		[
			[0.0, "ease", SEATED],
			# Entediado no trono, a mão no cutelo.
			[1.2, "ease", {"chest": Vector3(2, 6, 0), "@head": Vector3(14, 10, 6)}],
			[
				2.0,
				"ease",
				{
					"left": Vector3(0.24, 0.8, 0.3),
					"chest": Vector3(4, -4, 0),
					"@head": Vector3(16, -8, -4)
				}
			],
			[3.0, "ease", {"chest": Vector3(0, 0, 0), "left": Vector3(0.34, 0.72, 0.24)}],
			[4.0, "ease", SEATED],
		],
	},
	&"Rise":
	{
		"seconds": 2.4,
		"keys":
		[
			[0.0, "ease", SEATED],
			# Viu quem entrou.
			[0.3, "out", {"@head": Vector3(-6, 0, 0), "chest": Vector3(12, 0, 0)}],
			[
				0.62,
				"ease",
				{
					"hips": Vector3(18, 0, 0),
					"chest": Vector3(26, 0, 0),
					"@head": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, -0.2, 0.1),
					"hand": Vector3(-0.46, 0.62, -0.06),
					"blade": Vector3(-0.4, 0.1, -0.9),
					"left": Vector3(0.4, 0.5, 0.1)
				}
			],
			# Salta do trono para o meio do salão.
			[
				0.98,
				"line",
				{
					"hips": Vector3(-6, 0, 0),
					"chest": Vector3(-24, 0, 0),
					"hips_at": Vector3(0, 0.04, 0),
					"hand": Vector3(-0.3, 1.16, 0),
					"blade": Vector3(0, 0.8, -0.6),
					"left": Vector3(0.36, 1, 0.2),
					"foot.L": Vector3(0.05, 0.1, -0.1),
					"foot.R": Vector3(-0.05, 0.02, -0.2),
					"root_at": Vector3(0, 1.7, -2.2)
				}
			],
			[
				1.3,
				"line",
				{
					"hips": Vector3(20, 0, 0),
					"chest": Vector3(36, 0, 0),
					"@head": Vector3(4, 0, 0),
					"hips_at": Vector3(0, -0.24, 0.1),
					"hand": Vector3(-0.2, 0.62, 0.4),
					"blade": Vector3(-0.1, -0.1, 0.98),
					"left": Vector3(0.46, 0.6, 0),
					"foot.L": Vector3(0.08, 0, 0.2),
					"foot.R": Vector3(-0.08, 0, -0.14),
					"root_at": Vector3(0, 0, 0)
				}
			],
			[1.5, "out", {"chest": Vector3(32, 0, 0), "hips_at": Vector3(0, -0.22, 0.08)}],
			[
				1.95,
				"ease",
				{
					"hips": Vector3(-4, 0, 0),
					"chest": Vector3(-14, 0, 0),
					"@head": Vector3(-16, 0, 0),
					"hips_at": Vector3(0, 0.01, 0),
					"hand": Vector3(-0.5, 0.96, 0.1),
					"blade": Vector3(-0.3, 0.9, 0.1),
					"left": Vector3(0.52, 0.9, 0.14),
					"foot.L": Vector3(0.05, 0, 0.08),
					"foot.R": Vector3(-0.05, 0, -0.06)
				}
			],
			[2.4, "ease", READY],
		],
	},
	&"Broken":
	{
		"seconds": 2.6,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.22,
				"out",
				{
					"hips": Vector3(-14, 10, 0),
					"chest": Vector3(-26, 16, 8),
					"@head": Vector3(-34, 12, 10),
					"hips_at": Vector3(0.02, -0.02, -0.18),
					"hand": Vector3(-0.52, 0.74, 0.1),
					"blade": Vector3(-0.8, 0.1, -0.5),
					"left": Vector3(0.54, 0.8, 0.1),
					"foot.R": Vector3(-0.05, 0, -0.26)
				}
			],
			# De joelhos, a coroa torta.
			[
				0.62,
				"in",
				{
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(30, 0, 0),
					"@head": Vector3(30, 0, -12),
					"hips_at": Vector3(0, -0.26, -0.05),
					"hand": Vector3(-0.4, 0.5, 0.28),
					"blade": Vector3(-0.3, -0.45, 0.85),
					"left": Vector3(0.34, 0.42, 0.4)
				}
			],
			[1.1, "ease", {"@head": Vector3(24, 8, 14), "chest": Vector3(26, 6, 0)}],
			[1.65, "ease", {"@head": Vector3(30, -6, -12), "chest": Vector3(31, -4, 0)}],
			[2.1, "ease", {"@head": Vector3(8, 0, 0), "chest": Vector3(20, 0, 0)}],
			[2.6, "ease", READY],
		],
	},
	&"Vow":
	{
		"seconds": 2.6,
		"keys":
		[
			[0.0, "ease", READY],
			# Bate a lâmina no escudo três vezes: chama os seus.
			[
				0.35,
				"out",
				{
					"hips": Vector3(6, 0, 0),
					"chest": Vector3(20, 0, 0),
					"@head": Vector3(24, 0, 0),
					"hips_at": Vector3(0, -0.16, 0),
					"hand": Vector3(-0.3, 0.66, 0.34),
					"blade": Vector3(0.3, 0.2, 0.9),
					"left": Vector3(0.24, 0.62, 0.4)
				}
			],
			[
				0.5,
				"in",
				{
					"hand": Vector3(-0.1, 0.72, 0.4),
					"left": Vector3(0.16, 0.68, 0.42),
					"chest": Vector3(16, 0, 0)
				}
			],
			[0.68, "out", {"hand": Vector3(-0.4, 0.84, 0.24), "blade": Vector3(-0.1, 0.7, 0.7)}],
			[
				0.8,
				"in",
				{
					"hand": Vector3(-0.1, 0.74, 0.4),
					"blade": Vector3(0.3, 0.2, 0.9),
					"chest": Vector3(12, 0, 0)
				}
			],
			[0.98, "out", {"hand": Vector3(-0.42, 0.9, 0.2), "blade": Vector3(-0.1, 0.8, 0.6)}],
			[
				1.1,
				"in",
				{
					"hand": Vector3(-0.1, 0.76, 0.4),
					"blade": Vector3(0.3, 0.2, 0.9),
					"chest": Vector3(8, 0, 0)
				}
			],
			[
				1.45,
				"ease",
				{
					# O peito sobe e o queixo fica por cima dele, como no rugido (KingFeats).
					"hips": Vector3(0, 0, 0),
					"chest": Vector3(-14, 0, 0),
					"@head": Vector3(-9, 0, 0),
					"hips_at": Vector3(0, 0, -0.05),
					"hand": Vector3(-0.56, 1.08, 0),
					"blade": Vector3(-0.5, 0.85, -0.1),
					"left": Vector3(0.56, 1.04, 0.04)
				}
			],
			[
				1.6,
				"in",
				{
					"chest": Vector3(14, 0, 0),
					"@head": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.08),
					"hand": Vector3(-0.6, 0.74, 0.3),
					"blade": Vector3(-0.75, 0.1, 0.6),
					"left": Vector3(0.6, 0.7, 0.3)
				}
			],
			[2.1, "out", {"chest": Vector3(20, 0, 0), "@head": Vector3(-8, 0, 0)}],
			[2.6, "ease", READY],
		],
	},
}
