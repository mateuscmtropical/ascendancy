class_name FrostmaneStates
extends RefCounted
## A Frostmane fora dos golpes (PoseClips): dormindo no ninho, o acordar, a postura quebrada e o
## uivo da segunda fase, que chama a alcateia e a névoa. Poses do Claude.

const READY: Dictionary = FrostmaneClips.READY
const ASLEEP: Dictionary = {
	"hips": Vector3(0, 0, 0),
	"chest": Vector3(6, 16, 0),
	"neck": Vector3(36, 34, 0),
	"head": Vector3(-20, 26, 10),
	"tail": Vector3(30, 40, 0),
	"hips_at": Vector3(0, -0.3, 0),
	"forefoot.L": Vector3(0.02, 0, 0.2),
	"forefoot.R": Vector3(0.02, 0, 0.12),
	"hindfoot.L": Vector3(0.06, 0, 0.16),
	"hindfoot.R": Vector3(-0.06, 0, 0.18),
}

const CLIPS: Dictionary[StringName, Dictionary] = {
	&"Waiting":
	{
		"seconds": 4.2,
		"loop": true,
		"keys":
		[
			[0.0, "ease", ASLEEP],
			[1.9, "ease", {"chest": Vector3(2, 16, 0), "hips_at": Vector3(0, -0.285, 0)}],
			[4.2, "ease", ASLEEP],
		],
	},
	&"Rise":
	{
		"seconds": 2.4,
		"keys":
		[
			[0.0, "ease", ASLEEP],
			# Só a cabeça: ela já sabia.
			[0.5, "out", {"neck": Vector3(-18, 10, 0), "head": Vector3(-4, 4, 0)}],
			[
				1.1,
				"ease",
				{
					"hips": Vector3(12, 0, 0),
					"chest": Vector3(8, 0, 0),
					"neck": Vector3(-14, 0, 0),
					"hips_at": Vector3(0, -0.1, -0.1),
					"forefoot.L": Vector3(0.05, 0, 0.18),
					"forefoot.R": Vector3(-0.05, 0, 0.18),
					"hindfoot.L": Vector3(0.03, 0, 0),
					"hindfoot.R": Vector3(-0.03, 0, 0),
					"tail": Vector3(-20, 0, 0),
				}
			],
			[
				1.7,
				"ease",
				{
					"hips": Vector3(4, 0, 0),
					"neck": Vector3(20, 0, 0),
					"head": Vector3(-20, 0, 0),
					"hips_at": Vector3(0, -0.07, 0),
				}
			],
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
					"hips": Vector3(-6, 14, 14),
					"chest": Vector3(-6, 12, 6),
					"neck": Vector3(-24, 20, 0),
					"hips_at": Vector3(0.05, -0.06, -0.14),
					"forefoot.L": Vector3(0.12, 0, -0.06),
				}
			],
			# A frente cede: o focinho no chão, ao alcance da espada.
			[
				0.6,
				"in",
				{
					"hips": Vector3(18, 0, 6),
					"chest": Vector3(10, 0, 4),
					"neck": Vector3(14, 0, 0),
					"head": Vector3(-18, 0, 16),
					"hips_at": Vector3(0, -0.14, 0.02),
					"forefoot.L": Vector3(0.12, 0, 0.2),
					"forefoot.R": Vector3(-0.1, 0, 0.14),
				}
			],
			[1.1, "ease", {"neck": Vector3(18, 12, 0), "head": Vector3(-14, 6, -12)}],
			[1.6, "ease", {"neck": Vector3(14, -10, 0), "head": Vector3(-16, -6, 12)}],
			[2.1, "ease", {"hips": Vector3(12, 0, 0), "hips_at": Vector3(0, -0.09, 0)}],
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
				0.55,
				"out",
				{
					"hips": Vector3(-20, 0, 0),
					"chest": Vector3(-4, 0, 0),
					"neck": Vector3(26, 0, 0),
					"head": Vector3(10, 0, 0),
					"tail": Vector3(20, 0, 0),
					"hips_at": Vector3(0, -0.17, -0.06),
					"hindfoot.L": Vector3(0.04, 0, 0.1),
					"hindfoot.R": Vector3(-0.04, 0, 0.1),
				}
			],
			[
				0.98,
				"ease",
				{
					"neck": Vector3(-24, 0, 0),
					"head": Vector3(-13, 0, 0),
					"hips": Vector3(-4, 0, 0),
					"hips_at": Vector3(0, -0.045, 0),
					"jaw": Vector3(15, 0, 0)
				}
			],
			[
				1.4,
				"out",
				{
					"neck": Vector3(-33, 0, 0),
					"head": Vector3(-23, 0, 0),
					"jaw": Vector3(29, 0, 0),
					"tail_tip": Vector3(10, 14, 0)
				}
			],
			[1.75, "ease", {"jaw": Vector3(21, 0, 0)}],
			[
				2.1,
				"line",
				{"neck": Vector3(-31, 4, 0), "head": Vector3(-22, 0, 4), "jaw": Vector3(25, 0, 0)}
			],
			[2.6, "ease", READY],
		],
	},
}
