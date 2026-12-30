class_name MireStates
extends RefCounted
## O Mire fora dos golpes (PoseClips): à espera ele é só uma poça no meio do salão; levanta-se
## inteiro quando o herói chega. Poses do Claude.

const READY: Dictionary = MireClips.READY
const PUDDLE: Dictionary = {
	"swell": Vector3(1.75, 0.2, 1.7),
	"hips": Vector3(20, 0, 0),
	"hips_at": Vector3(0, -0.16, 0),
	"chest": Vector3(20, 0, 0),
	"head": Vector3(0, 0, 0),
	"hand.L": Vector3(0.6, 0.5, 0.2),
	"hand.R": Vector3(-0.6, 0.5, 0.2),
	"foot.L": Vector3(0.1, 0, 0),
	"foot.R": Vector3(-0.1, 0, 0)
}

const CLIPS: Dictionary[StringName, Dictionary] = {
	&"Waiting":
	{
		"seconds": 4.0,
		"loop": true,
		"keys":
		[
			[0.0, "ease", PUDDLE],
			[1.8, "ease", {"swell": Vector3(1.68, 0.25, 1.64)}],
			[4.0, "ease", PUDDLE],
		],
	},
	&"Rise":
	{
		"seconds": 2.4,
		"keys":
		[
			[0.0, "ease", PUDDLE],
			[0.5, "out", {"swell": Vector3(1.5, 0.34, 1.46)}],
			# A poça se levanta inteira.
			[
				1.15,
				"ease",
				{
					"swell": Vector3(0.74, 1.42, 0.74),
					"hips": Vector3(0, 0, 0),
					"hips_at": Vector3(0, 0.02, 0),
					"chest": Vector3(-6, 0, 0),
					"head": Vector3(-20, 0, 0),
					"hand.L": Vector3(0.3, 0.96, 0.1),
					"hand.R": Vector3(-0.3, 0.96, 0.1),
					"foot.L": Vector3(0.03, 0, 0.03),
					"foot.R": Vector3(-0.03, 0, -0.02)
				}
			],
			[
				1.5,
				"out",
				{
					"swell": Vector3(1.22, 0.8, 1.22),
					"hips": Vector3(8, 0, 0),
					"hips_at": Vector3(0, -0.08, 0),
					"chest": Vector3(10, 0, 0),
					"head": Vector3(0, 0, 0),
					"hand.L": Vector3(0.5, 0.5, 0.3),
					"hand.R": Vector3(-0.5, 0.5, 0.3)
				}
			],
			[1.8, "ease", {"swell": Vector3(0.94, 1.08, 0.94)}],
			[2.4, "ease", READY],
		],
	},
	&"Broken":
	{
		"seconds": 2.6,
		"keys":
		[
			[0.0, "ease", READY],
			[
				0.2,
				"out",
				{
					"swell": Vector3(0.9, 1.12, 0.9),
					"hips": Vector3(-14, 0, 8),
					"hips_at": Vector3(0, 0, -0.1),
					"chest": Vector3(-10, 0, 0),
					"head": Vector3(-20, 0, 0),
					"hand.L": Vector3(0.56, 0.7, -0.1),
					"hand.R": Vector3(-0.56, 0.7, -0.1)
				}
			],
			# Desaba, o miolo à mostra.
			[
				0.6,
				"in",
				{
					"swell": Vector3(1.4, 0.52, 1.36),
					"hips": Vector3(24, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.04),
					"chest": Vector3(26, 0, 0),
					"head": Vector3(20, 0, 0),
					"hand.L": Vector3(0.56, 0.4, 0.3),
					"hand.R": Vector3(-0.56, 0.4, 0.3)
				}
			],
			[1.1, "ease", {"swell": Vector3(1.48, 0.46, 1.44)}],
			[1.6, "ease", {"swell": Vector3(1.38, 0.54, 1.36)}],
			[2.05, "ease", {"swell": Vector3(1.46, 0.48, 1.42)}],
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
					"swell": Vector3(1.2, 0.74, 1.2),
					"hips": Vector3(14, 0, 0),
					"hips_at": Vector3(0, -0.1, 0),
					"chest": Vector3(20, 0, 0),
					"head": Vector3(24, 0, 0),
					"hand.L": Vector3(0.3, 0.4, 0.2),
					"hand.R": Vector3(-0.3, 0.4, 0.2)
				}
			],
			# Incha até rasgar: dele saem dois.
			[
				1.35,
				"ease",
				{
					"swell": Vector3(1.36, 1.26, 1.36),
					"hips": Vector3(-10, 0, 0),
					"hips_at": Vector3(0, 0.03, 0),
					"chest": Vector3(-14, 0, 0),
					"head": Vector3(-26, 0, 0),
					"hand.L": Vector3(0.6, 0.96, 0.1),
					"hand.R": Vector3(-0.6, 0.96, 0.1)
				}
			],
			[
				1.5,
				"in",
				{
					"swell": Vector3(1.3, 0.62, 1.3),
					"hips": Vector3(20, 0, 0),
					"hips_at": Vector3(0, -0.13, 0.04),
					"chest": Vector3(20, 0, 0),
					"head": Vector3(-8, 0, 0),
					"hand.L": Vector3(0.6, 0.36, 0.4),
					"hand.R": Vector3(-0.6, 0.36, 0.4)
				}
			],
			[1.9, "ease", {"swell": Vector3(1.02, 0.98, 1.02)}],
			[2.6, "ease", READY],
		],
	},
}
