class_name ForemanStates
extends RefCounted
## O capataz fora dos golpes (PoseClips): à espera, cavando atrás da lasca; o susto quando o herói
## chega; a postura quebrada, de joelhos; e o brado da segunda fase. Poses do Claude.

const READY: Dictionary = ForemanClips.READY

const CLIPS: Dictionary[StringName, Dictionary] = {
	&"Broken":
	{
		"seconds": 2.6,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.22,
				"out",
				{
					"hips": Vector3(-14, 10, 0),
					"chest": Vector3(-26, 16, 8),
					"@head": Vector3(-34, 12, 10),
					"hips_at": Vector3(0.02, -0.02, -0.18),
					"hand": Vector3(-0.46, 0.72, 0.1),
					"blade": Vector3(-0.8, 0.1, -0.5),
					"free": 1.0,
					"left": Vector3(0.5, 0.86, 0.1),
					"foot.R": Vector3(-0.04, 0, -0.26),
				}
			],
			# De joelhos, a cabeça rodando.
			[
				0.62,
				"in",
				{
					"hips": Vector3(8, 0, 0),
					"chest": Vector3(30, 0, 0),
					"@head": Vector3(30, 0, -12),
					"hips_at": Vector3(0, -0.25, -0.05),
					"hand": Vector3(-0.38, 0.5, 0.28),
					"blade": Vector3(-0.3, -0.45, 0.85),
					"left": Vector3(0.3, 0.42, 0.42),
				}
			],
			[1.1, "ease", {"@head": Vector3(26, 8, 14), "chest": Vector3(26, 6, 0)}],
			[1.65, "ease", {"@head": Vector3(30, -6, -12), "chest": Vector3(31, -4, 0)}],
			[2.1, "ease", {"@head": Vector3(8, 0, 0), "chest": Vector3(20, 0, 0)}],
			[2.6, "ease", READY],
		],
	},
	&"Vow":
	{
		"seconds": 2.6,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.5,
				"out",
				{
					"chest": Vector3(24, 0, 0),
					"@head": Vector3(30, 0, 0),
					"hips_at": Vector3(0, -0.18, 0),
					"hand": Vector3(-0.4, 0.56, 0.3),
					"blade": Vector3(-0.3, -0.7, 0.6),
					"free": 1.0,
					"left": Vector3(0.36, 0.56, 0.32),
				}
			],
			[
				1.35,
				"ease",
				{
					"chest": Vector3(-30, 0, 0),
					"@head": Vector3(-40, 0, 0),
					"hips_at": Vector3(0, 0.04, -0.04),
					"hand": Vector3(-0.46, 1.08, 0.04),
					"blade": Vector3(-0.35, 0.92, 0.0),
					"left": Vector3(0.5, 1.06, 0.06),
				}
			],
			[
				1.5,
				"in",
				{
					"chest": Vector3(30, 0, 0),
					"@head": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, -0.16, 0.08),
					"hand": Vector3(-0.3, 0.6, 0.44),
					"blade": Vector3(0.0, -0.5, 0.86),
				}
			],
			[2.0, "out", {"chest": Vector3(22, 0, 0), "@head": Vector3(-14, 0, 0)}],
			[2.6, "ease", READY],
		],
	},
	# De costas para a entrada, cavando atrás da lasca.
	&"Waiting":
	{
		"seconds": 2.6,
		"loop": true,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.9,
				"ease",
				{
					"chest": Vector3(-20, -8, 0),
					"hand": Vector3(-0.12, 1.08, 0.06),
					"blade": Vector3(0.05, 0.75, -0.6),
					"@head": Vector3(-8, 0, 0),
				}
			],
			[
				1.12,
				"in",
				{
					"chest": Vector3(38, 4, 0),
					"spine": Vector3(8, 0, 0),
					"hips_at": Vector3(0, -0.1, 0.06),
					"hand": Vector3(-0.08, 0.56, 0.48),
					"blade": Vector3(0.05, -0.5, 0.85),
					"@head": Vector3(22, 0, 0),
				}
			],
			[1.45, "out", {"chest": Vector3(34, 2, 0), "hips_at": Vector3(0, -0.09, 0.04)}],
			[2.6, "ease", READY],
		],
	},
	&"Rise":
	{
		"seconds": 2.4,
		"keys":
		[
			[0.0, "ease", READY],
			# Ouve, levanta a cabeça e bate o cabo no chão.
			[0.45, "out", {"@head": Vector3(-10, 38, 6), "chest": Vector3(0, 14, 0)}],
			[
				1.15,
				"ease",
				{
					"@head": Vector3(-16, 0, 0),
					"chest": Vector3(-14, 0, 0),
					"hips_at": Vector3(0, 0.02, 0),
					"hand": Vector3(-0.42, 0.86, 0.2),
					"blade": Vector3(-0.15, 0.95, 0.1),
					"free": 1.0,
					"left": Vector3(0.52, 0.78, 0.2),
				}
			],
			[
				1.32,
				"in",
				{
					"chest": Vector3(12, 0, 0),
					"hand": Vector3(-0.42, 0.55, 0.26),
					"hips_at": Vector3(0, -0.07, 0),
					"@head": Vector3(-22, 0, 0),
				}
			],
			[1.9, "out", {"left": Vector3(0.5, 0.62, 0.28), "@head": Vector3(-18, 0, 5)}],
			[2.4, "ease", READY],
		],
	},
}
