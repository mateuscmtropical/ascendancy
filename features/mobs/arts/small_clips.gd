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
		(
			[
				[0.0, "ease", FrostmaneClips.READY],
				[0.2, "out", FrostmaneClips.CROUCH],
				# A cabeça sobe e recua antes do bote: é o aviso.
				[0.3, "ease", FrostmaneClips.FANGS],
				[0.37, "in", FrostmaneClips.LUNGE_REACH],
				[
					0.44,
					"in",
					{
						"hips": Vector3(6, 0, 0),
						"chest": Vector3(12, 0, 0),
						"neck": Vector3(4, 0, 0),
						"jaw": Vector3.ZERO,
						"head": Vector3(-10, 0, 26),
						"tail": Vector3(32, 0, 0),
						"hips_at": Vector3(0, -0.1, 0.36),
						"forefoot.L": Vector3(0.05, 0.02, 0.38),
						"forefoot.R": Vector3(-0.05, 0.05, 0.32),
						"hindfoot.L": Vector3(0.02, 0.09, -0.06),
						"hindfoot.R": Vector3(-0.02, 0.07, -0.05),
					}
				],
			]
			+ FrostmaneClips.LUNGE_RETURN
		),
	},
	# Salta para trás, de frente para ele (impulso firme nas patas da frente, ref: Red Wolf 0:58).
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
					"hips": Vector3(-10, 0, 0),
					"chest": Vector3(-4, 0, 0),
					"neck": Vector3(-18, 0, 0),
					"hips_at": Vector3(0, -0.17, 0.08),
				}
			],
			[
				0.28,
				"ease",
				{
					"hips": Vector3(-28, 0, 0),
					"chest": Vector3(-12, 0, 0),
					"neck": Vector3(18, 0, 0),
					"tail": Vector3(26, 0, 0),
					"hips_at": Vector3(0, 0.05, -0.14),
					"forefoot.L": Vector3(0.04, 0.3, 0.14),
					"forefoot.R": Vector3(-0.04, 0.24, 0.2),
					"hindfoot.L": Vector3(0.03, 0.08, 0.14),
					"hindfoot.R": Vector3(-0.03, 0.05, 0.18),
				}
			],
			[0.46, "in", FrostmaneClips.CROUCH],
			[0.8, "ease", FrostmaneClips.READY],
		],
	},
	# Ameaça: abaixa os ombros em espreita, estala os dentes no ar com passo curto e segura
	# (ref: wolf-movement-example.mp4 + Red Wolf).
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
					"hips": Vector3(-8, 0, 0),
					"chest": Vector3(12, 6, 0),
					"jaw": Vector3(32, 0, 0),
					"neck": Vector3(-24, 16, 0),
					"head": Vector3(-6, 8, -8),
					"tail": Vector3(22, 0, 0),
					"hips_at": Vector3(0, -0.11, -0.09),
				}
			],
			[
				0.3,
				"in",
				{
					"hips": Vector3(4, 0, 0),
					"chest": Vector3(10, -8, 0),
					"jaw": Vector3.ZERO,
					"neck": Vector3(18, -10, 0),
					"head": Vector3(12, 0, -18),
					"tail": Vector3(28, 0, 0),
					"hips_at": Vector3(0, -0.06, 0.15),
					"forefoot.L": Vector3(0.04, 0.02, 0.14),
				}
			],
			[0.5, "ease", FrostmaneClips.CROUCH],
			[1.0, "ease", FrostmaneClips.READY],
		],
	},
}
const BOAR: Dictionary = {
	# Gancho curto da presa, para um lado e logo para o outro (ref: Zhu Bajie javali fase 2).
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
					"hips": Vector3(4, 10, 4),
					"chest": Vector3(16, 16, 6),
					"neck": Vector3(24, 28, 0),
					"head": Vector3(16, 16, -14),
					"hips_at": Vector3(0.03, -0.09, -0.13),
				}
			],
			[
				0.38,
				"in",
				{
					"hips": Vector3(-8, -14, -6),
					"chest": Vector3(-10, -14, -8),
					"neck": Vector3(-20, 8, 0),
					"head": Vector3(-18, 6, 18),
					"hips_at": Vector3(-0.02, 0.03, 0.18),
					"forefoot.L": Vector3(0.05, 0.09, 0.24),
				}
			],
			[0.46, "out", {"neck": Vector3(-22, -32, 0), "head": Vector3(-20, -18, 18)}],
			[
				0.58,
				"ease",
				{
					"hips": Vector3(4, -10, -4),
					"chest": Vector3(16, -18, -6),
					"neck": Vector3(24, -32, 0),
					"head": Vector3(16, -16, 14),
					"hips_at": Vector3(-0.03, -0.08, 0.0),
				}
			],
			[
				0.72,
				"in",
				{
					"hips": Vector3(-10, 14, 6),
					"chest": Vector3(-14, 18, 8),
					"neck": Vector3(-24, -8, 0),
					"head": Vector3(-20, 4, -18),
					"hips_at": Vector3(0.02, 0.04, 0.22),
					"forefoot.R": Vector3(-0.05, 0.1, 0.28),
				}
			],
			[0.82, "out", {"neck": Vector3(-26, 34, 0), "head": Vector3(-22, 20, -18)}],
			[1.02, "ease", {"hips_at": Vector3(0.03, -0.04, 0.06), "neck": Vector3(6, 12, 0)}],
			[1.35, "ease", IronhideClips.READY],
		],
	},
	# O coice em quem está atrás: mergulha os ombros baixos apoiando o peso na dianteira e
	# dispara os cascos de trás (ref: boar-movement-example.mp4 ROG Boar).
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
					"hips": Vector3(-16, 0, 0),
					"chest": Vector3(14, 0, 0),
					"neck": Vector3(28, 18, 0),
					"head": Vector3(14, 8, 0),
					"hips_at": Vector3(0, -0.14, 0.06),
					"hindfoot.L": Vector3(0.05, 0.02, 0.16),
					"hindfoot.R": Vector3(-0.05, 0, 0.14),
				}
			],
			[
				0.4,
				"in",
				{
					"hips": Vector3(32, 0, 0),
					"chest": Vector3(16, 0, 0),
					"neck": Vector3(-30, 0, 0),
					"head": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.16, 0.12),
					"hindfoot.L": Vector3(0.06, 0.54, -0.52),
					"hindfoot.R": Vector3(-0.06, 0.46, -0.56),
				}
			],
			[0.52, "out", {"hips": Vector3(34, 0, 0)}],
			[0.74, "in", IronhideClips.LOW],
			[1.2, "ease", IronhideClips.READY],
		],
	},
}
const GOBLIN: Dictionary = {
	# Estocada baixa feral, corcunda rente ao chão (ref: goblin-movement-example Synty
	# Shuffling/Sprinting: quadril baixo, tronco bem inclinado e torção nervosa de ombro).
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
					"hips": Vector3(16, -38, -4),
					"chest": Vector3(18, -44, -6),
					"@head": Vector3(-8, 12, 0),
					"hips_at": Vector3(-0.04, -0.15, -0.15),
					"hand": Vector3(-0.46, 0.58, -0.13),
					"blade": Vector3(0.05, 0.16, 1.0),
					"plane": KingClips.OVER,
					"left": Vector3(0.28, 0.72, 0.4),
					"foot.L": Vector3(0.07, 0, 0.14),
					"foot.R": Vector3(-0.06, 0, -0.14),
				}
			],
			[
				0.42,
				"in",
				{
					"hips": Vector3(16, 18, 2),
					"chest": Vector3(18, 32, 0),
					"@head": Vector3(-8, -6, 0),
					"hips_at": Vector3(0.01, -0.14, 0.22),
					"hand": Vector3(-0.1, 0.64, 0.58),
					"blade": Vector3(-0.08, 0.54, 0.85),
					"left": Vector3(0.46, 0.54, -0.12),
					"foot.L": Vector3(0.06, 0, -0.12),
					"foot.R": Vector3(-0.04, 0, 0.32),
				}
			],
			[0.6, "out", {"chest": Vector3(20, 34, 0), "hips_at": Vector3(0.01, -0.15, 0.2)}],
			[1.3, "ease", KingClips.READY],
		],
	},
	# Salto predatório com joelhos encolhidos no ar e queda funda (ref: Synty Jumping/Falling).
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
					"hips": Vector3(22, -6, 0),
					"chest": Vector3(22, -14, -4),
					"@head": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, -0.24, -0.06),
					"hand": Vector3(-0.46, 0.66, -0.1),
					"blade": Vector3(-0.24, 0.62, -0.72),
					"plane": KingClips.OVER,
					"left": Vector3(0.36, 0.62, 0.28),
				}
			],
			[
				0.5,
				"ease",
				{
					"hips": Vector3(-16, -8, 0),
					"chest": Vector3(-32, -10, -4),
					"@head": Vector3(12, 0, 0),
					"hips_at": Vector3(0, 0.05, 0.02),
					"hand": Vector3(-0.24, 1.24, -0.04),
					"blade": Vector3(0.0, 0.56, -0.82),
					"left": Vector3(0.5, 0.94, 0.14),
					"foot.L": Vector3(0.08, 0.24, -0.12),
					"foot.R": Vector3(-0.08, 0.3, 0.1),
				}
			],
			[
				0.72,
				"in",
				{
					"hips": Vector3(26, 8, 4),
					"chest": Vector3(42, 12, 4),
					"@head": Vector3(18, 0, 0),
					"hips_at": Vector3(0, -0.24, 0.18),
					"hand": Vector3(-0.12, 0.62, 0.46),
					"blade": Vector3(0.04, -0.26, 0.96),
					"left": Vector3(0.52, 0.54, -0.16),
					"foot.L": Vector3(0.07, 0, 0.28),
					"foot.R": Vector3(-0.07, 0, -0.14),
				}
			],
			[0.95, "out", {"chest": Vector3(34, 8, 2), "hips_at": Vector3(0, -0.26, 0.1)}],
			[1.7, "ease", KingClips.READY],
		],
	},
	# Gancho rasgante de baixo para cima saindo da espreita baixa (ref: Synty Shuffling).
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
					"hips": Vector3(18, -36, -6),
					"chest": Vector3(28, -48, -8),
					"@head": Vector3(-12, 12, 0),
					"hips_at": Vector3(-0.05, -0.2, -0.08),
					"hand": Vector3(-0.52, 0.44, 0.04),
					"blade": Vector3(-0.48, -0.58, -0.44),
					"plane": KingClips.OVER,
					"left": Vector3(0.26, 0.58, 0.34),
				}
			],
			[
				0.4,
				"in",
				{
					"hips": Vector3(-8, 24, 4),
					"chest": Vector3(-18, 38, 6),
					"@head": Vector3(-8, -8, 0),
					"hips_at": Vector3(0.03, 0.03, 0.18),
					"hand": Vector3(-0.24, 0.9, 0.5),
					"blade": Vector3(0.22, 0.72, 0.66),
					"left": Vector3(0.5, 0.62, -0.12),
					"foot.R": Vector3(-0.04, 0, 0.24),
				}
			],
			[
				0.55,
				"out",
				{
					"chest": Vector3(-22, 42, 6),
					"hand": Vector3(-0.34, 1.1, 0.34),
					"blade": Vector3(-0.32, 0.92, 0.2),
				}
			],
			[1.3, "ease", KingClips.READY],
		],
	},
	# Pulo ágil para trás com joelhos altos e aterrissagem agachada (ref: Synty Jumping/Strafing).
	&"back_hop":
	{
		"seconds": 0.8,
		"keys":
		[
			[0.0, "ease", KingClips.READY],
			[
				0.12,
				"out",
				{
					"hips": Vector3(20, 0, 0),
					"chest": Vector3(16, 0, 0),
					"hips_at": Vector3(0, -0.2, 0.06),
				}
			],
			[
				0.28,
				"ease",
				{
					"hips": Vector3(-10, 20, 0),
					"chest": Vector3(8, 24, 4),
					"hips_at": Vector3(0, 0.05, -0.08),
					"left": Vector3(0.14, 0.84, 0.46),
					"foot.L": Vector3(0.08, 0.24, 0.18),
					"foot.R": Vector3(-0.08, 0.18, 0.08),
				}
			],
			[
				0.46,
				"in",
				{
					"hips": Vector3(18, 16, 0),
					"chest": Vector3(18, 14, 0),
					"hips_at": Vector3(0, -0.2, -0.04),
					"foot.L": Vector3(0.08, 0, 0.16),
					"foot.R": Vector3(-0.08, 0, -0.14),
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
					"hand": Vector3(-0.28, 0.85, 0.48),
					"blade": Vector3(0.1, 0.5, 0.86),
					"foot.R": Vector3(-0.02, 0, 0.2),
				}
			],
			[
				0.82,
				"out",
				{
					"chest": Vector3(-24, 30, 4),
					"hand": Vector3(-0.36, 1.05, 0.36),
					"blade": Vector3(-0.32, 0.9, 0.24),
				}
			],
			[1.3, "ease", {"hips": Vector3(8, 0, 0), "chest": Vector3(12, 0, 0)}],
			[2.1, "ease", ForemanClips.READY],
		],
	},
}
