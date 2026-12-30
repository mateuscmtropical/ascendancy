class_name StaffClips
extends RefCounted
## As magias da armadura do cajado em poses (HeroPose): o corpo inteiro gira e arremessa o orbe com
## a cabeça do cajado, ou com a palma. "blade" (a cabeça do cajado) é contada do peito, que vira
## junto com o quadril. Tempos e poses do Claude.

const GUARD: Dictionary = {}

const CLIPS: Dictionary = {
	# O cajado vai atrás da cabeça, o corpo abre, e o orbe sai arremessado por cima.
	&"orb_throw":
	{
		"seconds": 1.25,
		"keys":
		[
			[0.0, "ease", GUARD],
			[
				0.24,
				"out",
				{
					"hips": Vector3(-6, -34, 0),
					"chest": Vector3(-12, -36, 6),
					"@head": Vector3(0, 0, 0),
					"hips_at": Vector3(-0.02, -0.08, -0.15),
					"hand": Vector3(-0.44, 1.44, -0.12),
					"blade": Vector3(-0.1, 0.72, -0.68),
					"top": Vector3(1.0, 0.0, 0.0),
					"free": 1.0,
					"left": Vector3(0.56, 1.42, 0.2),
					"foot_l": Vector3(0.0, 0.08, 0.12),
				}
			],
			[
				0.38,
				"line",
				{
					"hips": Vector3(-10, -38, 0),
					"hips_at": Vector3(-0.03, -0.16, -0.25),
					"chest": Vector3(-24, -52, 10),
					"hand": Vector3(-0.48, 1.56, -0.22),
				}
			],
			[
				0.5,
				"in",
				{
					"hips": Vector3(16, 18, 0),
					"chest": Vector3(26, 30, 0),
					"@head": Vector3(8, 0, 0),
					"hips_at": Vector3(0, -0.16, 0.22),
					"hand": Vector3(-0.36, 1.36, 0.38),
					"blade": Vector3(-0.5, 0.5, 0.7),
					"left": Vector3(0.48, 1.12, -0.26),
					"foot_l": Vector3(0.0, 0.0, 0.36),
				}
			],
			[
				0.6,
				"out",
				{
					"chest": Vector3(30, 44, 0),
					"hand": Vector3(-0.16, 1.06, 0.42),
					"blade": Vector3(-0.42, -0.5, 0.75),
					"hips_at": Vector3(0, -0.17, 0.2),
				}
			],
			[0.8, "ease", {"chest": Vector3(22, 34, 0)}],
			[1.25, "ease", "guard"],
		],
	},
	# De volta, de baixo para cima: a segunda sai do fim da primeira.
	&"orb_backhand":
	{
		"seconds": 0.98,
		"keys":
		[
			[0.0, "ease", GUARD],
			[
				0.14,
				"out",
				{
					"hips": Vector3(10, 28, 0),
					"chest": Vector3(20, 38, 0),
					"@head": Vector3(6, 0, 0),
					"hips_at": Vector3(0, -0.18, 0.04),
					"hand": Vector3(0.02, 1.06, 0.38),
					"blade": Vector3(0.72, -0.4, 0.3),
					"top": Vector3(0.0, 1.0, 0.0),
					"free": 1.0,
					"left": Vector3(0.4, 1.16, 0.2),
					"foot_r": Vector3(0.0, 0.06, 0.2),
				}
			],
			[
				0.34,
				"in",
				{
					"hips": Vector3(-2, -18, 0),
					"chest": Vector3(-6, -24, 0),
					"hips_at": Vector3(0, -0.06, 0.1),
					"hand": Vector3(-0.3, 1.36, 0.4),
					"blade": Vector3(0.5, 0.45, 0.72),
					"left": Vector3(0.5, 1.16, -0.1),
					"foot_r": Vector3(0.0, 0.0, 0.3),
				}
			],
			[
				0.43,
				"out",
				{
					"hips": Vector3(-8, -26, 0),
					"chest": Vector3(-16, -46, 0),
					"hand": Vector3(-0.52, 1.56, 0.1),
					"blade": Vector3(-0.35, 0.86, -0.1),
				}
			],
			[0.6, "ease", {"chest": Vector3(-10, -36, 0)}],
			[0.98, "ease", "guard"],
		],
	},
	# O cajado fica para trás, e o orbe sai da palma esquerda.
	&"orb_palm":
	{
		"seconds": 0.95,
		"keys":
		[
			[0.0, "ease", GUARD],
			[
				0.14,
				"out",
				{
					"hips": Vector3(6, 24, 0),
					"chest": Vector3(12, 34, 0),
					"@head": Vector3(4, 0, 0),
					"hips_at": Vector3(0, -0.14, -0.08),
					"free": 1.0,
					"left": Vector3(0.3, 1.1, 0.06),
					"foot_l": Vector3(0.0, 0.08, 0.1),
				}
			],
			[
				0.34,
				"in",
				{
					"hips": Vector3(8, -22, 0),
					"chest": Vector3(12, -36, 0),
					"hips_at": Vector3(0, -0.13, 0.18),
					"left": Vector3(0.56, 1.42, 0.32),
					"hand": Vector3(-0.42, 1.1, -0.1),
					"foot_l": Vector3(0.0, 0.0, 0.32),
				}
			],
			[0.42, "out", {"chest": Vector3(2, -44, 0), "left": Vector3(0.5, 1.56, 0.22)}],
			[0.95, "ease", "guard"],
		],
	},
	# Junta o cajado com as duas mãos, sobe do chão com ele no alto e desce varrendo: três orbes.
	&"orb_fan":
	{
		"seconds": 1.9,
		"keys":
		[
			[0.0, "ease", GUARD],
			[
				0.28,
				"out",
				{
					"hips": Vector3(14, 0, 0),
					"chest": Vector3(24, 0, 0),
					"@head": Vector3(10, 0, 0),
					"hips_at": Vector3(0, -0.26, -0.02),
					"root_at": Vector3.ZERO,
					"hand": Vector3(-0.2, 1.06, 0.4),
					"blade": Vector3(0.98, 0.1, 0.1),
					"top": Vector3.UP,
					"free": 0.0,
					"on_shaft": 0.42,
					"foot_l": Vector3.ZERO,
					"foot_r": Vector3.ZERO,
				}
			],
			[
				0.62,
				"out",
				{
					"hips": Vector3(-14, 0, 0),
					"chest": Vector3(-24, 0, 0),
					"@head": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.02, -0.08),
					"root_at": Vector3(0, 0.42, 0),
					"hand": Vector3(-0.22, 1.82, 0.16),
					"blade": Vector3(0.98, 0.18, 0.0),
					"foot_l": Vector3(-0.08, 0.04, -0.12),
					"foot_r": Vector3(0.06, 0.1, 0.14),
				}
			],
			[0.74, "ease", {"root_at": Vector3(0, 0.46, 0), "chest": Vector3(-26, -12, 0)}],
			[
				0.85,
				"in",
				{
					"hips": Vector3(18, 6, 0),
					"chest": Vector3(28, 14, 0),
					"@head": Vector3(8, 0, 0),
					"hips_at": Vector3(0, -0.24, 0.14),
					"root_at": Vector3.ZERO,
					"hand": Vector3(-0.3, 1.24, 0.42),
					"blade": Vector3(0.1, 0.1, 0.98),
					"free": 1.0,
					"left": Vector3(0.52, 1.2, 0.1),
					"foot_l": Vector3(0.0, 0.0, 0.24),
					"foot_r": Vector3(0.0, 0.0, 0.0),
				}
			],
			[
				0.97,
				"out",
				{
					"chest": Vector3(32, 40, 0),
					"hand": Vector3(-0.3, 1.1, 0.4),
					"blade": Vector3(-0.75, -0.3, 0.6),
				}
			],
			[1.25, "ease", {"chest": Vector3(22, 28, 0)}],
			[1.9, "ease", "guard"],
		],
	},
	# A cura: o cajado à frente com as duas mãos, a cabeça baixa, e ele sobe quando a luz sobe.
	&"mend":
	{
		"seconds": 1.7,
		"keys":
		[
			[0.0, "ease", GUARD],
			[
				0.35,
				"out",
				{
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(16, 0, 0),
					"@head": Vector3(28, 0, 0),
					"hips_at": Vector3(0, -0.2, 0.0),
					"hand": Vector3(-0.04, 1.16, 0.42),
					"blade": Vector3(0.0, 1.0, -0.25),
					"top": Vector3(1.0, 0.0, 0.0),
					"free": 0.0,
					"on_shaft": -0.2,
				}
			],
			[
				1.15,
				"ease",
				{
					"hips": Vector3(-4, 0, 0),
					"chest": Vector3(-12, 0, 0),
					"@head": Vector3(-14, 0, 0),
					"hips_at": Vector3(0, -0.02, -0.03),
					"hand": Vector3(-0.04, 1.5, 0.4),
					"blade": Vector3(0.0, 1.0, 0.1),
				}
			],
			[1.35, "ease", {}],
			[1.7, "ease", "guard"],
		],
	},
}
