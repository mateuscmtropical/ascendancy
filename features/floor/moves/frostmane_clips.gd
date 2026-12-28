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
	# Duas mordidas, uma de cada lado, com um passo em cada.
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
					"jaw": Vector3(16, 0, 0),
					"tail": Vector3(4, -18, 0),
					"chest": Vector3(-8, 8, 0),
					"neck": Vector3(-20, 18, 0),
					"head": Vector3(-8, 8, 16),
					"hips_at": Vector3(0, -0.08, -0.13),
				}
			],
			[
				0.62,
				"ease",
				{
					"jaw": Vector3(33, 0, 0),
					"forefoot.R": Vector3(-0.04, 0.086, 0.05),
					"tail_tip": Vector3(9, 14, 0),
					"neck": Vector3(-26, 22, 0),
					"hips_at": Vector3(0, -0.1, -0.16)
				}
			],
			[
				0.75,
				"in",
				{
					"jaw": Vector3.ZERO,
					"chest": Vector3(9, -6, 0),
					"neck": Vector3(16, -10, 0),
					"head": Vector3(-1, -4, -20),
					"hips_at": Vector3(0, -0.07, 0.17),
					"forefoot.R": Vector3(-0.03, 0, 0.2),
				}
			],
			# O peito amortece o primeiro bote. A cauda ainda vem do lado oposto.
			[
				0.86,
				"out",
				{
					"hips_at": Vector3(0, -0.115, 0.18),
					"neck": Vector3(18, -22, 0),
					"head": Vector3(7, -8, -25),
					"tail": Vector3(19, 18, 0),
				}
			],
			[0.97, "ease", {"neck": Vector3(17, -26, 0), "head": Vector3(8, -9, -21)}],
			[
				1.2,
				"ease",
				{
					"jaw": Vector3(32, 0, 0),
					"forefoot.L": Vector3(0.04, 0.09, 0.08),
					"tail_tip": Vector3(13, -18, 0),
					"tail": Vector3(6, 14, 0),
					"chest": Vector3(-4, -10, 0),
					"neck": Vector3(-20, -24, 0),
					"head": Vector3(-6, -8, -16),
					"hips_at": Vector3(0, -0.09, -0.02),
				}
			],
			[
				1.35,
				"in",
				{
					"jaw": Vector3.ZERO,
					"chest": Vector3(10, 6, 0),
					"neck": Vector3(20, 12, 0),
					"head": Vector3(-3, 4, 20),
					"hips_at": Vector3(0, -0.09, 0.25),
					"forefoot.L": Vector3(0.03, 0, 0.24),
				}
			],
			[
				1.48,
				"out",
				{
					"neck": Vector3(16, 28, 0),
					"head": Vector3(3, 10, 22),
					"tail": Vector3(17, -19, 0),
					"hips_at": Vector3(0, -0.13, 0.24),
					"tail_end": Vector3(14, 16, 0)
				}
			],
			[
				2.0,
				"ease",
				{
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
	# A pata direita; a esquerda fica no ar mais do que se espera.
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
					"jaw": Vector3(16, 0, 0),
					"tail_tip": Vector3(8, -21, 0),
					"hips": Vector3(-15, 12, 0),
					"chest": Vector3(-4, 14, 0),
					"neck": Vector3(6, -8, 0),
					"hips_at": Vector3(0, -0.06, -0.08),
					"tail": Vector3(9, -22, 0),
					"forefoot.R": Vector3(-0.2, 0.52, 0.06),
					"@forefoot.R": Vector3(-46, 0, 0),
				}
			],
			[0.66, "ease", {"chest": Vector3(-6, 18, 0), "forefoot.R": Vector3(-0.24, 0.57, 0.02)}],
			[
				0.8,
				"in",
				{
					"hips": Vector3(4, -14, 0),
					"chest": Vector3(8, -16, 0),
					"neck": Vector3(10, 0, 0),
					"hips_at": Vector3(0, -0.07, 0.14),
					"forefoot.R": Vector3(0.12, 0.1, 0.42),
					"@forefoot.R": Vector3(24, 30, 0),
				}
			],
			[
				0.98,
				"out",
				{
					"chest": Vector3(6, -24, 0),
					"tail": Vector3(15, 21, 0),
					"forefoot.R": Vector3(0.12, 0, 0.26),
					"@forefoot.R": Vector3(0, 10, 0),
				}
			],
			[
				1.25,
				"ease",
				{
					"tail_tip": Vector3(12, 26, 0),
					"tail": Vector3(5, 12, 0),
					"hips": Vector3(-16, -12, 0),
					"chest": Vector3(-4, -14, 0),
					"neck": Vector3(6, 8, 0),
					"hips_at": Vector3(0, -0.06, 0.0),
					"forefoot.L": Vector3(0.22, 0.55, 0.08),
					"@forefoot.L": Vector3(-46, 0, 0),
				}
			],
			[1.5, "ease", {"chest": Vector3(-7, -20, 0), "forefoot.L": Vector3(0.27, 0.6, 0.03)}],
			[
				1.65,
				"in",
				{
					"jaw": Vector3.ZERO,
					"hips": Vector3(6, 14, 0),
					"chest": Vector3(10, 18, 0),
					"neck": Vector3(12, 0, 0),
					"hips_at": Vector3(0, -0.1, 0.2),
					"forefoot.L": Vector3(-0.1, 0.08, 0.46),
					"@forefoot.L": Vector3(24, -30, 0),
				}
			],
			[
				1.85,
				"out",
				{
					"chest": Vector3(10, 28, 0),
					"forefoot.L": Vector3(-0.08, 0, 0.3),
					"@forefoot.L": Vector3(0, -10, 0),
				}
			],
			[
				2.3,
				"ease",
				{
					"chest": Vector3(8, 6, 0),
					"neck": Vector3(18, 0, 0),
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
	# A cauda e a garupa varrem tudo em volta: não é lugar de ficar colado.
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
					"spin": -34.0,
					"chest": Vector3(6, -22, 0),
					"neck": Vector3(10, -26, 0),
					"tail": Vector3(23, -25, 0),
					"tail_tip": Vector3(12, -22, 0),
					"hips_at": Vector3(0, -0.13, 0),
				}
			],
			[0.68, "ease", {"spin": -46.0, "hips_at": Vector3(0, -0.16, 0)}],
			[
				0.85,
				"in",
				{
					"spin": 150.0,
					"chest": Vector3(4, 24, 0),
					"neck": Vector3(6, 26, 0),
					"tail": Vector3(34, 24, 0),
					"tail_tip": Vector3(14, -9, 0),
					"tail_end": Vector3(8, -26, 0),
					"hips_at": Vector3(0, -0.05, 0),
				}
			],
			[
				1.05,
				"line",
				{"spin": 330.0, "tail_tip": Vector3(5, 29, 0), "tail_end": Vector3(12, 22, 0)}
			],
			[1.3, "out", {"spin": 360.0, "chest": Vector3(8, 0, 0), "neck": Vector3(12, 0, 0)}],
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
			[1.75, "line", {"neck": Vector3(21, 0, 0), "hips_at": Vector3(0, -0.14, 0.12)}],
			[2.8, "ease", READY],
		],
	},
}


static func clips() -> Dictionary:
	return STRIKES.merged(FrostmaneStates.CLIPS).merged(SmallClips.WOLF).merged(
		{&"pounce": POUNCE.leap([], 0.0, 0.85, 1.15), &"mist_hunt": POUNCE.mist_hunt()}
	)
