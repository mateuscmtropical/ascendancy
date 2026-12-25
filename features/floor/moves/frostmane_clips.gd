class_name FrostmaneClips
extends RefCounted
## Os golpes da Frostmane (mini_north) em poses (PoseClips), com os tempos do BossCatalog. Loba
## grande: o corpo avisa antes da boca. Cabeça de lado, mordida; pata no ar, patada; anca no chão,
## salto; garupa torcida, giro; focinho para o teto, geada. Tempos e poses do Claude.

const RIG: Dictionary = PoseClips.WOLF
## A juba e o peito de quem manda na alcateia.
const BULK: Dictionary[String, float] = {"chest": 1.12, "neck": 1.1, "tail": 1.15}

const READY: Dictionary = {
	"hips": Vector3(2, 0, 0),
	"chest": Vector3(4, 0, 0),
	"neck": Vector3(4, 0, 0),
	"head": Vector3(-4, 0, 0),
	"tail": Vector3(-14, 0, 0),
	"hips_at": Vector3(0, -0.03, 0),
	"forefoot.L": Vector3(0.02, 0, 0.03),
	"forefoot.R": Vector3(-0.02, 0, 0.0),
	"hindfoot.L": Vector3(0.02, 0, 0),
	"hindfoot.R": Vector3(-0.02, 0, 0),
}
## Depois de cair de um salto: o peso todo na frente, e ela sacode a cabeça.
const LANDED: Array = [
	[
		0.0,
		"in",
		{
			"hips": Vector3(17, 0, 0),
			"chest": Vector3(8, 0, 0),
			"neck": Vector3(10, 0, 0),
			"hips_at": Vector3(0, -0.12, 0.05),
			"forefoot.L": Vector3(0.06, 0, 0.18),
			"forefoot.R": Vector3(-0.06, 0, 0.12),
			"hindfoot.L": Vector3(0.03, 0.05, 0.08),
			"hindfoot.R": Vector3(-0.03, 0.02, 0.14),
		}
	],
	[
		0.2,
		"out",
		{
			"hips": Vector3(9, 0, 0),
			"neck": Vector3(26, 0, 0),
			"hips_at": Vector3(0, -0.21, 0.03),
			"hindfoot.L": Vector3(0.03, 0, 0.08),
			"hindfoot.R": Vector3(-0.03, 0, 0.12),
		}
	],
	[0.6, "ease", {"neck": Vector3(30, 14, 12), "head": Vector3(8, 8, 14)}],
	[0.85, "ease", {"neck": Vector3(28, -14, -12), "head": Vector3(8, -8, -14)}],
	[
		1.1,
		"ease",
		{"neck": Vector3(26, 6, 6), "head": Vector3(6, 0, 6), "hips_at": Vector3(0, -0.14, 0)}
	],
	[1.75, "ease", READY],
]
const CROUCH: Dictionary = {
	"hips": Vector3(7, 0, 0),
	"chest": Vector3(6, 0, 0),
	"neck": Vector3(-6, 0, 0),
	"head": Vector3(-8, 0, 0),
	"tail": Vector3(18, 0, 0),
	"hips_at": Vector3(0, -0.2, -0.15),
	"forefoot.L": Vector3(0.05, 0, 0.05),
	"forefoot.R": Vector3(-0.05, 0, 0.05),
	"hindfoot.L": Vector3(0.05, 0, -0.03),
	"hindfoot.R": Vector3(-0.05, 0, -0.03),
}
const LAUNCHED: Dictionary = {
	"hips": Vector3(-24, 0, 0),
	"chest": Vector3(-6, 0, 0),
	"neck": Vector3(10, 0, 0),
	"head": Vector3(4, 0, 0),
	"tail": Vector3(-30, 0, 0),
	"hips_at": Vector3(0, 0.03, 0.06),
	"forefoot.L": Vector3(0.03, 0.26, 0.24),
	"forefoot.R": Vector3(-0.03, 0.2, 0.3),
	"hindfoot.L": Vector3(0, 0.02, -0.2),
	"hindfoot.R": Vector3(0, 0.05, -0.16),
}
const STRETCHED: Dictionary = {
	"hips": Vector3(2, 0, 0),
	"forefoot.L": Vector3(0.05, 0.12, 0.34),
	"forefoot.R": Vector3(-0.05, 0.08, 0.36),
	"hindfoot.L": Vector3(0, 0.16, -0.3),
	"hindfoot.R": Vector3(0, 0.12, -0.32),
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
					"chest": Vector3(-8, 8, 0),
					"neck": Vector3(-20, 18, 0),
					"head": Vector3(-8, 8, 16),
					"hips_at": Vector3(0, -0.08, -0.13),
				}
			],
			[0.62, "ease", {"neck": Vector3(-26, 22, 0), "hips_at": Vector3(0, -0.1, -0.16)}],
			[
				0.75,
				"in",
				{
					"chest": Vector3(12, -6, 0),
					"neck": Vector3(16, -10, 0),
					"head": Vector3(12, -4, -20),
					"hips_at": Vector3(0, -0.07, 0.17),
					"forefoot.R": Vector3(-0.03, 0, 0.2),
				}
			],
			[0.92, "out", {"neck": Vector3(20, -28, 0), "head": Vector3(12, -12, -26)}],
			[
				1.2,
				"ease",
				{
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
					"chest": Vector3(14, 6, 0),
					"neck": Vector3(20, 12, 0),
					"head": Vector3(14, 4, 20),
					"hips_at": Vector3(0, -0.09, 0.25),
					"forefoot.L": Vector3(0.03, 0, 0.24),
				}
			],
			[1.55, "out", {"neck": Vector3(26, 30, 0), "head": Vector3(14, 14, 28)}],
			[
				2.0,
				"ease",
				{
					"neck": Vector3(22, 4, 0),
					"head": Vector3(6, 0, 0),
					"hips_at": Vector3(0, -0.1, 0.1)
				}
			],
			[2.6, "ease", READY],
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
					"hips": Vector3(-17, 12, 0),
					"chest": Vector3(-4, 14, 0),
					"neck": Vector3(6, -8, 0),
					"hips_at": Vector3(0, -0.06, -0.08),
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
					"forefoot.R": Vector3(0.12, 0, 0.26),
					"@forefoot.R": Vector3(0, 10, 0),
				}
			],
			[
				1.25,
				"ease",
				{
					"hips": Vector3(-19, -12, 0),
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
			[3.0, "ease", READY],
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
					"tail": Vector3(-40, 0, 0),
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
					"tail": Vector3(-50, 30, 0),
					"hips_at": Vector3(0, -0.05, 0),
				}
			],
			[1.05, "line", {"spin": 330.0}],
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
					"neck": Vector3(-46, 0, 0),
					"hips_at": Vector3(0, -0.05, -0.14)
				}
			],
			[
				1.05,
				"in",
				{
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(16, 0, 0),
					"neck": Vector3(30, 0, 0),
					"head": Vector3(-18, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.14),
					"forefoot.L": Vector3(0.07, 0, 0.12),
					"forefoot.R": Vector3(-0.07, 0, 0.12),
				}
			],
			[1.75, "line", {"neck": Vector3(32, 0, 0), "hips_at": Vector3(0, -0.14, 0.12)}],
			[2.8, "ease", READY],
		],
	},
}


static func clips() -> Dictionary:
	return STRIKES.merged(FrostmaneStates.CLIPS).merged(SmallClips.WOLF).merged(
		{&"pounce": _leap([], 0.0, 0.85, 1.15), &"mist_hunt": _mist_hunt()}
	)


## Agacha até launch, salta e cai em land.
static func _leap(before: Array, from: float, launch: float, land: float) -> Dictionary:
	var keys: Array = before.duplicate()

	if keys.is_empty():
		keys.append([0.0, "ease", READY])

	keys.append([lerpf(from, launch, 0.55), "out", CROUCH])
	keys.append([launch - 0.04, "ease", {"hips_at": Vector3(0, -0.23, -0.19)}])
	keys.append([launch + 0.08, "in", LAUNCHED])
	keys.append([lerpf(launch, land, 0.65), "line", STRETCHED])

	for key: Array in LANDED:
		keys.append([land + key[0], key[1], key[2]])

	return {"seconds": land + LANDED[-1][0], "keys": keys}


## Some na névoa a galope (BossVeil leva o corpo em volta do herói), para, e salta.
static func _mist_hunt() -> Dictionary:
	var keys: Array = [[0.0, "ease", READY], [0.4, "out", CROUCH]]
	var second: float = 0.5
	var stride: float = 0.42

	while second < 2.2:
		keys.append([second, "ease", LAUNCHED.merged({"hips": Vector3(-8, 0, 0)}, true)])
		keys.append([second + stride * 0.25, "line", STRETCHED])
		(
			keys
			. append(
				[
					second + stride * 0.6,
					"line",
					{
						"hips": Vector3(10, 0, 0),
						"hips_at": Vector3(0, -0.07, 0),
						"forefoot.L": Vector3(0.02, 0, -0.16),
						"forefoot.R": Vector3(-0.02, 0.03, -0.1),
						"hindfoot.L": Vector3(0.05, 0.03, 0.24),
						"hindfoot.R": Vector3(-0.05, 0, 0.2),
					}
				]
			)
		)
		second += stride

	return _leap(keys, 2.3, 2.95, 3.25)
