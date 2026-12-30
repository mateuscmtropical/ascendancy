class_name KingChain
extends RefCounted
## O que o rei goblin faz quando o cercam e quando a âncora entra na luta (PoseClips): a volta
## inteira do cutelo e os três puxões da corrente. Poses do Claude.

const READY: Dictionary = KingClips.READY
const FLAT: Vector3 = PoseClips.UPRIGHT
const OVER: Vector3 = PoseClips.ACROSS

const CLIPS: Dictionary[StringName, Dictionary] = {
	&"back_sweep":
	{
		"seconds": 2.4,
		"keys":
		[
			[0.0, "ease", READY],
			# Olha por cima do ombro e arma a volta inteira (ref: Godfrey giro amplo).
			[
				0.42,
				"out",
				{
					"spin": -36.0,
					"hips": Vector3(10, -18, 0),
					"chest": Vector3(12, -48, -8),
					"@head": Vector3(4, 22, 0),
					"hips_at": Vector3(-0.04, -0.13, -0.08),
					"hand": Vector3(-0.6, 0.66, -0.18),
					"blade": Vector3(-0.7, 0.05, -0.7),
					"plane": FLAT,
					"left": Vector3(0.24, 0.74, 0.36),
					"foot.R": Vector3(-0.07, 0, -0.16)
				}
			],
			[
				0.66,
				"ease",
				{
					"spin": -52.0,
					"hips_at": Vector3(-0.05, -0.17, -0.09),
					"chest": Vector3(14, -58, -8)
				}
			],
			[
				0.8,
				"line",
				{
					"spin": 106.0,
					"chest": Vector3(10, 20, 6),
					"@head": Vector3(4, -12, 0),
					"hips_at": Vector3(0, -0.1, 0.06),
					"hand": Vector3(-0.66, 0.62, 0.24),
					"blade": Vector3(-0.96, -0.06, 0.26),
					"left": Vector3(0.54, 0.76, 0),
					"foot.L": Vector3(0.1, 0.03, 0.14),
					"foot.R": Vector3(-0.1, 0, -0.12)
				}
			],
			[0.96, "line", {"spin": 300.0}],
			[
				1.16,
				"out",
				{
					"spin": 360.0,
					"chest": Vector3(16, 34, 8),
					"hand": Vector3(-0.24, 0.56, 0.4),
					"blade": Vector3(0.3, -0.3, 0.9),
					"hips_at": Vector3(0.03, -0.13, 0.06)
				}
			],
			# A volta o deixou tonto.
			[
				1.6,
				"ease",
				{
					"hips": Vector3(12, 4, 6),
					"chest": Vector3(24, 6, 8),
					"@head": Vector3(20, -8, 8),
					"hips_at": Vector3(0.05, -0.13, 0),
					"hand": Vector3(-0.38, 0.5, 0.28),
					"blade": Vector3(-0.65, 0.25, 0.6),
					"plane": OVER
				}
			],
			[2.4, "ease", READY],
		],
	},
	&"chain_haul":
	{
		"seconds": 5.45,
		"keys":
		[
			[0.0, "ease", READY],
			# Finca o cutelo no chão e mete a mão no elo.
			[
				0.3,
				"out",
				{
					"hips": Vector3(-4, 0, 0),
					"chest": Vector3(-14, -10, 0),
					"@head": Vector3(-10, 0, 0),
					"hand": Vector3(-0.4, 1, 0.12),
					"blade": Vector3(-0.58, -0.74, 0.34),
					"left": Vector3(0.34, 0.8, 0.3)
				}
			],
			[
				0.5,
				"in",
				{
					"hips": Vector3(12, 0, 0),
					"chest": Vector3(24, -6, 0),
					"@head": Vector3(6, 0, 0),
					"hips_at": Vector3(0, -0.14, 0.04),
					"hand": Vector3(-0.42, 0.62, 0.26),
					"blade": Vector3(-0.67, -0.62, 0.42),
					"foot.R": Vector3(-0.09, 0, -0.18)
				}
			],
			[
				0.8,
				"ease",
				{
					"hips": Vector3(16, 0, 0),
					"chest": Vector3(38, 10, 0),
					"@head": Vector3(-4, 0, 0),
					"hips_at": Vector3(0, -0.2, 0.08),
					"left": Vector3(0.2, 0.3, 0.5),
					"foot.L": Vector3(0.07, 0, 0.2)
				}
			],
			[1.55, "ease", {"chest": Vector3(34, 6, 0), "hips_at": Vector3(0, -0.22, 0.05)}],
			# Um puxão por faixa: o elo salta do chão quando o braço chega atrás.
			[
				1.75,
				"in",
				{
					"hips": Vector3(-10, 0, 0),
					"chest": Vector3(-26, 24, 0),
					"@head": Vector3(-16, -10, 0),
					"hips_at": Vector3(0, -0.07, -0.17),
					"left": Vector3(0.42, 0.92, -0.16),
					"foot.L": Vector3(0.07, 0, 0.22)
				}
			],
			[
				2.1,
				"ease",
				{
					"hips": Vector3(16, 0, 0),
					"chest": Vector3(38, 10, 0),
					"@head": Vector3(-4, 0, 0),
					"hips_at": Vector3(0, -0.2, 0.08),
					"left": Vector3(0.2, 0.3, 0.5),
					"foot.L": Vector3(0.07, 0, 0.2)
				}
			],
			[2.24, "ease", {"hips_at": Vector3(0, -0.22, 0.06)}],
			[
				2.4,
				"in",
				{
					"hips": Vector3(-10, 0, 0),
					"chest": Vector3(-26, 24, 0),
					"@head": Vector3(-16, -10, 0),
					"hips_at": Vector3(0, -0.07, -0.17),
					"left": Vector3(0.42, 0.92, -0.16),
					"foot.L": Vector3(0.07, 0, 0.22)
				}
			],
			[
				2.72,
				"ease",
				{
					"hips": Vector3(16, 0, 0),
					"chest": Vector3(38, 10, 0),
					"@head": Vector3(-4, 0, 0),
					"hips_at": Vector3(0, -0.2, 0.08),
					"left": Vector3(0.2, 0.3, 0.5),
					"foot.L": Vector3(0.07, 0, 0.2)
				}
			],
			[2.86, "ease", {"hips_at": Vector3(0, -0.24, 0.05), "chest": Vector3(42, 12, 0)}],
			[
				3.05,
				"in",
				{
					"hips": Vector3(-10, 0, 0),
					"chest": Vector3(-34, 34, 0),
					"@head": Vector3(-16, -10, 0),
					"hips_at": Vector3(0, -0.03, -0.24),
					"left": Vector3(0.5, 1.02, -0.24),
					"foot.L": Vector3(0.07, 0, 0.22)
				}
			],
			# O último o deixa sentado no próprio peso, sem fôlego.
			[
				3.4,
				"out",
				{
					"hips": Vector3(-14, 6, 0),
					"chest": Vector3(-22, 20, 8),
					"@head": Vector3(-24, 10, 10),
					"hips_at": Vector3(0.03, -0.1, -0.28),
					"left": Vector3(0.54, 0.7, -0.1),
					"foot.R": Vector3(-0.09, 0, -0.3)
				}
			],
			[
				3.85,
				"in",
				{
					"hips": Vector3(10, 0, 0),
					"chest": Vector3(32, 0, 0),
					"@head": Vector3(30, 0, -10),
					"hips_at": Vector3(0, -0.26, -0.04),
					"left": Vector3(0.34, 0.42, 0.4),
					"foot.R": Vector3(-0.07, 0, -0.16)
				}
			],
			[4.5, "ease", {"chest": Vector3(26, 6, 0), "@head": Vector3(24, 8, 8)}],
			[5.45, "ease", READY],
		],
	},
}
