class_name FrostmaneClips
extends RefCounted
## Os golpes da Frostmane (mini_north) em poses (PoseClips), com os tempos do BossCatalog. Loba
## grande: o corpo avisa antes da boca. Cabeça de lado, mordida; pata no ar, patada; anca no chão,
## salto; garupa torcida, giro; focinho para o teto, geada. Tempos e poses do Claude.

const RIG: Dictionary = {"legs": PoseClips.WOLF["legs"], "hocks": true}
## A juba e a cauda da alfa. Escalar o peito alongaria também as pernas da frente.
const BULK: Dictionary[String, float] = {"neck": 1.055, "tail": 1.06}

const POUNCE: GDScript = preload("res://features/floor/moves/wolf_pounce.gd")
const READY: Dictionary = POUNCE.READY
const CROUCH: Dictionary = POUNCE.CROUCH
const LUNGE_REACH: Dictionary = {
	"forefoot.L": Vector3(0.04, 0.11, 0.21),
	"forefoot.R": Vector3(-0.04, 0.09, 0.14),
	"hips_at": Vector3(0, -0.14, 0.05),
	"jaw": Vector3(27, 0, 0),
}
## O bote rasteiro termina com dois passos de volta à guarda.
const LUNGE_RETURN: Array = [
	# Firma a frente antes de trazer as patas de trás.
	[
		0.5,
		"out",
		{
			"forefoot.L": Vector3(0.04, 0, 0.36),
			"forefoot.R": Vector3(-0.04, 0, 0.3),
			"hindfoot.L": Vector3(0.02, 0.115, 0.06),
			"hindfoot.R": Vector3(-0.02, 0.09, 0.04),
			"hips_at": Vector3(0, -0.12, 0.26),
			"neck": Vector3(6, 15, 0),
		}
	],
	# Sacode o que mordeu.
	[
		0.58,
		"out",
		{
			"hindfoot.L": READY["hindfoot.L"],
			"hindfoot.R": READY["hindfoot.R"],
			"hips_at": Vector3(0, -0.09, 0.18),
			"neck": Vector3(10, 26, 0),
			"head": Vector3(0, 12, 26)
		}
	],
	[0.72, "ease", {"neck": Vector3(10, -22, 0), "head": Vector3(0, -10, -24)}],
	# Recolhe uma de cada vez para emendar o próximo golpe.
	[0.82, "ease", {"forefoot.R": Vector3(-0.03, 0.09, 0.15), "neck": Vector3(12, -10, 0)}],
	[
		0.92,
		"ease",
		{
			"forefoot.R": READY["forefoot.R"],
			"hips_at": Vector3(0, -0.09, 0.09),
			"head": Vector3(-5, 0, -6)
		}
	],
	[1.0, "ease", {"forefoot.L": Vector3(0.03, 0.095, 0.18), "neck": Vector3(8, 3, 0)}],
	[1.1, "ease", READY],
	[1.3, "ease", READY],
]
const FANGS: Dictionary = {
	"jaw": Vector3(34, 0, 0),
	"chest": Vector3(-5, 0, 0),
	"neck": Vector3(-22, 0, 0),
	"tail_tip": Vector3(15, 5, 0),
}

const STRIKES: Dictionary[StringName, Dictionary] = {
	# Duas mordidas, uma de cada lado, com um passo em cada (ref: Red Wolf of Radagon).
	&"twin_bite":
	{
		"seconds": 2.6,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.45,
				"out",
				{
					"jaw": Vector3(20, 0, 0),
					"tail": Vector3(6, -26, 0),
					"hips": Vector3(6, -8, -4),
					"chest": Vector3(-12, 16, 4),
					"neck": Vector3(-24, 28, 0),
					"head": Vector3(-10, 12, 22),
					"hips_at": Vector3(-0.02, -0.13, -0.18),
				}
			],
			[
				0.62,
				"ease",
				{
					"jaw": Vector3(36, 0, 0),
					"forefoot.R": Vector3(-0.05, 0.11, 0.04),
					"tail_tip": Vector3(12, 22, 0),
					"chest": Vector3(-14, 20, 6),
					"neck": Vector3(-30, 32, 0),
					"hips_at": Vector3(-0.03, -0.15, -0.21)
				}
			],
			[
				0.75,
				"in",
				{
					"jaw": Vector3.ZERO,
					"hips": Vector3(4, 10, 4),
					"chest": Vector3(14, -14, -6),
					"neck": Vector3(20, -22, 0),
					"head": Vector3(-4, -8, -26),
					"hips_at": Vector3(0.02, -0.09, 0.25),
					"forefoot.R": Vector3(-0.04, 0, 0.26),
				}
			],
			# O peito amortece o primeiro bote. A cauda ainda vem do lado oposto.
			[
				0.86,
				"out",
				{
					"hips_at": Vector3(0.03, -0.14, 0.26),
					"chest": Vector3(16, -20, -8),
					"neck": Vector3(20, -30, 0),
					"head": Vector3(6, -12, -28),
					"tail": Vector3(22, 28, 0),
				}
			],
			[0.97, "ease", {"neck": Vector3(18, -32, 0), "head": Vector3(8, -12, -24)}],
			# Lobo, 23–24 s. Retira o focinho primeiro, prende a mandíbula mais um instante.
			[
				1.08,
				"out",
				{
					"jaw": Vector3(2, 0, 0),
					"head": Vector3(2, -3, -8),
					"neck": Vector3(-4, -34, 0),
					"hips_at": Vector3(0.05, -0.16, 0.13),
					"tail_tip": Vector3(14, 36, 0)
				}
			],
			[
				1.2,
				"ease",
				{
					"jaw": Vector3(36, 0, 0),
					"forefoot.L": Vector3(0.05, 0.11, 0.07),
					"tail_tip": Vector3(16, -24, 0),
					"tail": Vector3(8, 22, 0),
					"hips": Vector3(6, 10, 4),
					"chest": Vector3(-10, -18, -6),
					"neck": Vector3(-24, -32, 0),
					"head": Vector3(-8, -12, -22),
					"hips_at": Vector3(0.03, -0.14, -0.06),
				}
			],
			[
				1.35,
				"in",
				{
					"jaw": Vector3.ZERO,
					"hips": Vector3(6, -10, -4),
					"chest": Vector3(16, 14, 6),
					"neck": Vector3(22, 24, 0),
					"head": Vector3(-4, 8, 26),
					"hips_at": Vector3(-0.02, -0.11, 0.32),
					"forefoot.L": Vector3(0.04, 0, 0.3),
				}
			],
			[
				1.48,
				"out",
				{
					"chest": Vector3(16, 22, 8),
					"neck": Vector3(18, 34, 0),
					"head": Vector3(4, 14, 26),
					"tail": Vector3(22, -28, 0),
					"hips_at": Vector3(-0.03, -0.15, 0.3),
					"tail_end": Vector3(18, 22, 0)
				}
			],
			[
				2.0,
				"ease",
				{
					"hips": Vector3(2, 0, 0),
					"chest": Vector3(6, 4, 0),
					"neck": Vector3(22, 4, 0),
					"head": Vector3(6, 0, 0),
					"hips_at": Vector3(0, -0.1, 0.1)
				}
			],
			[2.08, "ease", {"forefoot.R": Vector3(-0.03, 0.065, 0.09)}],
			[2.17, "ease", {"forefoot.R": READY["forefoot.R"]}],
			[2.25, "ease", {"forefoot.L": Vector3(0.04, 0.062, 0.13)}],
			[2.36, "ease", READY],
			[2.6, "line", READY],
		],
	},
	# A pata direita; a esquerda fica no ar mais do que se espera (empinada alta, ref: Red Wolf).
	&"rake":
	{
		"seconds": 3.0,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.5,
				"out",
				{
					"jaw": Vector3(24, 0, 0),
					"tail_tip": Vector3(12, -26, 0),
					"hips": Vector3(-26, 16, 6),
					"chest": Vector3(-12, 20, 4),
					"neck": Vector3(10, -14, 0),
					"head": Vector3(-6, -6, 10),
					"hips_at": Vector3(-0.02, 0.02, -0.1),
					"tail": Vector3(20, -28, 0),
					"forefoot.R": Vector3(-0.24, 0.6, 0.08),
					"@forefoot.R": Vector3(-52, 0, 0),
				}
			],
			[
				0.66,
				"ease",
				{
					"jaw": Vector3(32, 0, 0),
					"hips": Vector3(-30, 18, 8),
					"chest": Vector3(-16, 26, 6),
					"hips_at": Vector3(-0.03, 0.04, -0.13),
					"forefoot.R": Vector3(-0.28, 0.66, 0.03)
				}
			],
			[
				0.8,
				"in",
				{
					"jaw": Vector3(6, 0, 0),
					"hips": Vector3(10, -18, -6),
					"chest": Vector3(14, -24, -8),
					"neck": Vector3(12, 4, 0),
					"head": Vector3(-4, 0, -14),
					"hips_at": Vector3(0.03, -0.12, 0.2),
					"forefoot.R": Vector3(0.16, 0.08, 0.46),
					"@forefoot.R": Vector3(28, 36, 0),
				}
			],
			[
				0.98,
				"out",
				{
					"hips": Vector3(8, -22, -4),
					"chest": Vector3(10, -32, -6),
					"tail": Vector3(18, 28, 0),
					"hips_at": Vector3(0.04, -0.14, 0.18),
					"forefoot.R": Vector3(0.15, 0, 0.28),
					"@forefoot.R": Vector3(0, 12, 0),
				}
			],
			[
				1.25,
				"ease",
				{
					"jaw": Vector3(28, 0, 0),
					"tail_tip": Vector3(16, 30, 0),
					"tail": Vector3(18, 24, 0),
					"hips": Vector3(-28, -16, -6),
					"chest": Vector3(-14, -22, -4),
					"neck": Vector3(10, 14, 0),
					"head": Vector3(-6, 6, -10),
					"hips_at": Vector3(0.02, 0.03, -0.02),
					"forefoot.L": Vector3(0.26, 0.62, 0.08),
					"@forefoot.L": Vector3(-52, 0, 0),
				}
			],
			[
				1.5,
				"ease",
				{
					"jaw": Vector3(34, 0, 0),
					"hips": Vector3(-32, -20, -8),
					"chest": Vector3(-18, -28, -6),
					"hips_at": Vector3(0.03, 0.05, -0.05),
					"forefoot.L": Vector3(0.3, 0.7, 0.02)
				}
			],
			[
				1.65,
				"in",
				{
					"jaw": Vector3.ZERO,
					"hips": Vector3(12, 20, 6),
					"chest": Vector3(16, 26, 8),
					"neck": Vector3(14, -4, 0),
					"head": Vector3(-4, 0, 14),
					"hips_at": Vector3(-0.03, -0.14, 0.25),
					"forefoot.L": Vector3(-0.14, 0.07, 0.5),
					"@forefoot.L": Vector3(28, -36, 0),
				}
			],
			[
				1.85,
				"out",
				{
					"hips": Vector3(10, 24, 4),
					"chest": Vector3(12, 34, 6),
					"tail": Vector3(18, -28, 0),
					"forefoot.L": Vector3(-0.12, 0, 0.32),
					"@forefoot.L": Vector3(0, -12, 0),
				}
			],
			[
				2.3,
				"ease",
				{
					"hips": Vector3(4, 4, 0),
					"chest": Vector3(8, 6, 0),
					"neck": Vector3(18, 0, 0),
					"head": Vector3(-4, 0, 0),
					"hips_at": Vector3(0, -0.11, 0.08)
				}
			],
			[2.42, "ease", {"forefoot.R": Vector3(0.04, 0.08, 0.13)}],
			[2.55, "ease", {"forefoot.R": READY["forefoot.R"], "@forefoot.R": Vector3.ZERO}],
			[2.68, "ease", {"forefoot.L": Vector3(-0.04, 0.07, 0.15)}],
			[2.8, "ease", READY],
			[3.0, "line", READY],
		],
	},
	# A cauda e a garupa varrem tudo em volta: baixo, enrolado em C forte (ref: Red Wolf 0:31).
	&"tail_whirl":
	{
		"seconds": 2.3,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.45,
				"out",
				{
					"spin": -42.0,
					"hips": Vector3(10, -12, -10),
					"chest": Vector3(10, -30, -8),
					"neck": Vector3(12, -32, 0),
					"tail": Vector3(26, -34, 0),
					"tail_tip": Vector3(16, -30, 0),
					"hips_at": Vector3(0, -0.17, -0.04),
				}
			],
			[
				0.68,
				"ease",
				{
					"spin": -56.0,
					"hips": Vector3(12, -16, -12),
					"chest": Vector3(12, -34, -10),
					"hips_at": Vector3(0, -0.21, -0.06)
				}
			],
			[
				0.85,
				"in",
				{
					"spin": 160.0,
					"hips": Vector3(6, 14, 14),
					"chest": Vector3(6, 32, 10),
					"neck": Vector3(8, 36, 0),
					"tail": Vector3(20, 38, 0),
					"tail_tip": Vector3(12, -14, 0),
					"tail_end": Vector3(10, -32, 0),
					"hips_at": Vector3(0, -0.08, 0),
				}
			],
			[
				1.05,
				"line",
				{
					"spin": 335.0,
					"hips": Vector3(4, 10, 10),
					"tail": Vector3(16, 42, 0),
					"tail_tip": Vector3(8, 36, 0),
					"tail_end": Vector3(14, 28, 0)
				}
			],
			[
				1.3,
				"out",
				{
					"spin": 360.0,
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(10, 0, 0),
					"neck": Vector3(14, 0, 0),
					"hips_at": Vector3(0, -0.16, 0),
				}
			],
			[1.6, "ease", {"tail": Vector3(4, 0, 0), "hips_at": Vector3(0, -0.12, 0)}],
			[2.3, "ease", READY],
		],
	},
	# Puxa o ar para o alto e solta rente ao chão.
	&"rime_breath":
	{
		"seconds": 2.8,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.5,
				"out",
				{
					"hips": Vector3(-8, 0, 0),
					"chest": Vector3(-14, 0, 0),
					"neck": Vector3(-38, 0, 0),
					"head": Vector3(-16, 0, 0),
					"hips_at": Vector3(0, -0.06, -0.1),
				}
			],
			[
				0.92,
				"ease",
				{
					"chest": Vector3(-20, 0, 0),
					"jaw": Vector3(18, 0, 0),
					"neck": Vector3(-34, 0, 0),
					"hips_at": Vector3(0, -0.05, -0.14)
				}
			],
			[
				1.05,
				"in",
				{
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(16, 0, 0),
					"jaw": Vector3(32, 0, 0),
					"neck": Vector3(22, 0, 0),
					"head": Vector3(-18, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.14),
					"forefoot.L": Vector3(0.07, 0, 0.12),
					"forefoot.R": Vector3(-0.07, 0, 0.12),
				}
			],
			# As patas seguram o recuo do sopro, a cauda ainda sobe.
			[
				1.24,
				"out",
				{
					"neck": Vector3(14, 0, 0),
					"head": Vector3(-11, 0, 0),
					"jaw": Vector3(39, 0, 0),
					"hips_at": Vector3(0, -0.17, 0.05),
					"tail": Vector3(24, 12, 0)
				}
			],
			[1.75, "line", {"neck": Vector3(21, 0, 0), "hips_at": Vector3(0, -0.14, 0.12)}],
			[
				2.04,
				"out",
				{
					"jaw": Vector3(9, 0, 0),
					"neck": Vector3(9, 0, 0),
					"head": Vector3(-7, 0, 0),
					"tail": Vector3(11, -8, 0)
				}
			],
			[2.8, "ease", READY],
		],
	},
}


static func clips() -> Dictionary:
	return STRIKES.merged(FrostmaneStates.CLIPS).merged(SmallClips.WOLF).merged(
		{&"pounce": POUNCE.leap([], 0.0, 0.85, 1.15), &"mist_hunt": POUNCE.mist_hunt()}
	)
