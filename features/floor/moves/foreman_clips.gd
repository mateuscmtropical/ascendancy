class_name ForemanClips
extends RefCounted
## Os golpes do capataz da mina (mini_south) em poses (PoseClips), com os tempos do BossCatalog: a
## picareta pesa, então cada golpe tem a armação longa, o corte rápido e o corpo que vai junto. O de
## cima crava a picareta no chão e ele luta para soltá-la: é a abertura que se aprende primeiro.
## Tempos e poses do Claude.

const RIG: Dictionary = PoseClips.GOBLIN
## O peito largo de quem cava, com a cabeça no tamanho de antes.
const BULK: Dictionary[String, float] = {"chest": 1.24, "head": 0.84}
const GRIP: GoblinGrip = preload("res://features/floor/moves/pick_grip.tres")
const FLAT: Vector3 = PoseClips.UPRIGHT
const OVER: Vector3 = PoseClips.ACROSS

const READY: Dictionary = {
	"hips": Vector3(6, -14, 0),
	"chest": Vector3(6, -6, 0),
	"@head": Vector3(2, 0, 0),
	"hips_at": Vector3(0, -0.03, 0),
	"hand": Vector3(-0.3, 0.62, 0.28),
	"blade": Vector3(0.35, 0.8, 0.45),
	"plane": OVER,
	"on_shaft": -0.13,
	"free": 0.0,
	"left": Vector3(0.25, 0.6, 0.3),
	"foot.L": Vector3(0.03, 0, 0.08),
	"foot.R": Vector3(-0.03, 0, -0.06),
}

const STRIKES: Dictionary[StringName, Dictionary] = {
	# Dois giros largos: o segundo volta do outro lado meio segundo depois (ref: Misbegotten).
	&"pick_swing":
	{
		"seconds": 3.0,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.34,
				"out",
				{
					"hips": Vector3(8, -40, 0),
					"chest": Vector3(6, -54, -8),
					"@head": Vector3(4, -8, 0),
					"hips_at": Vector3(-0.07, -0.08, -0.08),
					"hand": Vector3(-0.46, 0.76, 0.0),
					"blade": Vector3(-0.8, 0.22, -0.55),
					"plane": FLAT,
				}
			],
			[0.7, "ease", {"chest": Vector3(6, -64, -10), "hips_at": Vector3(-0.09, -0.1, -0.1)}],
			# Puxa o cabo com a esquerda e entra com o ombro direito.
			[
				0.76,
				"in",
				{
					"hips": Vector3(14, -8, -8),
					"chest": Vector3(8, -48, -12),
					"hips_at": Vector3(-0.04, -0.17, -0.02),
					"hand": Vector3(-0.5, 0.88, 0.2),
					"blade": Vector3(-0.92, 0.34, 0.18),
					"foot.R": Vector3(-0.05, 0.09, 0.05)
				}
			],
			[
				0.85,
				"line",
				{
					"hips": Vector3(10, 20, 0),
					"chest": Vector3(14, 36, 6),
					"@head": Vector3(6, 0, 0),
					"hips_at": Vector3(0.04, -0.11, 0.13),
					"hand": Vector3(-0.16, 0.66, 0.46),
					"blade": Vector3(0.1, -0.08, 0.99),
					"foot.R": Vector3(-0.03, 0, 0.15),
				}
			],
			[
				0.99,
				"out",
				{
					"hips": Vector3(8, 40, 0),
					"chest": Vector3(8, 66, 8),
					"@head": Vector3(4, 16, 0),
					"hand": Vector3(0.12, 0.68, 0.36),
					"blade": Vector3(0.96, 0.05, 0.1),
				}
			],
			[
				1.36,
				"ease",
				{
					"hips": Vector3(12, 24, 8),
					"chest": Vector3(14, 60, 6),
					"hips_at": Vector3(0.08, -0.18, -0.03),
					"hand": Vector3(0.02, 0.58, 0.32),
					"blade": Vector3(0.87, 0.26, 0.42),
					"foot.L": Vector3(0.05, 0.1, 0.16)
				}
			],
			[
				1.5,
				"in",
				{
					"hips": Vector3(10, -14, 0),
					"chest": Vector3(14, -22, -6),
					"@head": Vector3(6, 0, 0),
					"hips_at": Vector3(-0.04, -0.12, 0.17),
					"hand": Vector3(-0.24, 0.66, 0.44),
					"blade": Vector3(-0.15, -0.08, 0.98),
					"foot.L": Vector3(0.04, 0, 0.24),
				}
			],
			[
				1.64,
				"out",
				{
					"hips": Vector3(12, -36, 0),
					"chest": Vector3(18, -56, -8),
					"@head": Vector3(12, -22, 0),
					"hand": Vector3(-0.42, 0.62, 0.2),
					"blade": Vector3(-0.96, -0.1, 0.15),
				}
			],
			# Sem fôlego, apoiado no cabo.
			[
				2.15,
				"ease",
				{
					"hips": Vector3(16, -10, 0),
					"chest": Vector3(26, -8, 0),
					"@head": Vector3(26, 0, 4),
					"hips_at": Vector3(0, -0.11, 0),
					"hand": Vector3(-0.28, 0.56, 0.34),
					"blade": Vector3(-0.54, 0.54, 0.74),
					"plane": OVER,
				}
			],
			[2.45, "ease", {"chest": Vector3(20, -8, 0), "hips_at": Vector3(0, -0.09, 0)}],
			[3.0, "ease", READY],
		],
	},
	# Espera no alto, crava e fica preso (arco fundo e esmagamento, ref: Stonedigger Troll).
	&"pick_chop":
	{
		"seconds": 2.85,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.45,
				"out",
				{
					"hips": Vector3(-12, 0, 0),
					"chest": Vector3(-30, 0, 0),
					"@head": Vector3(-14, 0, 0),
					"hips_at": Vector3(0, 0.02, -0.1),
					"hand": Vector3(-0.32, 1.16, 0.04),
					"blade": Vector3(0.02, 0.72, -0.68),
					"foot.R": Vector3(-0.05, 0, -0.16),
				}
			],
			[
				1.0,
				"ease",
				{
					"hips": Vector3(-14, 0, 0),
					"chest": Vector3(-38, 0, 0),
					"@head": Vector3(-8, 0, 0),
					"hand": Vector3(-0.32, 1.2, 0.0),
					"blade": Vector3(0.0, 0.45, -0.9),
					"hips_at": Vector3(0, 0.03, -0.13),
				}
			],
			[
				1.2,
				"in",
				{
					"hips": Vector3(20, 0, 0),
					"spine": Vector3(16, 0, 0),
					"chest": Vector3(40, 0, 0),
					"@head": Vector3(28, 0, 0),
					"hips_at": Vector3(0, -0.21, 0.18),
					"hand": Vector3(-0.33, 0.81, 0.36),
					"blade": Vector3(0.05, 0.42, 0.9),
					"foot.L": Vector3(0.05, 0, 0.26),
				}
			],
			# Troll, 25,5–27 s. A mão segura o cabo e o ombro cede depois da pancada.
			[
				1.27,
				"out",
				{
					"chest": Vector3(44, -4, -6),
					"@head": Vector3(32, 0, 0),
					"hips_at": Vector3(-0.03, -0.23, 0.19),
					"hand": Vector3(-0.33, 0.81, 0.36)
				}
			],
			[1.34, "out", {"chest": Vector3(30, 0, 0), "hips_at": Vector3(0, -0.15, 0.12)}],
			# Puxa, puxa, e sai de uma vez.
			[
				1.54,
				"ease",
				{
					"chest": Vector3(22, 6, 0),
					"hips_at": Vector3(0.02, -0.16, 0.02),
					"hand": Vector3(-0.29, 0.81, 0.36),
					"blade": Vector3(0.05, 0.26, 0.96),
				}
			],
			[
				1.64,
				"out",
				{
					"hand": Vector3(-0.31, 0.84, 0.33),
					"chest": Vector3(26, -1, -5),
					"@head": Vector3(16, 6, 0)
				}
			],
			[1.7, "in", {"chest": Vector3(33, -4, 0), "hips_at": Vector3(-0.02, -0.15, 0.1)}],
			[1.86, "ease", {"chest": Vector3(18, -8, 0), "hips_at": Vector3(-0.02, -0.18, -0.02)}],
			[1.98, "in", {"chest": Vector3(33, 3, 0), "hips_at": Vector3(0.01, -0.15, 0.1)}],
			[2.1, "ease", {"chest": Vector3(16, 0, 0), "hips_at": Vector3(0, -0.2, -0.05)}],
			[
				2.25,
				"in",
				{
					"hips": Vector3(-6, 0, 0),
					"spine": Vector3.ZERO,
					"chest": Vector3(-22, 0, 0),
					"@head": Vector3(-14, 0, 0),
					"hips_at": Vector3(0, -0.02, -0.14),
					"hand": Vector3(-0.3, 0.86, 0.26),
					"blade": Vector3(0.1, 0.85, 0.35),
					"foot.L": Vector3(0.03, 0, 0.08),
				}
			],
			[2.85, "ease", READY],
		],
	},
	# Arrasta a picareta, corre curvado com a lanterna na frente e arranca de baixo para cima.
	&"mine_rush":
	{
		"seconds": 2.9,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.5,
				"out",
				{
					"hips": Vector3(14, -30, 0),
					"chest": Vector3(24, -36, 0),
					"@head": Vector3(6, 0, 0),
					"hips_at": Vector3(0, -0.14, -0.1),
					"hand": Vector3(-0.44, 0.55, 0.02),
					"blade": Vector3(-0.35, -0.55, -0.75),
					"plane": OVER,
					"foot.R": Vector3(-0.02, 0, -0.2),
				}
			],
			[0.75, "ease", {"hips_at": Vector3(0, -0.17, -0.15), "chest": Vector3(28, -40, 0)}],
			[
				0.86,
				"line",
				{
					"hips_at": Vector3(0, -0.1, 0.08),
					"foot.R": Vector3(0, 0.12, 0.2),
					"foot.L": Vector3(0, 0.03, -0.22),
				}
			],
			[
				0.97,
				"line",
				{
					"hips_at": Vector3(0, -0.12, 0.1),
					"foot.R": Vector3(0, 0.03, -0.22),
					"foot.L": Vector3(0, 0.12, 0.24),
				}
			],
			[
				1.1,
				"in",
				{
					"hips": Vector3(-4, 14, 0),
					"chest": Vector3(-6, 26, 0),
					"@head": Vector3(-8, 0, 0),
					"hips_at": Vector3(0, -0.04, 0.14),
					"hand": Vector3(-0.14, 0.78, 0.46),
					"blade": Vector3(0.1, 0.35, 0.93),
					"foot.R": Vector3(-0.02, 0, 0.16),
					"foot.L": Vector3(0.03, 0, 0.02),
				}
			],
			[
				1.3,
				"out",
				{
					"chest": Vector3(-24, 34, 0),
					"hand": Vector3(-0.34, 1.05, 0.36),
					"blade": Vector3(-0.32, 0.9, 0.24),
					"hips_at": Vector3(0, 0.01, 0.12),
				}
			],
			# Misbegotten, 24–26 s. O ferro passa do ombro antes de puxar o corpo de volta.
			[
				1.46,
				"out",
				{
					"chest": Vector3(-11, 42, 8),
					"hips_at": Vector3(0.04, -0.045, 0.1),
					"@head": Vector3(-3, 9, 0),
					"hand": Vector3(-0.24, 0.99, 0.38),
					"blade": Vector3(-0.78, 0.54, 0.26)
				}
			],
			# Desequilibrado pelo peso.
			[
				1.75,
				"ease",
				{
					"hips": Vector3(4, 24, 8),
					"chest": Vector3(12, 26, 10),
					"@head": Vector3(14, 10, 10),
					"hips_at": Vector3(0.07, -0.1, 0.02),
					"hand": Vector3(-0.3, 0.55, 0.3),
					"blade": Vector3(-0.4, -0.75, 0.5),
				}
			],
			[2.3, "ease", {"chest": Vector3(18, 12, 4), "hips_at": Vector3(0.02, -0.1, 0)}],
			[2.9, "ease", READY],
		],
	},
	# Tira o barril do cesto, acende no lampião do capacete e joga por cima.
	&"keg_toss":
	{
		"seconds": 2.3,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.35,
				"out",
				{
					"chest": Vector3(4, 30, 0),
					"@head": Vector3(0, 10, 0),
					"hand": Vector3(-0.38, 0.6, 0.24),
					"blade": Vector3(-0.2, -0.8, 0.5),
					"free": 1.0,
					"left": Vector3(0.3, 0.98, -0.16),
				}
			],
			[
				0.72,
				"ease",
				{
					"chest": Vector3(-4, 8, 0),
					"@head": Vector3(8, 6, 0),
					"left": Vector3(0.14, 1.2, 0.36),
				}
			],
			[
				0.92,
				"ease",
				{
					"chest": Vector3(-20, 34, 0),
					"hips_at": Vector3(0, 0, -0.08),
					"left": Vector3(0.36, 1.14, -0.12),
					"@head": Vector3(-10, 0, 0),
				}
			],
			[
				1.05,
				"in",
				{
					"chest": Vector3(20, -22, 0),
					"hips_at": Vector3(0, -0.06, 0.12),
					"left": Vector3(0.14, 1.0, 0.52),
					"foot.R": Vector3(-0.02, 0, 0.14),
				}
			],
			[1.3, "out", {"chest": Vector3(28, -30, 0), "left": Vector3(0.05, 0.6, 0.45)}],
			[1.75, "ease", {"chest": Vector3(12, -10, 0), "@head": Vector3(-4, 0, 6)}],
			[2.3, "ease", READY],
		],
	},
	# Bate o chão com o cabo até o teto ceder.
	&"cave_in":
	{
		"seconds": 3.4,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.4,
				"out",
				{
					"chest": Vector3(-14, 0, 0),
					"@head": Vector3(-30, 0, 0),
					"hand": Vector3(-0.34, 1.02, 0.34),
					"blade": Vector3(0.0, 0.98, 0.1),
				}
			],
			[
				0.55,
				"in",
				{
					"chest": Vector3(18, 0, 0),
					"hand": Vector3(-0.1, 0.66, 0.42),
					"hips_at": Vector3(0, -0.1, 0.02),
				}
			],
			[
				0.95,
				"ease",
				{
					"chest": Vector3(-22, 0, 0),
					"@head": Vector3(-36, 0, 0),
					"hand": Vector3(-0.34, 1.14, 0.3),
					"hips_at": Vector3(0, 0.03, 0),
				}
			],
			[
				1.2,
				"in",
				{
					"chest": Vector3(26, 0, 0),
					"@head": Vector3(-10, 0, 0),
					"hand": Vector3(-0.32, 0.65, 0.45),
					"hips_at": Vector3(0, -0.15, 0.04),
				}
			],
			# Encolhe-se debaixo do capacete enquanto as pedras caem.
			[
				1.6,
				"ease",
				{
					"hips": Vector3(16, 0, 0),
					"chest": Vector3(34, 0, 0),
					"@head": Vector3(40, 0, 0),
					"hips_at": Vector3(0, -0.2, -0.02),
					"free": 1.0,
					"left": Vector3(0.1, 1.16, 0.26),
				}
			],
			[2.7, "ease", {"chest": Vector3(30, 4, 0), "hips_at": Vector3(0, -0.18, -0.02)}],
			[3.4, "ease", READY],
		],
	},
}


static func clips() -> Dictionary:
	return GRIP.fit(STRIKES.merged(SmallClips.FOREMAN)).merged(ForemanStates.CLIPS)
