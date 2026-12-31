class_name IronhideClips
extends RefCounted
## Os golpes do Ironhide (mini_southwest) em poses (PoseClips), nos tempos do IronhideMoves. Javali
## velho, pesado na frente: a cabeça baixa avisa a presa, o casco que raspa avisa a corrida, e ele
## leva tempo para parar. Tempos e poses do Claude.

const RIG: Dictionary = PoseClips.WOLF
const BULK: Dictionary[String, float] = {"chest": 1.1, "head": 0.95}

const READY: Dictionary = {
	"hips": Vector3(0, 0, 0),
	"chest": Vector3(6, 0, 0),
	"neck": Vector3(4.96, 0, 0),
	"head": Vector3(2.48, 0, 0),
	"tail": Vector3(-10, 0, 0),
	"hips_at": Vector3(0, -0.0124, 0),
	"forefoot.L": Vector3(0.02, 0, 0.02),
	"forefoot.R": Vector3(-0.02, 0, 0),
	"hindfoot.L": Vector3(0.02, 0, 0),
	"hindfoot.R": Vector3(-0.02, 0, 0)
}
const LOW: Dictionary = {
	"hips": Vector3(2, 0, 0),
	"chest": Vector3(12, 0, 0),
	"neck": Vector3(14.88, 0, 0),
	"head": Vector3(11.16, 0, 0),
	"tail": Vector3(24, 0, 0),
	"hips_at": Vector3(0, -0.062, -0.1),
	"forefoot.L": Vector3(0.05, 0, 0.06),
	"forefoot.R": Vector3(-0.05, 0, 0.04),
	"hindfoot.L": Vector3(0.04, 0, -0.04),
	"hindfoot.R": Vector3(-0.04, 0, -0.02)
}
const HIT: Dictionary = {
	"hips": Vector3(-18, 0, 0),
	"chest": Vector3(-22, 0, 0),
	"neck": Vector3(-36, 0, 0),
	"head": Vector3(-24, 0, 0),
	"hips_at": Vector3(0, 0.06, 0.16),
	"forefoot.L": Vector3(0.05, 0.22, 0.3),
	"forefoot.R": Vector3(-0.05, 0.16, 0.26),
	"hindfoot.L": Vector3(0.02, 0, -0.2),
	"hindfoot.R": Vector3(-0.02, 0.02, -0.14)
}
const SKID: Dictionary = {
	"hips": Vector3(20, 0, 0),
	"chest": Vector3(6, 0, 0),
	"neck": Vector3(-12, 0, 0),
	"head": Vector3(-6, 0, 0),
	"hips_at": Vector3(0, -0.11, 0.04),
	"forefoot.L": Vector3(0.09, 0, 0.32),
	"forefoot.R": Vector3(-0.09, 0, 0.28),
	"hindfoot.L": Vector3(0.06, 0, 0.16),
	"hindfoot.R": Vector3(-0.06, 0, 0.2)
}

const STRIKES: Dictionary[StringName, Dictionary] = {
	&"tusk_toss":
	{
		"seconds": 2.3,
		"keys":
		[
			[0.0, "ease", READY],
			# A cabeça vai ao chão, as presas raspam a lama (ref: Zhu Bajie javali fase 2).
			[
				0.31,
				"out",
				{
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(14, -8, 0),
					"neck": Vector3(18, -14, 0),
					"head": Vector3(14, -8, -10),
					"hips_at": Vector3(0, -0.08, -0.16),
					"forefoot.L": Vector3(0.05, 0, 0.06),
					"forefoot.R": Vector3(-0.05, 0, 0.06)
				}
			],
			[
				0.68,
				"ease",
				{
					"hips": Vector3(10, 0, 0),
					"chest": Vector3(16, -10, 0),
					"neck": Vector3(20, -16, 0),
					"head": Vector3(16, -10, -14),
					"hips_at": Vector3(0, -0.095, -0.21)
				}
			],
			# Primeiro empurra com as patas de trás. O focinho arranca com força por último.
			[
				0.75,
				"in",
				{
					"hips": Vector3(-10, 6, -6),
					"chest": Vector3(4, 8, -6),
					"hips_at": Vector3(-0.02, -0.05, -0.02),
					"forefoot.R": Vector3(-0.06, 0.08, 0.14)
				}
			],
			[
				0.82,
				"line",
				{
					"hips": Vector3(-18, 0, 0),
					"chest": Vector3(-22, 6, 0),
					"neck": Vector3(-36, 12, 0),
					"head": Vector3(-28, 8, 8),
					"hips_at": Vector3(0, 0.06, 0.16),
					"forefoot.L": Vector3(0.04, 0.2, 0.24),
					"forefoot.R": Vector3(-0.04, 0.12, 0.2)
				}
			],
			[
				0.94,
				"out",
				{
					"hips": Vector3(-24, 0, 0),
					"chest": Vector3(-28, 8, 0),
					"neck": Vector3(-42, 14, 0),
					"head": Vector3(-32, 8, 10),
					"hips_at": Vector3(0, 0.09, 0.15),
					"forefoot.L": Vector3(0.05, 0.32, 0.26),
					"forefoot.R": Vector3(-0.05, 0.24, 0.26)
				}
			],
			# Javali, 365–366 s. Uma pata já apoia enquanto o pescoço ainda volta.
			[
				1.21,
				"in",
				{
					"forefoot.L": Vector3(0.05, 0.09, 0.17),
					"forefoot.R": Vector3(-0.06, 0, 0.08),
					"neck": Vector3(-9, 6, 0),
					"head": Vector3(-17, 0, 5),
					"hips_at": Vector3(0.025, -0.065, 0.09)
				}
			],
			[
				1.3,
				"in",
				{
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(12, 0, 0),
					"neck": Vector3(11.0, 0, 0),
					"head": Vector3(6.0, 0, 0),
					"hips_at": Vector3(0, -0.09, 0.05),
					"forefoot.L": Vector3(0.06, 0, 0.12),
					"forefoot.R": Vector3(-0.06, 0, 0.08)
				}
			],
			[
				1.75,
				"ease",
				{
					"neck": Vector3(13.64, 6, 0),
					"head": Vector3(6.2, 0, 6),
					"hips_at": Vector3(0, -0.0496, 0)
				}
			],
			[2.3, "ease", READY],
		],
	},
	&"side_swipe":
	{
		"seconds": 2.6,
		"keys":
		[
			[0.0, "ease", READY],
			# Enrola o tronco e vira o focinho para um lado inteiro (ref: Zhu Bajie javali).
			[
				0.36,
				"out",
				{
					"hips": Vector3(4, -14, -6),
					"chest": Vector3(8, -22, -6),
					"neck": Vector3(8.0, -38, 0),
					"head": Vector3(5.0, -26, -14),
					"hips_at": Vector3(-0.07, -0.05, -0.1),
					"forefoot.R": Vector3(-0.07, 0, -0.05)
				}
			],
			[0.64, "ease", {"neck": Vector3(8.0, -44, 0), "head": Vector3(5.0, -30, -18)}],
			[
				0.8,
				"line",
				{
					"hips": Vector3(4, 14, 8),
					"chest": Vector3(8, 20, -10),
					"neck": Vector3(0, -12, 0),
					"head": Vector3(-8, -8, 12),
					"hips_at": Vector3(0.07, -0.035, 0.12),
					"forefoot.L": Vector3(0.1, 0, 0.15)
				}
			],
			[
				0.93,
				"out",
				{
					"hips": Vector3(2, 16, 6),
					"chest": Vector3(6, 30, 6),
					"neck": Vector3(6.2, 46, 0),
					"head": Vector3(3.72, 30, 18),
					"hips_at": Vector3(0.09, -0.045, 0.04)
				}
			],
			[1.39, "ease", {"neck": Vector3(9, 46, 0), "hips_at": Vector3(0.09, -0.075, -0.11)}],
			[
				1.55,
				"line",
				{
					"hips": Vector3(4, -14, -8),
					"chest": Vector3(12, -22, 10),
					"neck": Vector3(4, 12, 0),
					"head": Vector3(-6, 8, -16),
					"hips_at": Vector3(-0.07, -0.035, 0.14),
					"forefoot.R": Vector3(-0.1, 0, 0.17)
				}
			],
			[
				1.68,
				"out",
				{
					"hips": Vector3(2, -16, -6),
					"chest": Vector3(6, -28, -6),
					"neck": Vector3(7, -42, 0),
					"head": Vector3(3, -26, -18),
					"hips_at": Vector3(-0.09, -0.055, 0.08)
				}
			],
			[
				1.96,
				"ease",
				{
					"hips": Vector3(2, 0, 0),
					"chest": Vector3(8, 0, 0),
					"neck": Vector3(11.16, 0, 0),
					"head": Vector3(4.96, 0, 0),
					"hips_at": Vector3(0, -0.0372, 0)
				}
			],
			[2.6, "ease", READY],
		],
	},
	&"long_charge":
	{
		"seconds": 3.7,
		"keys":
		[
			[0.0, "ease", READY],
			# Raspa o casco: é daqui que ele vai.
			[0.3, "out", LOW],
			[0.36, "out", {"forefoot.R": Vector3(-0.03, 0.12, 0.1)}],
			[0.5, "in", {"forefoot.R": Vector3(-0.03, 0, -0.2)}],
			[0.64, "out", {"forefoot.R": Vector3(-0.03, 0.12, 0.1)}],
			[0.78, "in", {"forefoot.R": Vector3(-0.03, 0, -0.2)}],
			[
				0.95,
				"ease",
				{"hips_at": Vector3(0, -0.0868, -0.18), "forefoot.R": Vector3(-0.05, 0, 0.02)}
			],
			[
				1.12,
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
				1.24,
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
				1.36,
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
			[
				1.48,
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
			[1.6, "in", HIT],
			# Freia na dianteira. A garupa continua vindo (javali, 282–283,5 s).
			[
				1.73,
				"out",
				{
					"forefoot.L": Vector3(0.09, 0, 0.32),
					"forefoot.R": Vector3(-0.07, 0.045, 0.29),
					"hips": Vector3(17, 0, 3),
					"hips_at": Vector3(0.025, -0.08, 0.13),
					"neck": Vector3(-19, 0, 0),
					"head": Vector3(-12, 0, 0)
				}
			],
			# Freia nas quatro patas, ofegante: a abertura.
			[1.85, "out", SKID],
			[
				2.02,
				"out",
				{
					"neck": Vector3(15, 4, 0),
					"head": Vector3(5, 0, 6),
					"hips_at": Vector3(0, -0.13, 0.03)
				}
			],
			[
				2.3,
				"ease",
				{
					"hips": Vector3(6, 0, 0),
					"neck": Vector3(12.4, 8, 0),
					"head": Vector3(7.44, 0, 8),
					"hips_at": Vector3(0, -0.0744, 0),
					"forefoot.L": Vector3(0.05, 0, 0.1),
					"forefoot.R": Vector3(-0.05, 0, 0.06),
					"hindfoot.L": Vector3(0.04, 0, 0.02),
					"hindfoot.R": Vector3(-0.04, 0, 0.04)
				}
			],
			[
				2.7,
				"ease",
				{
					"neck": Vector3(14.88, -8, 0),
					"head": Vector3(8.68, 0, -8),
					"hips_at": Vector3(0, -0.0558, 0)
				}
			],
			[3.1, "ease", {"neck": Vector3(12.4, 6, 0), "hips_at": Vector3(0, -0.0682, 0)}],
			[3.7, "ease", READY],
		],
	},
	&"trample":
	{
		"seconds": 3.0,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.35,
				"out",
				{
					"hips": Vector3(4, 0, 0),
					"chest": Vector3(4, 0, 0),
					"neck": Vector3(9.92, 0, 0),
					"hips_at": Vector3(0, -0.0992, -0.12),
					"hindfoot.L": Vector3(0.04, 0, 0.05),
					"hindfoot.R": Vector3(-0.04, 0, 0.05)
				}
			],
			# De pé nas patas de trás (empinada alta e pesada, ref: Zhu Bajie javali fase 2).
			[
				0.8,
				"out",
				{
					"hips": Vector3(-48, 0, 0),
					"chest": Vector3(-16, 0, 0),
					"neck": Vector3(-10, 0, 0),
					"head": Vector3(4.96, 0, 0),
					"hips_at": Vector3(0, 0.12, -0.1),
					"forefoot.L": Vector3(0.05, 0.62, 0.12),
					"forefoot.R": Vector3(-0.05, 0.7, 0.18)
				}
			],
			[
				1.0,
				"ease",
				{
					"hips": Vector3(-54, 0, 0),
					"chest": Vector3(-18, 0, 0),
					"hips_at": Vector3(0, 0.13, -0.12),
					"forefoot.L": Vector3(0.06, 0.72, 0.16),
					"forefoot.R": Vector3(-0.06, 0.64, 0.12)
				}
			],
			[
				1.2,
				"in",
				{
					"hips": Vector3(10, 0, 0),
					"chest": Vector3(10, 0, 0),
					"neck": Vector3(8, 0, 0),
					"head": Vector3(6.0, 0, 0),
					"hips_at": Vector3(0, -0.125, 0.08),
					"forefoot.L": Vector3(0.11, 0, 0.2),
					"forefoot.R": Vector3(-0.11, 0, 0.18),
					"hindfoot.L": Vector3(0.05, 0.08, 0),
					"hindfoot.R": Vector3(-0.05, 0.04, 0.04)
				}
			],
			[
				1.35,
				"out",
				{
					"hips": Vector3(5, 0, 0),
					"hips_at": Vector3(0, -0.099, 0.05),
					"hindfoot.L": Vector3(0.04, 0, 0),
					"hindfoot.R": Vector3(-0.04, 0, 0.03)
				}
			],
			[
				2.0,
				"ease",
				{
					"neck": Vector3(6, 8, 6),
					"head": Vector3(7.44, 4, 8),
					"hips_at": Vector3(0, -0.08, 0.02)
				}
			],
			[2.4, "ease", {"neck": Vector3(10, -8, -6), "hips_at": Vector3(0, -0.062, 0)}],
			[3.0, "ease", READY],
		],
	},
}


static func clips() -> Dictionary:
	return STRIKES.merged(IronhideStates.CLIPS).merged(SmallClips.BOAR)
