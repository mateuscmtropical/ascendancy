class_name IronhideStates
extends RefCounted
## O javali velho fora dos golpes (PoseClips): deitado na lama, o levantar que a sacode, caído de
## barriga e o erguer-se da segunda fase. Poses do Claude.

const READY: Dictionary = IronhideClips.READY
const WALLOWING: Dictionary = {
	"hips": Vector3(4, 0, 0),
	"chest": Vector3(6, 0, 0),
	"neck": Vector3(16.12, 0, 0),
	"head": Vector3(11.16, 0, 0),
	"tail": Vector3(10, 0, 0),
	"hips_at": Vector3(0, -0.1984, 0),
	"forefoot.L": Vector3(0.12, 0, 0.3),
	"forefoot.R": Vector3(-0.12, 0, 0.26),
	"hindfoot.L": Vector3(0.12, 0, 0.12),
	"hindfoot.R": Vector3(-0.12, 0, 0.14)
}

const CLIPS: Dictionary[StringName, Dictionary] = {
	&"stampede":
	{
		"seconds": 6.2,
		"keys":
		[
			[0.0, "ease", READY],
			# Raspa os dois cascos: vêm três.
			[0.3, "out", IronhideClips.LOW],
			[0.34, "out", {"forefoot.R": Vector3(-0.03, 0.12, 0.1)}],
			[0.48000000000000004, "in", {"forefoot.R": Vector3(-0.03, 0, -0.2)}],
			[0.6200000000000001, "out", {"forefoot.R": Vector3(-0.03, 0.12, 0.1)}],
			[0.76, "in", {"forefoot.R": Vector3(-0.03, 0, -0.2)}],
			[0.8, "out", {"forefoot.L": Vector3(0.03, 0.12, 0.1)}],
			[0.94, "in", {"forefoot.L": Vector3(0.03, 0, -0.2)}],
			[1.08, "out", {"forefoot.L": Vector3(0.03, 0.12, 0.1)}],
			[1.22, "in", {"forefoot.L": Vector3(0.03, 0, -0.2)}],
			[
				1.3,
				"ease",
				{
					"hips_at": Vector3(0, -0.0868, -0.18),
					"forefoot.L": Vector3(0.05, 0, 0.02),
					"forefoot.R": Vector3(-0.05, 0, 0.02)
				}
			],
			[
				1.488,
				"line",
				{
					"hips": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.03, 0.06),
					"forefoot.L": Vector3(0.02, 0.18, 0.24),
					"forefoot.R": Vector3(-0.02, 0.12, 0.28),
					"hindfoot.L": Vector3(0.02, 0.02, -0.22),
					"hindfoot.R": Vector3(-0.02, 0.06, -0.18),
					"chest": Vector3(10, 0, 0),
					"neck": Vector3(11.16, 0, 0),
					"head": Vector3(8.68, 0, 0),
					"tail": Vector3(30, 0, 0)
				}
			],
			[
				1.625,
				"line",
				{
					"hips": Vector3(10, 0, 0),
					"hips_at": Vector3(0, 0, 0.04),
					"forefoot.L": Vector3(0.02, 0.02, -0.22),
					"forefoot.R": Vector3(-0.02, 0.06, -0.16),
					"hindfoot.L": Vector3(0.02, 0.16, 0.2),
					"hindfoot.R": Vector3(-0.02, 0.1, 0.24)
				}
			],
			[
				1.762,
				"line",
				{
					"hips": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.03, 0.06),
					"forefoot.L": Vector3(0.02, 0.18, 0.24),
					"forefoot.R": Vector3(-0.02, 0.12, 0.28),
					"hindfoot.L": Vector3(0.02, 0.02, -0.22),
					"hindfoot.R": Vector3(-0.02, 0.06, -0.18)
				}
			],
			[1.9, "in", IronhideClips.HIT],
			[2.1, "out", IronhideClips.SKID],
			[2.55, "ease", IronhideClips.LOW],
			[
				2.788,
				"line",
				{
					"hips": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.03, 0.06),
					"forefoot.L": Vector3(0.02, 0.18, 0.24),
					"forefoot.R": Vector3(-0.02, 0.12, 0.28),
					"hindfoot.L": Vector3(0.02, 0.02, -0.22),
					"hindfoot.R": Vector3(-0.02, 0.06, -0.18),
					"chest": Vector3(10, 0, 0),
					"neck": Vector3(11.16, 0, 0),
					"head": Vector3(8.68, 0, 0),
					"tail": Vector3(30, 0, 0)
				}
			],
			[
				2.925,
				"line",
				{
					"hips": Vector3(10, 0, 0),
					"hips_at": Vector3(0, 0, 0.04),
					"forefoot.L": Vector3(0.02, 0.02, -0.22),
					"forefoot.R": Vector3(-0.02, 0.06, -0.16),
					"hindfoot.L": Vector3(0.02, 0.16, 0.2),
					"hindfoot.R": Vector3(-0.02, 0.1, 0.24)
				}
			],
			[
				3.062,
				"line",
				{
					"hips": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.03, 0.06),
					"forefoot.L": Vector3(0.02, 0.18, 0.24),
					"forefoot.R": Vector3(-0.02, 0.12, 0.28),
					"hindfoot.L": Vector3(0.02, 0.02, -0.22),
					"hindfoot.R": Vector3(-0.02, 0.06, -0.18)
				}
			],
			[3.2, "in", IronhideClips.HIT],
			[3.4, "out", IronhideClips.SKID],
			[3.85, "ease", IronhideClips.LOW],
			[
				4.088,
				"line",
				{
					"hips": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.03, 0.06),
					"forefoot.L": Vector3(0.02, 0.18, 0.24),
					"forefoot.R": Vector3(-0.02, 0.12, 0.28),
					"hindfoot.L": Vector3(0.02, 0.02, -0.22),
					"hindfoot.R": Vector3(-0.02, 0.06, -0.18),
					"chest": Vector3(10, 0, 0),
					"neck": Vector3(11.16, 0, 0),
					"head": Vector3(8.68, 0, 0),
					"tail": Vector3(30, 0, 0)
				}
			],
			[
				4.225,
				"line",
				{
					"hips": Vector3(10, 0, 0),
					"hips_at": Vector3(0, 0, 0.04),
					"forefoot.L": Vector3(0.02, 0.02, -0.22),
					"forefoot.R": Vector3(-0.02, 0.06, -0.16),
					"hindfoot.L": Vector3(0.02, 0.16, 0.2),
					"hindfoot.R": Vector3(-0.02, 0.1, 0.24)
				}
			],
			[
				4.362,
				"line",
				{
					"hips": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.03, 0.06),
					"forefoot.L": Vector3(0.02, 0.18, 0.24),
					"forefoot.R": Vector3(-0.02, 0.12, 0.28),
					"hindfoot.L": Vector3(0.02, 0.02, -0.22),
					"hindfoot.R": Vector3(-0.02, 0.06, -0.18)
				}
			],
			[4.5, "in", IronhideClips.HIT],
			# Sem fôlego nenhum.
			[4.75, "out", IronhideClips.SKID],
			[
				5.1,
				"ease",
				{
					"hips": Vector3(10, 0, 0),
					"chest": Vector3(12, 0, 0),
					"neck": Vector3(19.84, 8, 0),
					"head": Vector3(9.92, 0, 10),
					"hips_at": Vector3(0, -0.1364, 0),
					"forefoot.L": Vector3(0.07, 0, 0.14),
					"forefoot.R": Vector3(-0.07, 0, 0.1),
					"hindfoot.L": Vector3(0.05, 0, 0.05),
					"hindfoot.R": Vector3(-0.05, 0, 0.08)
				}
			],
			[5.5, "ease", {"neck": Vector3(18.6, -8, 0), "hips_at": Vector3(0, -0.1116, 0)}],
			[5.8, "ease", {"neck": Vector3(19.84, 6, 0), "hips_at": Vector3(0, -0.124, 0)}],
			[6.2, "ease", READY],
		],
	},
	&"Waiting":
	{
		"seconds": 4.0,
		"loop": true,
		"keys":
		[
			[0.0, "ease", WALLOWING],
			# Deitado na lama, o flanco sobe e desce.
			[
				1.3,
				"ease",
				{
					"hips_at": Vector3(0, -0.186, 0),
					"neck": Vector3(14.88, 4, 0),
					"head": Vector3(11.16, 4, 4)
				}
			],
			[
				2.4,
				"ease",
				{
					"hips_at": Vector3(0, -0.1984, 0),
					"neck": Vector3(17.36, -4, 0),
					"tail": Vector3(-10, 14, 0)
				}
			],
			[2.8, "ease", {"tail": Vector3(10, -14, 0)}],
			[4.0, "ease", WALLOWING],
		],
	},
	&"Rise":
	{
		"seconds": 2.4,
		"keys":
		[
			[0.0, "ease", WALLOWING],
			# O focinho sobe primeiro.
			[0.3, "out", {"neck": Vector3(-14, 0, 0), "head": Vector3(-10, 0, 0)}],
			[
				0.7,
				"ease",
				{
					"hips": Vector3(-16, 0, 0),
					"chest": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, -0.0992, 0.02),
					"forefoot.L": Vector3(0.05, 0, 0.12),
					"forefoot.R": Vector3(-0.05, 0, 0.08)
				}
			],
			[
				1.0,
				"out",
				{
					"hips": Vector3(0, 0, 0),
					"chest": Vector3(4, 0, 0),
					"neck": Vector3(3.72, 0, 0),
					"hips_at": Vector3(0, 0, 0),
					"hindfoot.L": Vector3(0.03, 0, 0),
					"hindfoot.R": Vector3(-0.03, 0, 0)
				}
			],
			[
				1.15,
				"line",
				{
					"hips": Vector3(0, 0, 10),
					"neck": Vector3(3.72, 14, 14),
					"hips_at": Vector3(0.04, 0, 0)
				}
			],
			[
				1.27,
				"line",
				{
					"hips": Vector3(0, 0, -10),
					"neck": Vector3(3.72, -14, -14),
					"hips_at": Vector3(-0.04, 0, 0)
				}
			],
			# Sacode a lama.
			[
				1.39,
				"line",
				{
					"hips": Vector3(0, 0, 8),
					"neck": Vector3(3.72, 12, 12),
					"hips_at": Vector3(0.03, 0, 0)
				}
			],
			[
				1.51,
				"line",
				{"hips": Vector3(0, 0, 0), "neck": Vector3(3.72, 0, 0), "hips_at": Vector3(0, 0, 0)}
			],
			[
				1.8,
				"out",
				{
					"hips": Vector3(-6, 0, 0),
					"chest": Vector3(-8, 0, 0),
					"neck": Vector3(-26, 0, 0),
					"head": Vector3(-20, 0, 0),
					"hips_at": Vector3(0, 0.02, -0.03)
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
				0.2,
				"out",
				{
					"hips": Vector3(-10, 0, 8),
					"chest": Vector3(-8, 0, 10),
					"neck": Vector3(-20, 0, 14),
					"head": Vector3(-10, 0, 10),
					"hips_at": Vector3(0.06, 0.02, -0.12),
					"forefoot.L": Vector3(0.06, 0.1, 0.1)
				}
			],
			# As patas abrem: caiu de barriga.
			[
				0.6,
				"in",
				{
					"hips": Vector3(8, 0, -8),
					"chest": Vector3(10, 0, -8),
					"neck": Vector3(18.6, 0, -14),
					"head": Vector3(12.4, 0, -16),
					"hips_at": Vector3(-0.05, -0.1736, 0),
					"forefoot.L": Vector3(0.12, 0, 0.2),
					"forefoot.R": Vector3(-0.14, 0, 0.16),
					"hindfoot.L": Vector3(0.1, 0, 0.06),
					"hindfoot.R": Vector3(-0.12, 0, 0.1)
				}
			],
			[1.1, "ease", {"neck": Vector3(16.12, 12, 10), "head": Vector3(9.92, 0, 12)}],
			[1.65, "ease", {"neck": Vector3(18.6, -10, -10), "head": Vector3(11.16, 0, -12)}],
			[
				2.1,
				"ease",
				{
					"hips": Vector3(0, 0, 0),
					"chest": Vector3(6, 0, 0),
					"neck": Vector3(9.92, 0, 0),
					"head": Vector3(4.96, 0, 0),
					"hips_at": Vector3(0, -0.0868, 0)
				}
			],
			[2.6, "ease", READY],
		],
	},
	&"Vow":
	{
		"seconds": 2.6,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.4,
				"out",
				{
					"hips": Vector3(4, 0, 0),
					"chest": Vector3(12, 0, 0),
					"neck": Vector3(17.36, 0, 0),
					"head": Vector3(11.16, 0, 0),
					"hips_at": Vector3(0, -0.0868, -0.08)
				}
			],
			[0.55, "line", {"hips": Vector3(4, 0, -9), "neck": Vector3(14.88, -10, -14)}],
			[0.67, "line", {"hips": Vector3(4, 0, 9), "neck": Vector3(14.88, 10, 14)}],
			[0.79, "line", {"hips": Vector3(4, 0, -9), "neck": Vector3(14.88, -10, -14)}],
			[0.91, "line", {"hips": Vector3(4, 0, 9), "neck": Vector3(14.88, 10, 14)}],
			[1.03, "line", {"hips": Vector3(4, 0, -9), "neck": Vector3(14.88, -10, -14)}],
			# As placas estalam; ele se ergue inteiro.
			[
				1.45,
				"out",
				{
					"hips": Vector3(-34, 0, 0),
					"chest": Vector3(-14, 0, 0),
					"neck": Vector3(-22, 0, 0),
					"head": Vector3(-18, 0, 0),
					"hips_at": Vector3(0, 0.07, -0.08),
					"forefoot.L": Vector3(0.04, 0.46, 0.1),
					"forefoot.R": Vector3(-0.04, 0.54, 0.16)
				}
			],
			[
				1.6,
				"in",
				{
					"hips": Vector3(10, 0, 0),
					"chest": Vector3(8, 0, 0),
					"neck": Vector3(2.48, 0, 0),
					"head": Vector3(-8, 0, 0),
					"hips_at": Vector3(0, -0.0992, 0.06),
					"forefoot.L": Vector3(0.08, 0, 0.16),
					"forefoot.R": Vector3(-0.08, 0, 0.14)
				}
			],
			[
				2.1,
				"out",
				{
					"hips": Vector3(4, 0, 0),
					"neck": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, -0.0496, 0)
				}
			],
			[2.6, "ease", READY],
		],
	},
}
