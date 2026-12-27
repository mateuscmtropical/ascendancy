class_name MireArms
extends RefCounted
## Os golpes curtos dos braços de lodo, do Mire e do slime grande, e a cuspida do Mire, em poses
## (PoseClips). Tempos e poses do Claude.

## A golfada, e o fôlego entre uma e outra (bog_spit).
const HEAVE: Dictionary = {
	"swell": Vector3(0.84, 1.02, 1.22),
	"hips": Vector3(19, 0, 0),
	"hips_at": Vector3(0, -0.07, 0.17),
	"chest": Vector3(20, 0, 0),
	"head": Vector3(12, 0, 0),
	"hand.L": Vector3(0.44, 0.5, -0.3),
	"hand.R": Vector3(-0.44, 0.5, -0.3)
}
const GASP: Dictionary = {
	"swell": Vector3(1.14, 0.98, 1.1),
	"hips": Vector3(6, 0, 0),
	"hips_at": Vector3(0, -0.04, 0.04),
	"chest": Vector3(2, 0, 0),
	"head": Vector3(-14, 0, 0)
}

const CLIPS: Dictionary[StringName, Dictionary] = {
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
					"hips": Vector3(6, 6, 0),
					"chest": Vector3(6, 8, -4),
					"hand.R": Vector3(-0.27, 0.72, 1.15),
					"hand.L": Vector3(0.5, 0.6, -0.1),
				}
			],
			[0.54, "out", {"chest": Vector3(8, 17, -6), "hand.R": Vector3(-0.12, 0.66, 0.96)}],
			[0.8, "ease", {"hips": Vector3(2, -8, 0), "hand.R": Vector3(-0.54, 0.55, 0.16)}],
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
					"swell": Vector3(1.16, 0.93, 0.95),
					"hips_at": Vector3(0, -0.05, -0.08),
					"chest": Vector3(-14, 0, 0),
					"hand.R": Vector3(-0.95, 0.8, 0.1),
					"hand.L": Vector3(0.95, 0.8, 0.1),
				}
			],
			[
				0.58,
				"in",
				{
					"swell": Vector3(0.88, 1.04, 1.14),
					"chest": Vector3(20, 0, 0),
					"hips_at": Vector3(0, -0.06, 0.08),
					"hand.R": Vector3(-0.06, 0.66, 0.85),
					"hand.L": Vector3(0.06, 0.66, 0.85),
				}
			],
			[0.67, "out", {"chest": Vector3(24, 0, 0)}],
			[0.94, "ease", {"swell": Vector3(1.12, 0.87, 1.03), "chest": Vector3(-6, 0, 0)}],
			[1.6, "ease", MireClips.READY],
		],
	},
	&"bog_spit":
	{
		"seconds": 2.7,
		"keys":
		[
			[0.0, "ease", MireClips.READY],
			# Engole o brejo: baixa de boca aberta.
			[
				0.3,
				"out",
				{
					"swell": Vector3(0.96, 0.9, 1.04),
					"hips": Vector3(18, 0, 0),
					"hips_at": Vector3(0, -0.1, 0.08),
					"chest": Vector3(20, 0, 0),
					"head": Vector3(18, 0, 0),
					"hand.L": Vector3(0.5, 0.36, 0.3),
					"hand.R": Vector3(-0.5, 0.36, 0.3)
				}
			],
			# Incha de lodo, do ventre à goela, com os braços abertos.
			[
				0.62,
				"ease",
				{
					"swell": Vector3(1.32, 0.94, 1.3),
					"hips": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, -0.05, -0.1),
					"chest": Vector3(-14, 0, 0),
					"head": Vector3(-22, 0, 0),
					"hand.L": Vector3(0.62, 0.62, -0.2),
					"hand.R": Vector3(-0.62, 0.62, -0.2)
				}
			],
			[0.77, "ease", {"swell": Vector3(1.22, 1.06, 1.22), "head": Vector3(-28, 0, 0)}],
			[
				0.93,
				"ease",
				{
					"swell": Vector3(1.38, 1.02, 1.36),
					"hips_at": Vector3(0, -0.03, -0.14),
					"chest": Vector3(-20, 0, 0),
					"head": Vector3(-36, 0, 0)
				}
			],
			# Três golfadas, cada uma com o corpo todo (as três bolas do BossCatalog).
			[1.05, "in", HEAVE],
			[1.14, "out", GASP],
			[1.21, "in", HEAVE],
			[1.3, "out", GASP],
			[1.37, "in", HEAVE],
			# Vazio, murcha e fica pingando.
			[
				1.7,
				"out",
				{
					"swell": Vector3(1.1, 0.8, 1.12),
					"hips": Vector3(16, 0, 0),
					"hips_at": Vector3(0, -0.12, 0.04),
					"chest": Vector3(20, 0, 0),
					"head": Vector3(22, 0, 0),
					"hand.L": Vector3(0.4, 0.3, 0.2),
					"hand.R": Vector3(-0.4, 0.3, 0.2)
				}
			],
			[2.05, "ease", {"swell": Vector3(1.02, 0.9, 1.04), "chest": Vector3(16, 0, 0)}],
			[2.7, "ease", MireClips.READY],
		],
	},
}
