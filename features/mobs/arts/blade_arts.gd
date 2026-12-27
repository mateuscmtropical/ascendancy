class_name BladeArts
extends RefCounted
## O repertório do bandido, do líder dos bandidos e do espantalho (ArtBook diz o formato), que têm o
## corpo do herói: os clipes são os dele, cada um com o segundo em que acerta (MoveTimes), em ordens
## que ele não usa.

const BANDIT: Dictionary = {
	"name": "bandit",
	"power": 0.45,
	"chain": 3,
	"moves":
	{
		&"windup_cut":
		{
			"clips": [["links/Backhand_Fall", 8.0 / 30.0]],
			"strikes": [Vector4(0.45, 0.7, 2.5, 110.0)],
			"steps": [Vector3(0.3, 0.45, 0.8)],
			"stop": 1.3,
			"recover": 0.6,
			"range": Vector2(0.0, 2.6),
			"then": [&"cross_cuts", &"buckler_punch", &"dodge_back"],
		},
		&"cross_cuts":
		{
			"clips": [["links/Snap_Down", 6.5 / 30.0], ["links/Snap_Up", 6.0 / 30.0]],
			"strikes": [Vector4(0.34, 0.5, 2.4, 120.0), Vector4(0.68, 0.5, 2.4, 130.0)],
			"steps": [Vector3(0.22, 0.34, 0.7), Vector3(0.56, 0.68, 0.7)],
			"stop": 1.3,
			"recover": 0.6,
			"range": Vector2(0.0, 2.5),
			"weight": 1.3,
			"then": [&"rising_cut", &"buckler_punch", &"kick", &"dodge_back"],
		},
		&"rising_cut":
		{
			"clips": [["melee/Slash_Rising", 0.4]],
			"strikes": [Vector4(0.4, 0.65, 2.4, 90.0)],
			"steps": [Vector3(0.26, 0.4, 0.9)],
			"stop": 1.3,
			"recover": 0.65,
			"range": Vector2(0.0, 2.5),
			"weight": 0.7,
			"then": [&"heavy_cut", &"kick", &"dodge_back"],
		},
		&"buckler_punch":
		{
			"clips": [["melee/Punch_Shield_1", 0.24]],
			"strikes": [Vector4(0.34, 0.4, 2.0, 80.0)],
			"steps": [Vector3(0.22, 0.34, 0.9)],
			"stop": 1.0,
			"recover": 0.55,
			"range": Vector2(0.0, 2.2),
			"weight": 0.7,
			"breaks": true,
			"then": [&"rising_cut", &"cross_cuts"],
		},
		&"kick":
		{
			"clips": [["combat/Kick_Front", 0.36]],
			"strikes": [Vector4(0.42, 0.45, 2.2, 70.0)],
			"recover": 0.6,
			"range": Vector2(0.0, 2.2),
			"weight": 0.6,
			"breaks": true,
			"then": [&"lunge", &"running_cut"],
		},
		&"lunge":
		{
			"clips": [["links/Driving_Thrust", 11.0 / 30.0]],
			"strikes": [Vector4(0.5, 0.8, 2.5, 45.0)],
			"steps": [Vector3(0.3, 0.5, 3.8)],
			"stop": 1.6,
			"recover": 0.75,
			"range": Vector2(2.0, 5.2),
			"chases": true,
			"then": [&"cross_cuts", &"dodge_back"],
		},
		&"running_cut":
		{
			"clips": [["melee/Run_Slash", 0.4]],
			"strikes": [Vector4(0.55, 0.75, 2.4, 110.0)],
			"steps": [Vector3(0.18, 0.55, 5.0)],
			"stop": 1.4,
			"recover": 0.75,
			"range": Vector2(3.0, 6.8),
			"chases": true,
			"then": [&"cross_cuts", &"kick"],
		},
		&"roll_cut":
		{
			"clips": [["melee/Roll_Slash", 0.267]],
			"strikes": [Vector4(0.45, 0.65, 2.2, 140.0)],
			"steps": [Vector3(0.1, 0.45, 3.2)],
			"stop": 1.2,
			"recover": 0.65,
			"range": Vector2(1.6, 4.4),
			"weight": 0.7,
			"rounds": true,
			"then": [&"rising_cut", &"windup_cut"],
		},
		&"heavy_cut":
		{
			"heavy": true,
			"clips": [["melee/Heavy_Slash", 1.0]],
			"strikes": [Vector4(0.8, 1.05, 2.5, 90.0)],
			"steps": [Vector3(0.6, 0.8, 1.2)],
			"stop": 1.4,
			"recover": 0.9,
			"range": Vector2(0.0, 3.0),
			"weight": 0.7,
			"breaks": true,
		},
		&"dodge_back":
		{
			"clips": [["melee/Dodge_Backward", 0.2]],
			"strikes": [],
			"steps": [Vector3(0.05, 0.34, -2.6)],
			"recover": 0.45,
			"range": Vector2(0.0, 3.0),
			"weight": 0.3,
			"carry": 0.0,
			"then": [&"lunge", &"running_cut"],
		},
	},
}
const CHIEF: Dictionary = {
	"name": "bandit_chief",
	"power": 0.6,
	"chain": 4,
	"go_on": 0.7,
	"moves":
	{
		&"windup_cut":
		{
			"clips": [["links/Backhand_Fall_Free", 8.0 / 30.0]],
			"strikes": [Vector4(0.5, 0.65, 2.6, 110.0)],
			"steps": [Vector3(0.34, 0.5, 0.9)],
			"stop": 1.4,
			"recover": 0.6,
			"range": Vector2(0.0, 2.7),
			"then": [&"axe_pair", &"side_kick"],
		},
		&"axe_pair":
		{
			"clips": [["melee/Slash_Diagonal_Free", 0.27], ["links/Round_Cut_Free", 10.0 / 30.0]],
			"strikes": [Vector4(0.38, 0.5, 2.6, 120.0), Vector4(0.84, 0.6, 2.6, 140.0)],
			"steps": [Vector3(0.24, 0.38, 0.8), Vector3(0.68, 0.84, 0.9)],
			"stop": 1.4,
			"recover": 0.7,
			"range": Vector2(0.0, 2.7),
			"weight": 1.3,
			"then": [&"high_chop", &"side_kick", &"round_house"],
		},
		&"high_chop":
		{
			"clips": [["melee/Chop_High_Free", 0.333]],
			"strikes": [Vector4(0.5, 0.8, 2.6, 70.0)],
			"steps": [Vector3(0.34, 0.5, 1.0)],
			"stop": 1.4,
			"recover": 0.75,
			"range": Vector2(0.0, 2.7),
			"holds": true,
			"slams": true,
			"then": [&"axe_pair", &"ground_split"],
		},
		&"side_kick":
		{
			"clips": [["combat/Kick_Side", 0.4]],
			"strikes": [Vector4(0.44, 0.5, 2.4, 70.0)],
			"steps": [Vector3(0.3, 0.44, 0.8)],
			"stop": 1.4,
			"recover": 0.6,
			"range": Vector2(0.0, 2.5),
			"weight": 0.7,
			"breaks": true,
			"then": [&"leap_chop", &"running_axe"],
		},
		&"round_house":
		{
			"clips": [["combat/Kick_Roundhouse", 0.35]],
			"strikes": [Vector4(0.45, 0.6, 2.4, 360.0)],
			"recover": 0.7,
			"range": Vector2(0.0, 2.3),
			"weight": 0.5,
			"rounds": true,
			"then": [&"axe_pair", &"high_chop"],
		},
		&"running_axe":
		{
			"clips": [["melee/Run_Slash_Free", 0.4]],
			"strikes": [Vector4(0.55, 0.8, 2.5, 110.0)],
			"steps": [Vector3(0.18, 0.55, 5.4)],
			"stop": 1.5,
			"recover": 0.8,
			"range": Vector2(3.0, 7.2),
			"chases": true,
			"then": [&"axe_pair", &"round_house"],
		},
		&"leap_chop":
		{
			"clips": [["melee/Jump_Chop_Free", 0.73, 0.12]],
			"strikes": [Vector4(0.75, 0.95, 2.4, 100.0)],
			"steps": [Vector3(0.28, 0.75, 6.0)],
			"stop": 1.4,
			"hop": 1.2,
			"recover": 1.0,
			"range": Vector2(2.8, 7.4),
			"chases": true,
			"slams": true,
			"then": [&"axe_pair"],
		},
		# O mais pesado dele: a terra salta em volta.
		&"ground_split":
		{
			"clips": [["melee/Heavy_Smash_Free", 1.0, 0.1]],
			"strikes": [Vector4(0.95, 1.15, 2.7, 360.0)],
			"recover": 1.3,
			"range": Vector2(0.0, 2.8),
			"weight": 0.5,
			"breaks": true,
			"slams": true,
		},
	},
}
## Duas foices: os golpes de duas armas do herói, aos trancos.
const THRESHER: Dictionary = {
	"name": "thresher",
	"power": 0.55,
	"chain": 4,
	"go_on": 0.75,
	"moves":
	{
		&"scratch":
		{
			"clips": [["melee/Twin_Sweep", 0.333]],
			"strikes": [Vector4(0.5, 0.6, 2.4, 110.0)],
			"steps": [Vector3(0.36, 0.5, 0.8)],
			"stop": 1.3,
			"recover": 0.6,
			"range": Vector2(0.0, 2.5),
			"then": [&"reap", &"scissor"],
		},
		&"reap":
		{
			"clips": [["melee/Twin_Sweep", 0.333], ["melee/Twin_Return", 0.3]],
			"strikes": [Vector4(0.42, 0.45, 2.5, 150.0), Vector4(0.84, 0.5, 2.5, 150.0)],
			"steps": [Vector3(0.28, 0.42, 0.8), Vector3(0.7, 0.84, 0.8)],
			"stop": 1.3,
			"recover": 0.65,
			"range": Vector2(0.0, 2.5),
			"weight": 1.3,
			"then": [&"cross_reap", &"scissor", &"harvest"],
		},
		&"scissor":
		{
			"clips": [["melee/Twin_Scissor", 0.233], ["melee/Twin_Open", 0.233]],
			"strikes": [Vector4(0.32, 0.4, 2.3, 90.0), Vector4(0.62, 0.45, 2.3, 170.0)],
			"steps": [Vector3(0.2, 0.32, 0.6)],
			"stop": 1.2,
			"recover": 0.6,
			"range": Vector2(0.0, 2.4),
			"then": [&"cross_reap", &"straw_lunge"],
		},
		&"cross_reap":
		{
			"clips": [["melee/Twin_Cross", 0.45]],
			"strikes": [Vector4(0.5, 0.7, 2.4, 100.0)],
			"steps": [Vector3(0.34, 0.5, 1.0)],
			"stop": 1.3,
			"recover": 0.7,
			"range": Vector2(0.0, 2.5),
			"weight": 0.8,
			"holds": true,
			"then": [&"whirl", &"reap"],
		},
		&"straw_lunge":
		{
			"clips": [["melee/Twin_Lunge", 0.4]],
			"strikes": [Vector4(0.5, 0.75, 2.4, 60.0)],
			"steps": [Vector3(0.28, 0.5, 4.6)],
			"stop": 1.5,
			"recover": 0.7,
			"range": Vector2(1.8, 5.8),
			"chases": true,
			"then": [&"scissor", &"reap"],
		},
		&"whirl":
		{
			"clips": [["melee/Twin_Roll_Cut", 0.267]],
			"strikes": [Vector4(0.42, 0.6, 2.4, 360.0)],
			"spin": Vector3(0.08, 0.44, 360.0),
			"recover": 0.75,
			"range": Vector2(0.0, 2.3),
			"weight": 0.6,
			"rounds": true,
			"then": [&"straw_lunge", &"harvest"],
		},
		&"harvest":
		{
			"clips": [["melee/Twin_Heavy_Cut", 1.0, 0.15]],
			"strikes": [Vector4(0.85, 1.15, 2.6, 160.0)],
			"steps": [Vector3(0.65, 0.85, 1.2)],
			"stop": 1.4,
			"recover": 1.1,
			"range": Vector2(0.0, 2.8),
			"weight": 0.6,
			"breaks": true,
			"holds": true,
		},
	},
}
