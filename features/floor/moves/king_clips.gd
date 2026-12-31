class_name KingClips
extends RefCounted
## Os golpes do Grashnak, o rei goblin (floor_boss), em poses (PoseClips), nos tempos do KingMoves.
## Pesado e vaidoso: cada golpe abre o corpo todo antes, e o que ele erra o arrasta. Tempos e poses
## do Claude.

const RIG: Dictionary = PoseClips.GOBLIN
const GRIP: GoblinGrip = preload("res://features/floor/moves/cleaver_grip.tres")
## A barriga e os ombros de quem come por todos.
const BULK: Dictionary[String, float] = {"chest": 1.2, "head": 0.86}
const FLAT: Vector3 = PoseClips.UPRIGHT
const OVER: Vector3 = PoseClips.ACROSS

const READY: Dictionary = {
	"hips": Vector3(4, -12, 0),
	"chest": Vector3(-4, -6, 0),
	"@head": Vector3(4, 0, 0),
	"hips_at": Vector3(0, -0.03, 0),
	"hand": Vector3(-0.36, 0.78, 0.16),
	"blade": Vector3(-0.2, 0.92, -0.34),
	"plane": OVER,
	"free": 1.0,
	"left": Vector3(0.3, 0.6, 0.3),
	"foot.L": Vector3(0.05, 0, 0.08),
	"foot.R": Vector3(-0.05, 0, -0.06)
}

const STRIKES: Dictionary[StringName, Dictionary] = {
	&"cleaver_combo":
	{
		"seconds": 2.9,
		"keys":
		[
			[0.0, "ease", READY],
			# Abre o corpo todo antes do primeiro (torção ampla, ref: Godfrey 0:06/0:12).
			[
				0.37,
				"out",
				{
					"hips": Vector3(6, -42, 0),
					"chest": Vector3(2, -56, -8),
					"@head": Vector3(4, -6, 0),
					"hips_at": Vector3(-0.08, -0.07, -0.1),
					"hand": Vector3(-0.56, 0.88, -0.05),
					"blade": Vector3(-0.74, 0.38, -0.55),
					"plane": FLAT,
					"left": Vector3(0.24, 0.72, 0.38),
					"foot.R": Vector3(-0.07, 0, -0.18)
				}
			],
			# O quadril larga primeiro, a lâmina vem atrasada.
			[
				0.61,
				"ease",
				{
					"hips": Vector3(8, -46, -4),
					"chest": Vector3(2, -66, -10),
					"hips_at": Vector3(-0.1, -0.1, -0.12)
				}
			],
			[
				0.7,
				"in",
				{
					"hips": Vector3(10, -10, -6),
					"chest": Vector3(4, -56, -8),
					"hips_at": Vector3(-0.06, -0.16, -0.02),
					"hand": Vector3(-0.6, 0.78, 0.06),
					"blade": Vector3(-0.95, 0.18, -0.25),
					"foot.R": Vector3(-0.05, 0.11, 0.04)
				}
			],
			[
				0.8,
				"line",
				{
					"hips": Vector3(12, 22, 0),
					"chest": Vector3(14, 36, 8),
					"@head": Vector3(8, 0, 0),
					"hips_at": Vector3(0.05, -0.12, 0.18),
					"hand": Vector3(-0.14, 0.64, 0.48),
					"blade": Vector3(0.1, -0.12, 0.98),
					"left": Vector3(0.52, 0.5, -0.34),
					"foot.R": Vector3(-0.04, 0, 0.2)
				}
			],
			[
				0.93,
				"out",
				{
					"hips": Vector3(10, 42, 0),
					"chest": Vector3(10, 68, 10),
					"@head": Vector3(4, 16, 0),
					"hand": Vector3(0.04, 0.88, 0.44),
					"blade": Vector3(0.95, 0.25, 0.25)
				}
			],
			[
				1.22,
				"ease",
				{
					"chest": Vector3(0, 78, 8),
					"hips_at": Vector3(0.08, -0.07, -0.04),
					"hand": Vector3(0.1, 0.94, 0.38),
					"blade": Vector3(0.8, 0.5, -0.3)
				}
			],
			[
				1.39,
				"ease",
				{
					"hips": Vector3(14, 10, 6),
					"chest": Vector3(8, 62, 10),
					"hips_at": Vector3(0.06, -0.18, 0.01),
					"hand": Vector3(0.07, 0.82, 0.45),
					"blade": Vector3(0.95, 0.24, 0.16),
					"foot.L": Vector3(0.06, 0.1, 0.16)
				}
			],
			[
				1.5,
				"line",
				{
					"hips": Vector3(12, -16, 0),
					"chest": Vector3(16, -28, -8),
					"@head": Vector3(8, 0, 0),
					"hips_at": Vector3(-0.05, -0.13, 0.19),
					"hand": Vector3(-0.26, 0.62, 0.46),
					"blade": Vector3(-0.16, -0.14, 0.97),
					"left": Vector3(0.36, 0.52, 0.22),
					"foot.L": Vector3(0.05, 0, 0.28)
				}
			],
			[
				1.64,
				"out",
				{
					"hips": Vector3(14, -38, 0),
					"chest": Vector3(18, -58, -10),
					"@head": Vector3(10, -22, 0),
					"hand": Vector3(-0.48, 0.58, 0.16),
					"blade": Vector3(-0.95, -0.16, 0.1)
				}
			],
			# Pesou: a lâmina arrasta no chão.
			[
				1.94,
				"ease",
				{
					"hips": Vector3(12, -14, 0),
					"chest": Vector3(22, -10, 0),
					"@head": Vector3(20, 0, 4),
					"hips_at": Vector3(0, -0.1, 0),
					"hand": Vector3(-0.36, 0.5, 0.3),
					"blade": Vector3(-0.56, 0.26, 0.73),
					"plane": OVER
				}
			],
			[2.9, "ease", READY],
		],
	},
	&"shield_bash":
	{
		"seconds": 1.95,
		"keys":
		[
			[0.0, "ease", READY],
			# Encolhe atrás do escudo.
			[
				0.38,
				"out",
				{
					"hips": Vector3(6, 24, 0),
					"chest": Vector3(6, 34, 0),
					"@head": Vector3(6, 0, 0),
					"hips_at": Vector3(0.02, -0.1, -0.1),
					"left": Vector3(0.34, 0.68, -0.02),
					"foot.L": Vector3(0.05, 0, -0.08)
				}
			],
			# Crucible, 41 s. Encosta no escudo e fecha o cotovelo antes do avanço.
			[0.54, "ease", {"left": Vector3(0.24, 0.76, 0.02), "@head": Vector3(12, 2, 0)}],
			[0.6, "ease", {"hips_at": Vector3(0.02, -0.12, -0.13), "chest": Vector3(8, 40, 0)}],
			[
				0.75,
				"in",
				{
					"hips": Vector3(12, -16, 0),
					"chest": Vector3(12, -34, 0),
					"@head": Vector3(0, 0, 0),
					"hips_at": Vector3(0, -0.07, 0.18),
					"left": Vector3(0.12, 0.78, 0.56),
					"foot.L": Vector3(0.04, 0, 0.3)
				}
			],
			# O escudo sobe enquanto a perna ainda sustenta o peso.
			[
				0.84,
				"out",
				{
					"hips_at": Vector3(0.03, -0.04, 0.2),
					"chest": Vector3(6, -40, -5),
					"left": Vector3(0.09, 0.91, 0.56)
				}
			],
			[0.95, "out", {"chest": Vector3(16, -42, 0), "left": Vector3(0.06, 0.72, 0.54)}],
			[
				1.4,
				"ease",
				{
					"hips": Vector3(6, -10, 0),
					"chest": Vector3(10, -10, 0),
					"hips_at": Vector3(0, -0.07, 0.04),
					"left": Vector3(0.3, 0.56, 0.34)
				}
			],
			[1.95, "ease", READY],
		],
	},
	&"held_chop":
	{
		"seconds": 3.9,
		"keys":
		[
			[0.0, "ease", READY],
			# Lá no alto, à espera de quem rola cedo — ergue o joelho como o pisão do Godfrey (0:10).
			[
				0.55,
				"out",
				{
					"hips": Vector3(-12, 0, 0),
					"chest": Vector3(-28, -10, 0),
					"@head": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.02, -0.12),
					"hand": Vector3(-0.3, 1.18, -0.04),
					"blade": Vector3(0, 0.75, -0.66),
					"left": Vector3(0.38, 0.9, 0.36),
					"foot.R": Vector3(-0.06, 0, -0.2)
				}
			],
			[0.95, "ease", {"chest": Vector3(-32, -10, 0), "hand": Vector3(-0.3, 1.2, -0.06)}],
			# Finge que desce.
			[
				1.05,
				"out",
				{
					"chest": Vector3(-14, -6, 0),
					"hand": Vector3(-0.3, 1.14, 0.06),
					"blade": Vector3(0, 0.9, -0.4),
					"foot.L": Vector3(0.06, 0.14, 0.12)
				}
			],
			[
				1.38,
				"ease",
				{
					"hips": Vector3(-16, 0, 0),
					"chest": Vector3(-38, -10, 0),
					"hand": Vector3(-0.36, 1.2, -0.12),
					"blade": Vector3(0, 0.4, -0.92),
					"hips_at": Vector3(0, 0.04, -0.14),
					"foot.L": Vector3(0.06, 0.2, 0.16)
				}
			],
			# Godfrey, 31–33 s. Planta o pé antes de despencar o cutelo.
			[
				1.51,
				"in",
				{
					"foot.L": Vector3(0.06, 0, 0.32),
					"hips_at": Vector3(0, -0.08, 0.06),
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(-18, -6, 0),
					"hand": Vector3(-0.32, 1.19, 0.04),
					"blade": Vector3(0.02, 0.87, -0.48)
				}
			],
			[
				1.6,
				"in",
				{
					"hips": Vector3(20, 0, 0),
					"spine": Vector3(16, 0, 0),
					"chest": Vector3(40, 0, 0),
					"@head": Vector3(24, 0, 0),
					"hips_at": Vector3(0, -0.21, 0.22),
					"hand": Vector3(-0.28, 0.8, 0.36),
					"blade": Vector3(0.04, 0.8, 0.6),
					"left": Vector3(0.46, 0.64, -0.06),
					"foot.L": Vector3(0.06, 0, 0.32)
				}
			],
			# A lâmina fica no chão: a abertura.
			[1.75, "out", {"chest": Vector3(32, 0, 0), "hips_at": Vector3(0, -0.16, 0.15)}],
			[
				2.2,
				"ease",
				{
					"chest": Vector3(24, 8, 0),
					"hips_at": Vector3(0.03, -0.16, 0.03),
					"left": Vector3(0.38, 0.68, 0.3)
				}
			],
			[2.32, "in", {"chest": Vector3(34, -4, 0), "hips_at": Vector3(-0.02, -0.15, 0.12)}],
			[2.5, "ease", {"chest": Vector3(20, -6, 0), "hips_at": Vector3(-0.02, -0.19, -0.03)}],
			[
				2.72,
				"in",
				{
					"hips": Vector3(-6, 0, 0),
					"spine": Vector3(0, 0, 0),
					"chest": Vector3(-20, 0, 0),
					"@head": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, -0.02, -0.14),
					"hand": Vector3(-0.36, 0.92, 0.2),
					"blade": Vector3(0, 0.9, 0.3),
					"left": Vector3(0.36, 0.66, 0.24),
					"foot.L": Vector3(0.05, 0, 0.08)
				}
			],
			[3.9, "ease", READY],
		],
	},
}


static func clips() -> Dictionary:
	var moves := STRIKES.merged(KingFeats.CLIPS).merged(KingStates.CLIPS).merged(KingChain.CLIPS)
	return GRIP.fit(GoblinJaws.speak(moves.merged(SmallClips.GOBLIN)))
