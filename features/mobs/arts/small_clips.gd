class_name SmallClips
extends RefCounted
## Golpes curtos em poses (PoseClips), dos bichos comuns e dos chefes da mesma família: botes de um
## acerto, recuos aos pulos e estocadas. Os outros golpes dos bichos vêm das poses do chefe
## (ArtBook). Tempos e poses do Claude.

const WOLF: Dictionary = {
	# Um bote rasteiro na canela: o corpo encolhe e estica inteiro.
	&"lunge_bite":
	{
		"seconds": 1.3,
		"keys":
		[
			[0.0, "ease", FrostmaneClips.READY],
			[0.2, "out", FrostmaneClips.CROUCH],
			# A cabeça sobe e recua antes do bote: é o aviso.
			[0.3, "ease", FrostmaneClips.FANGS],
			[
				0.44,
				"in",
				{
					"hips": Vector3(4, 0, 0),
					"chest": Vector3(8, 0, 0),
					"neck": Vector3(2, 0, 0),
					"jaw": Vector3.ZERO,
					"head": Vector3(-10, 0, 22),
					"tail": Vector3(26, 0, 0),
					"hips_at": Vector3(0, -0.08, 0.32),
					"forefoot.L": Vector3(0.04, 0.02, 0.36),
					"forefoot.R": Vector3(-0.04, 0.05, 0.3),
					"hindfoot.L": Vector3(0.02, 0.02, -0.22),
					"hindfoot.R": Vector3(-0.02, 0, -0.16),
				}
			],
			# Sacode o que mordeu.
			[0.58, "out", {"neck": Vector3(10, 26, 0), "head": Vector3(0, 12, 26)}],
			[0.72, "ease", {"neck": Vector3(10, -22, 0), "head": Vector3(0, -10, -24)}],
			[1.3, "ease", FrostmaneClips.READY],
		],
	},
	# Salta para trás, de frente para ele.
	&"back_hop":
	{
		"seconds": 0.8,
		"keys":
		[
			[0.0, "ease", FrostmaneClips.READY],
			[
				0.12,
				"out",
				{
					"hips": Vector3(-6, 0, 0),
					"neck": Vector3(-14, 0, 0),
					"hips_at": Vector3(0, -0.14, 0.06),
				}
			],
			[
				0.28,
				"ease",
				{
					"hips": Vector3(-18, 0, 0),
					"neck": Vector3(12, 0, 0),
					"hips_at": Vector3(0, 0.02, -0.1),
					"forefoot.L": Vector3(0.03, 0.22, 0.12),
					"forefoot.R": Vector3(-0.03, 0.16, 0.18),
					"hindfoot.L": Vector3(0.03, 0.06, 0.1),
					"hindfoot.R": Vector3(-0.03, 0.03, 0.14),
				}
			],
			[0.46, "in", FrostmaneClips.CROUCH],
			[0.8, "ease", FrostmaneClips.READY],
		],
	},
	# Ameaça: avança, estala os dentes no ar e segura.
	&"snap_feint":
	{
		"seconds": 1.0,
		"keys":
		[
			[0.0, "ease", FrostmaneClips.READY],
			[
				0.18,
				"out",
				{
					"jaw": Vector3(27, 0, 0),
					"neck": Vector3(-20, 14, 0),
					"hips_at": Vector3(0, -0.08, -0.08)
				}
			],
			[
				0.3,
				"in",
				{
					"jaw": Vector3.ZERO,
					"neck": Vector3(14, -8, 0),
					"head": Vector3(10, 0, -14),
					"hips_at": Vector3(0, -0.05, 0.12),
				}
			],
			[0.5, "ease", FrostmaneClips.CROUCH],
			[1.0, "ease", FrostmaneClips.READY],
		],
	},
}
const BOAR: Dictionary = {
	# Gancho curto da presa, para um lado e logo para o outro.
	&"quick_hook":
	{
		"seconds": 1.35,
		"keys":
		[
			[0.0, "ease", IronhideClips.READY],
			[
				0.24,
				"out",
				{
					"chest": Vector3(12, 10, 0),
					"neck": Vector3(20, 22, 0),
					"head": Vector3(12, 12, -10),
					"hips_at": Vector3(0, -0.07, -0.1),
				}
			],
			[
				0.38,
				"in",
				{
					"chest": Vector3(-6, -10, 0),
					"neck": Vector3(-18, -24, 0),
					"head": Vector3(-14, -12, 14),
					"hips_at": Vector3(0, 0.01, 0.14),
					"forefoot.L": Vector3(0.03, 0.05, 0.2),
				}
			],
			[
				0.58,
				"ease",
				{
					"chest": Vector3(12, -12, 0),
					"neck": Vector3(20, -26, 0),
					"head": Vector3(12, -12, 10),
					"hips_at": Vector3(0, -0.06, 0.02),
				}
			],
			[
				0.72,
				"in",
				{
					"chest": Vector3(-8, 10, 0),
					"neck": Vector3(-20, 26, 0),
					"head": Vector3(-14, 12, -14),
					"hips_at": Vector3(0, 0.02, 0.18),
					"forefoot.R": Vector3(-0.03, 0.06, 0.24),
				}
			],
			[1.35, "ease", IronhideClips.READY],
		],
	},
	# O coice em quem está atrás: a garupa sobe e as patas de trás batem.
	&"back_kick":
	{
		"seconds": 1.2,
		"keys":
		[
			[0.0, "ease", IronhideClips.READY],
			[
				0.24,
				"out",
				{
					"hips": Vector3(-8, 0, 0),
					"neck": Vector3(16, 14, 0),
					"hips_at": Vector3(0, -0.09, 0.02),
					"hindfoot.L": Vector3(0.03, 0.02, 0.12),
					"hindfoot.R": Vector3(-0.03, 0, 0.1),
				}
			],
			[
				0.4,
				"in",
				{
					"hips": Vector3(26, 0, 0),
					"chest": Vector3(12, 0, 0),
					"neck": Vector3(-20, 0, 0),
					"hips_at": Vector3(0, 0.1, 0.08),
					"hindfoot.L": Vector3(0.04, 0.42, -0.42),
					"hindfoot.R": Vector3(-0.04, 0.34, -0.46),
				}
			],
			[0.52, "out", {"hips": Vector3(28, 0, 0)}],
			[0.74, "in", IronhideClips.LOW],
			[1.2, "ease", IronhideClips.READY],
		],
	},
}
const GOBLIN: Dictionary = {
	# A estocada baixa, por baixo do escudo dele.
	&"low_poke":
	{
		"seconds": 1.3,
		"keys":
		[
			[0.0, "ease", KingClips.READY],
			[
				0.26,
				"out",
				{
					"hips": Vector3(10, -30, 0),
					"chest": Vector3(10, -34, 0),
					"hips_at": Vector3(-0.03, -0.12, -0.12),
					"hand": Vector3(-0.44, 0.56, -0.1),
					"blade": Vector3(0.05, 0.1, 1.0),
					"plane": KingClips.OVER,
					"left": Vector3(0.24, 0.74, 0.36),
				}
			],
			[
				0.42,
				"in",
				{
					"hips": Vector3(16, 14, 0),
					"chest": Vector3(16, 26, 0),
					"@head": Vector3(-4, 0, 0),
					"hips_at": Vector3(0, -0.14, 0.2),
					"hand": Vector3(-0.12, 0.6, 0.6),
					"blade": Vector3(0.04, 0.02, 1.0),
					"left": Vector3(0.42, 0.52, -0.04),
					"foot.R": Vector3(-0.03, 0, 0.3),
				}
			],
			[0.6, "out", {"chest": Vector3(18, 30, 0)}],
			[1.3, "ease", KingClips.READY],
		],
	},
	# Salta e desce a cimitarra com o corpo todo.
	&"hop_chop":
	{
		"seconds": 1.7,
		"keys":
		[
			[0.0, "ease", KingClips.READY],
			[
				0.3,
				"out",
				{
					"hips": Vector3(16, 0, 0),
					"chest": Vector3(14, -8, 0),
					"hips_at": Vector3(0, -0.2, -0.04),
					"hand": Vector3(-0.42, 0.7, -0.06),
					"blade": Vector3(-0.2, 0.6, -0.7),
					"plane": KingClips.OVER,
				}
			],
			[
				0.5,
				"ease",
				{
					"hips": Vector3(-14, 0, 0),
					"chest": Vector3(-26, 0, 0),
					"hips_at": Vector3(0, 0.02, 0),
					"hand": Vector3(-0.24, 1.18, -0.02),
					"blade": Vector3(0, 0.6, -0.8),
					"left": Vector3(0.44, 0.9, 0.1),
					"foot.L": Vector3(0.06, 0.12, -0.1),
					"foot.R": Vector3(-0.06, 0.18, 0.06),
				}
			],
			[
				0.72,
				"in",
				{
					"hips": Vector3(20, 0, 0),
					"chest": Vector3(34, 0, 0),
					"@head": Vector3(16, 0, 0),
					"hips_at": Vector3(0, -0.18, 0.14),
					"hand": Vector3(-0.12, 0.66, 0.42),
					"blade": Vector3(0.02, -0.3, 0.95),
					"left": Vector3(0.46, 0.56, -0.08),
					"foot.L": Vector3(0.05, 0, 0.24),
					"foot.R": Vector3(-0.05, 0, -0.1),
				}
			],
			[0.95, "out", {"chest": Vector3(28, 0, 0), "hips_at": Vector3(0, -0.2, 0.08)}],
			[1.7, "ease", KingClips.READY],
		],
	},
	# Corta de baixo para cima, saindo da estocada ou da pancada de escudo.
	&"rip_up":
	{
		"seconds": 1.3,
		"keys":
		[
			[0.0, "ease", KingClips.READY],
			[
				0.24,
				"out",
				{
					"hips": Vector3(12, -28, 0),
					"chest": Vector3(20, -40, -4),
					"hips_at": Vector3(-0.04, -0.13, -0.06),
					"hand": Vector3(-0.5, 0.44, 0.02),
					"blade": Vector3(-0.5, -0.6, -0.4),
					"plane": KingClips.OVER,
				}
			],
			[
				0.4,
				"in",
				{
					"hips": Vector3(-4, 18, 0),
					"chest": Vector3(-12, 30, 4),
					"@head": Vector3(-6, 0, 0),
					"hips_at": Vector3(0.02, 0.0, 0.14),
					"hand": Vector3(-0.1, 0.94, 0.44),
					"blade": Vector3(0.2, 0.7, 0.7),
					"left": Vector3(0.44, 0.6, 0.0),
					"foot.R": Vector3(-0.03, 0, 0.18),
				}
			],
			[0.55, "out", {"hand": Vector3(0.0, 1.14, 0.2), "blade": Vector3(0.4, 0.9, -0.2)}],
			[1.3, "ease", KingClips.READY],
		],
	},
	# Pula para trás, atrás do escudo.
	&"back_hop":
	{
		"seconds": 0.8,
		"keys":
		[
			[0.0, "ease", KingClips.READY],
			[0.12, "out", {"hips": Vector3(14, 0, 0), "hips_at": Vector3(0, -0.16, 0.04)}],
			[
				0.28,
				"ease",
				{
					"hips": Vector3(-6, 16, 0),
					"chest": Vector3(4, 20, 0),
					"hips_at": Vector3(0, 0.02, -0.06),
					"left": Vector3(0.12, 0.82, 0.44),
					"foot.L": Vector3(0.05, 0.14, 0.14),
					"foot.R": Vector3(-0.05, 0.08, 0.04),
				}
			],
			[
				0.46,
				"in",
				{
					"hips": Vector3(12, 14, 0),
					"hips_at": Vector3(0, -0.15, -0.04),
					"foot.L": Vector3(0.06, 0, 0.12),
					"foot.R": Vector3(-0.06, 0, -0.12),
				}
			],
			[0.8, "ease", KingClips.READY],
		],
	},
}
## O Capataz segura o cabo com as duas mãos.
const FOREMAN: Dictionary = {
	# O cabo no estômago: recolhe a picareta e empurra a ponta de baixo.
	&"haft_jab":
	{
		"seconds": 1.7,
		"keys":
		[
			[0.0, "ease", ForemanClips.READY],
			[
				0.34,
				"out",
				{
					"hips": Vector3(6, 14, 0),
					"chest": Vector3(2, 26, 0),
					"hips_at": Vector3(0.02, -0.08, -0.1),
					"hand": Vector3(-0.3, 0.74, 0.06),
					"blade": Vector3(-0.3, 0.86, -0.4),
				}
			],
			[
				0.5,
				"in",
				{
					"hips": Vector3(12, -8, 0),
					"chest": Vector3(14, -18, 0),
					"hips_at": Vector3(0, -0.09, 0.18),
					"hand": Vector3(-0.12, 0.74, 0.52),
					"blade": Vector3(-0.1, 0.72, -0.68),
					"foot.L": Vector3(0.03, 0, 0.26),
				}
			],
			[0.68, "out", {"chest": Vector3(18, -22, 0)}],
			[1.7, "ease", ForemanClips.READY],
		],
	},
	# A ponta sobe do chão, com o corpo todo atrás dela.
	&"pick_rip":
	{
		"seconds": 2.1,
		"keys":
		[
			[0.0, "ease", ForemanClips.READY],
			[
				0.42,
				"out",
				{
					"hips": Vector3(14, -26, 0),
					"chest": Vector3(26, -36, -4),
					"hips_at": Vector3(-0.04, -0.17, -0.06),
					"hand": Vector3(-0.42, 0.44, 0.04),
					"blade": Vector3(-0.35, -0.55, -0.75),
				}
			],
			[
				0.62,
				"in",
				{
					"hips": Vector3(-4, 14, 0),
					"chest": Vector3(-14, 24, 4),
					"@head": Vector3(-8, 0, 0),
					"hips_at": Vector3(0.02, 0.0, 0.16),
					"hand": Vector3(-0.08, 0.88, 0.46),
					"blade": Vector3(0.1, 0.5, 0.86),
					"foot.R": Vector3(-0.02, 0, 0.2),
				}
			],
			[
				0.82,
				"out",
				{
					"chest": Vector3(-24, 30, 4),
					"hand": Vector3(0.0, 1.12, 0.16),
					"blade": Vector3(0.25, 0.85, -0.45),
				}
			],
			[1.3, "ease", {"hips": Vector3(8, 0, 0), "chest": Vector3(12, 0, 0)}],
			[2.1, "ease", ForemanClips.READY],
		],
	},
}
const SLIME: Dictionary = {
	# Um braço só, esticado de repente.
	&"arm_jab":
	{
		"seconds": 1.4,
		"keys":
		[
			[0.0, "ease", MireClips.READY],
			[
				0.28,
				"out",
				{
					"hips": Vector3(0, -24, 0),
					"chest": Vector3(0, -34, 0),
					"hand.R": Vector3(-0.5, 0.7, -0.3),
					"hand.L": Vector3(0.3, 0.7, 0.3),
				}
			],
			[
				0.44,
				"in",
				{
					"hips": Vector3(8, 14, 0),
					"chest": Vector3(12, 24, 0),
					"hand.R": Vector3(-0.08, 0.62, 1.15),
					"hand.L": Vector3(0.5, 0.6, -0.1),
				}
			],
			[0.6, "out", {"hand.R": Vector3(0.05, 0.56, 1.0)}],
			[1.4, "ease", MireClips.READY],
		],
	},
	# Abre os braços e fecha as duas mãos no meio.
	&"clap":
	{
		"seconds": 1.6,
		"keys":
		[
			[0.0, "ease", MireClips.READY],
			[
				0.4,
				"out",
				{
					"chest": Vector3(-14, 0, 0),
					"hand.R": Vector3(-0.95, 0.8, 0.1),
					"hand.L": Vector3(0.95, 0.8, 0.1),
				}
			],
			[
				0.58,
				"in",
				{
					"chest": Vector3(20, 0, 0),
					"hips_at": Vector3(0, -0.06, 0.08),
					"hand.R": Vector3(-0.06, 0.66, 0.85),
					"hand.L": Vector3(0.06, 0.66, 0.85),
				}
			],
			[0.75, "out", {"chest": Vector3(24, 0, 0)}],
			[1.6, "ease", MireClips.READY],
		],
	},
}
