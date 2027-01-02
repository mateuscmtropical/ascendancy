class_name MireFeats
extends RefCounted
## O Mire que muda de forma para alcançar (PoseClips): o mergulho rente ao chão, com o bote por
## baixo, e a bocada que suga antes de morder. Poses do Claude.

const READY: Dictionary = MireClips.READY

const CLIPS: Dictionary[StringName, Dictionary] = {
	&"sink":
	{
		"seconds": 2.89,
		"keys":
		[
			[0.0, "ease", READY],
			# Sobe e desaba: vira poça.
			[
				0.3,
				"out",
				{
					"swell": Vector3(0.88, 1.22, 0.88),
					"hips": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, 0.03, 0),
					"chest": Vector3(-6, 0, 0),
					"head": Vector3(-16, 0, 0),
					"hand.L": Vector3(0.24, 0.94, 0.06),
					"hand.R": Vector3(-0.24, 0.94, 0.06)
				}
			],
			[
				0.6,
				"in",
				{
					"swell": Vector3(1.62, 0.2, 1.56),
					"hips": Vector3(20, 0, 0),
					"hips_at": Vector3(0, -0.16, 0),
					"chest": Vector3(20, 0, 0),
					"head": Vector3(0, 0, 0),
					"hand.L": Vector3(0.6, 0.5, 0.2),
					"hand.R": Vector3(-0.6, 0.5, 0.2),
					"foot.L": Vector3(0.1, 0, 0),
					"foot.R": Vector3(-0.1, 0, 0)
				}
			],
			# Corre comprido, as espadas de fora.
			[0.8, "ease", {"swell": Vector3(1.1, 0.26, 1.6)}],
			[1.1, "ease", {"swell": Vector3(1.24, 0.2, 1.7)}],
			[1.4, "ease", {"swell": Vector3(1.1, 0.26, 1.6)}],
			[1.68, "out", {"swell": Vector3(1.5, 0.14, 1.5)}],
			# Ferve debaixo do herói.
			[1.95, "ease", {"swell": Vector3(1.36, 0.22, 1.36)}],
			[2.15, "ease", {"swell": Vector3(1.52, 0.15, 1.52)}],
			[2.32, "ease", {"swell": Vector3(1.16, 0.12, 1.16)}],
			[
				2.45,
				"in",
				{
					"swell": Vector3(0.8, 1.62, 0.8),
					"hips": Vector3(-6, 0, 0),
					"hips_at": Vector3(0, 0.06, 0),
					"chest": Vector3(-8, 0, 0),
					"head": Vector3(-22, 0, 0),
					"hand.L": Vector3(0.22, 1.02, 0.06),
					"hand.R": Vector3(-0.22, 1.02, 0.06),
					"foot.L": Vector3(0.02, 0, 0),
					"foot.R": Vector3(-0.02, 0, 0)
				}
			],
			[2.7, "ease", {"swell": Vector3(1, 1.3, 1)}],
			[2.89, "ease", READY],
		],
	},
	&"deep_gulp":
	{
		"seconds": 2.19,
		"keys":
		[
			[0.0, "ease", READY],
			# Abre a boca para o alto e puxa o ar.
			[
				0.4,
				"out",
				{
					"swell": Vector3(0.94, 1.12, 0.94),
					"hips": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0, -0.05),
					"chest": Vector3(-14, 0, 0),
					"head": Vector3(-32, 0, 0),
					"hand.L": Vector3(0.62, 0.84, 0.08),
					"hand.R": Vector3(-0.62, 0.84, 0.08)
				}
			],
			[0.75, "ease", {"swell": Vector3(1.18, 1.08, 1.14)}],
			[0.9, "line", {"swell": Vector3(1.22, 1.12, 1.18), "head": Vector3(-36, 4, 0)}],
			[1.05, "line", {"swell": Vector3(1.27, 1.1, 1.22), "head": Vector3(-34, -4, 0)}],
			[1.2, "line", {"swell": Vector3(1.3, 1.15, 1.25), "head": Vector3(-37, 4, 0)}],
			[1.45, "ease", {"swell": Vector3(1.34, 1.14, 1.28), "head": Vector3(-34, 0, 0)}],
			[
				1.58,
				"ease",
				{
					"swell": Vector3(1.2, 1.2, 1.1),
					"hips": Vector3(-18, 0, 0),
					"hips_at": Vector3(0, 0, -0.14),
					"chest": Vector3(-18, 0, 0)
				}
			],
			[
				1.75,
				"in",
				{
					"swell": Vector3(0.98, 0.86, 1.4),
					"hips": Vector3(40, 0, 0),
					"hips_at": Vector3(0, -0.07, 0.22),
					"chest": Vector3(24, 0, 0),
					"head": Vector3(14, 0, 0),
					"hand.L": Vector3(0.28, 0.5, 0.62),
					"hand.R": Vector3(-0.28, 0.5, 0.62),
					"foot.L": Vector3(0.05, 0, 0.14),
					"foot.R": Vector3(-0.05, 0, 0.14)
				}
			],
			[
				1.95,
				"out",
				{
					"swell": Vector3(1.3, 0.8, 1.3),
					"hips": Vector3(30, 0, 0),
					"hips_at": Vector3(0, -0.1, 0.16)
				}
			],
			[2.19, "ease", READY],
		],
	},
}
