class_name ShellArts
extends RefCounted
## O repertório do Linkmite e do Shelltick no chão (ArtBook diz o formato). Os dois não têm clipe:
## empinam, descem, giram e pulam por conta (ArtBody). A roda do Linkmite e o bote que gruda do
## Shelltick continuam nas táticas deles.

const LINKMITE: Dictionary = {
	"name": "linkmite",
	"power": 0.7,
	"chain": 3,
	"go_on": 0.65,
	"moves":
	{
		&"mandibles":
		{
			"strikes": [Vector4(0.45, 0.8, 1.9, 80.0)],
			"steps": [Vector3(0.32, 0.45, 0.9)],
			"stop": 1.0,
			"rear": 0.35,
			"recover": 0.6,
			"range": Vector2(0.0, 2.1),
			"weight": 1.2,
			"then": [&"double_snap", &"tail_lash"],
		},
		&"double_snap":
		{
			"strikes": [Vector4(0.36, 0.45, 1.9, 80.0), Vector4(0.7, 0.55, 1.9, 80.0)],
			"steps": [Vector3(0.24, 0.36, 0.7), Vector3(0.58, 0.7, 0.7)],
			"stop": 1.0,
			"rear": 0.22,
			"recover": 0.6,
			"range": Vector2(0.0, 2.1),
			"then": [&"tail_lash", &"shell_drop"],
		},
		&"scuttle":
		{
			"strikes": [Vector4(0.55, 0.75, 1.8, 70.0)],
			"steps": [Vector3(0.2, 0.55, 3.4)],
			"stop": 1.0,
			"rear": 0.18,
			"recover": 0.6,
			"range": Vector2(1.8, 4.2),
			"chases": true,
			"then": [&"double_snap", &"mandibles"],
		},
		&"tail_lash":
		{
			"strikes": [Vector4(0.55, 0.7, 1.9, 360.0)],
			"spin": Vector3(0.25, 0.75, 360.0),
			"recover": 0.75,
			"range": Vector2(0.0, 1.9),
			"weight": 0.6,
			"rounds": true,
			"then": [&"mandibles"],
		},
		# Empina a frente toda e deixa a casca cair.
		&"shell_drop":
		{
			"strikes": [Vector4(0.8, 1.1, 2.0, 360.0)],
			"rear": 0.85,
			"recover": 1.1,
			"range": Vector2(0.0, 2.0),
			"weight": 0.6,
			"breaks": true,
			"slams": true,
			"dust_at": 0.4,
		},
	},
}
const SHELLTICK: Dictionary = {
	"name": "shelltick",
	"power": 0.8,
	"chain": 3,
	"go_on": 0.65,
	"moves":
	{
		&"nip":
		{
			"strikes": [Vector4(0.4, 0.8, 1.4, 90.0)],
			"steps": [Vector3(0.28, 0.4, 0.6)],
			"stop": 0.7,
			"rear": 0.3,
			"recover": 0.5,
			"range": Vector2(0.0, 1.5),
			"weight": 1.2,
			"then": [&"leg_rake", &"spin_legs", &"scuttle_back"],
		},
		&"leg_rake":
		{
			"strikes":
			[
				Vector4(0.34, 0.45, 1.4, 120.0),
				Vector4(0.58, 0.45, 1.4, 120.0),
				Vector4(0.82, 0.5, 1.4, 120.0)
			],
			"steps": [Vector3(0.22, 0.34, 0.4), Vector3(0.7, 0.82, 0.4)],
			"stop": 0.7,
			"rear": 0.45,
			"recover": 0.6,
			"range": Vector2(0.0, 1.5),
			"then": [&"scuttle_back"],
		},
		&"hop_nip":
		{
			"strikes": [Vector4(0.55, 0.9, 1.3, 120.0)],
			"steps": [Vector3(0.28, 0.55, 2.2)],
			"stop": 0.6,
			"hop": 0.55,
			"recover": 0.6,
			"range": Vector2(1.0, 2.8),
			"then": [&"leg_rake", &"spin_legs"],
		},
		&"spin_legs":
		{
			"strikes": [Vector4(0.5, 0.7, 1.4, 360.0)],
			"spin": Vector3(0.2, 0.65, 360.0),
			"recover": 0.65,
			"range": Vector2(0.0, 1.4),
			"weight": 0.5,
			"rounds": true,
			"then": [&"scuttle_back"],
		},
		&"scuttle_back":
		{
			"strikes": [],
			"steps": [Vector3(0.05, 0.4, -1.8)],
			"recover": 0.5,
			"range": Vector2(0.0, 2.0),
			"weight": 0.4,
			"carry": 0.0,
			"then": [&"hop_nip"],
		},
	},
}
