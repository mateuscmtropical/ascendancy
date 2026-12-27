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
	"hips": Vector3(-6, 0, 0),
	"chest": Vector3(-8, 0, 0),
	"neck": Vector3(-24, 0, 0),
	"head": Vector3(-14, 0, 0),
	"hips_at": Vector3(0, 0.02, 0.12),
	"forefoot.L": Vector3(0.03, 0.08, 0.26),
	"forefoot.R": Vector3(-0.03, 0.02, 0.22),
	"hindfoot.L": Vector3(0.02, 0, -0.16),
	"hindfoot.R": Vector3(-0.02, 0.02, -0.1)
}
const SKID: Dictionary = {
	"hips": Vector3(14, 0, 0),
	"chest": Vector3(4, 0, 0),
	"neck": Vector3(-8, 0, 0),
	"head": Vector3(-4, 0, 0),
	"hips_at": Vector3(0, -0.0868, 0.02),
	"forefoot.L": Vector3(0.07, 0, 0.26),
	"forefoot.R": Vector3(-0.07, 0, 0.22),
	"hindfoot.L": Vector3(0.05, 0, 0.14),
	"hindfoot.R": Vector3(-0.05, 0, 0.18)
}

const STRIKES: Dictionary[StringName, Dictionary] = {
	&"tusk_toss":
	{
		"seconds": 2.3,
		"keys":
		[
			[0.0, "ease", READY],
			# A cabeça vai ao chão, as presas por baixo.
			[
				0.31,
				"out",
				{
					"hips": Vector3(4, 0, 0),
					"chest": Vector3(9, -6, 0),
					"neck": Vector3(13, -10, 0),
					"head": Vector3(8, -6, -8),
					"hips_at": Vector3(0, -0.0558, -0.13),
					"forefoot.L": Vector3(0.04, 0, 0.05),
					"forefoot.R": Vector3(-0.04, 0, 0.05)
				}
			],
			[
				0.68,
				"ease",
				{
					"neck": Vector3(14, -12, 0),
					"head": Vector3(9, -8, -12),
					"hips_at": Vector3(0, -0.0744, -0.17)
				}
			],
			# Primeiro empurra com as patas de trás. O focinho sobe por último.
			[
				0.75,
				"in",
				{
					"hips": Vector3(-6, 4, -4),
					"chest": Vector3(4, 6, -4),
					"hips_at": Vector3(-0.02, -0.06, -0.02),
					"forefoot.R": Vector3(-0.05, 0.06, 0.12)
				}
			],
			[
				0.82,
				"line",
				{
					"hips": Vector3(-8, 0, 0),
					"chest": Vector3(-14, 4, 0),
					"neck": Vector3(-30, 10, 0),
					"head": Vector3(-22, 6, 6),
					"hips_at": Vector3(0, 0.03, 0.14),
					"forefoot.L": Vector3(0.03, 0.1, 0.2),
					"forefoot.R": Vector3(-0.03, 0.02, 0.16)
				}
			],
			[
				0.94,
				"out",
				{
					"hips": Vector3(-14, 0, 0),
					"chest": Vector3(-20, 6, 0),
					"neck": Vector3(-36, 12, 0),
					"head": Vector3(-26, 6, 8),
					"hips_at": Vector3(0, 0.05, 0.12),
					"forefoot.L": Vector3(0.03, 0.2, 0.22),
					"forefoot.R": Vector3(-0.03, 0.12, 0.22)
				}
			],
			[
				1.3,
				"in",
				{
					"hips": Vector3(6, 0, 0),
					"chest": Vector3(10, 0, 0),
					"neck": Vector3(9.92, 0, 0),
					"head": Vector3(4.96, 0, 0),
					"hips_at": Vector3(0, -0.062, 0.04),
					"forefoot.L": Vector3(0.04, 0, 0.1),
					"forefoot.R": Vector3(-0.04, 0, 0.06)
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
			# Vira o focinho para um lado inteiro.
			[
				0.36,
				"out",
				{
					"hips": Vector3(2, -8, 0),
					"chest": Vector3(6, -14, 0),
					"neck": Vector3(7.44, -34, 0),
					"head": Vector3(4.96, -22, -10),
					"hips_at": Vector3(-0.05, -0.0372, -0.08),
					"forefoot.R": Vector3(-0.05, 0, -0.04)
				}
			],
			[0.64, "ease", {"neck": Vector3(7.44, -40, 0), "head": Vector3(4.96, -26, -14)}],
			[
				0.8,
				"line",
				{
					"hips": Vector3(2, 8, 0),
					"chest": Vector3(6, 12, -6),
					"neck": Vector3(2, -10, 0),
					"head": Vector3(-5, -6, 8),
					"hips_at": Vector3(0.05, -0.031, 0.08),
					"forefoot.L": Vector3(0.07, 0, 0.12)
				}
			],
			[
				0.93,
				"out",
				{
					"chest": Vector3(6, 22, 0),
					"neck": Vector3(6.2, 42, 0),
					"head": Vector3(3.72, 26, 14),
					"hips_at": Vector3(0.07, -0.0372, 0.02)
				}
			],
			[1.39, "ease", {"neck": Vector3(9, 43, 0), "hips_at": Vector3(0.07, -0.065, -0.09)}],
			[
				1.55,
				"line",
				{
					"hips": Vector3(2, -8, 0),
					"chest": Vector3(10, -14, 6),
					"neck": Vector3(5, 10, 0),
					"head": Vector3(-2, 6, -12),
					"hips_at": Vector3(-0.05, -0.031, 0.1),
					"forefoot.R": Vector3(-0.07, 0, 0.14)
				}
			],
			[
				1.68,
				"out",
				{
					"chest": Vector3(6, -20, 0),
					"neck": Vector3(7, -37, 0),
					"head": Vector3(3, -22, -14),
					"hips_at": Vector3(-0.07, -0.045, 0.06)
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
			# Freia nas quatro patas, ofegante: a abertura.
			[1.85, "out", SKID],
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
			# De pé nas patas de trás.
			[
				0.8,
				"out",
				{
					"hips": Vector3(-40, 0, 0),
					"chest": Vector3(-12, 0, 0),
					"neck": Vector3(-6, 0, 0),
					"head": Vector3(4.96, 0, 0),
					"hips_at": Vector3(0, 0.08, -0.08),
					"forefoot.L": Vector3(0.04, 0.52, 0.1),
					"forefoot.R": Vector3(-0.04, 0.6, 0.16)
				}
			],
			[
				1.0,
				"ease",
				{
					"hips": Vector3(-44, 0, 0),
					"forefoot.L": Vector3(0.04, 0.62, 0.14),
					"forefoot.R": Vector3(-0.04, 0.54, 0.1)
				}
			],
			[
				1.2,
				"in",
				{
					"hips": Vector3(5, 0, 0),
					"chest": Vector3(4, 0, 0),
					"neck": Vector3(4, 0, 0),
					"head": Vector3(4.96, 0, 0),
					"hips_at": Vector3(0, -0.0992, 0.06),
					"forefoot.L": Vector3(0.08, 0, 0.16),
					"forefoot.R": Vector3(-0.08, 0, 0.14),
					"hindfoot.L": Vector3(0.04, 0.06, 0),
					"hindfoot.R": Vector3(-0.04, 0.03, 0.03)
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
