class_name ArmorArts
extends RefCounted
## O repertório da armadura viva, por classe (ArmorTactics; ArtBook diz o formato). O guerreiro bate
## com medida e pesa no fim; o assassino emenda estocadas e some; o arqueiro e a maga variam o tiro
## e pulam para trás de quem chega. Clipes do herói, com o segundo em que acertam (MoveTimes).

const WARRIOR: Dictionary = {
	"name": "living_armor",
	"power": 0.6,
	"chain": 3,
	"go_on": 0.7,
	"moves":
	{
		&"windup_cut":
		{
			"clips": [["links/Falling_Backhand", 11.0 / 30.0]],
			"strikes": [Vector4(0.55, 0.7, 2.8, 110.0)],
			"steps": [Vector3(0.4, 0.55, 0.7)],
			"stop": 1.5,
			"recover": 0.75,
			"range": Vector2(0.0, 2.8),
			"then": [&"return_cut", &"rim_punch"],
		},
		&"measured_cuts":
		{
			"clips": [["melee/Slash_Diagonal", 0.27], ["melee/Chop_High", 10.0 / 30.0]],
			"strikes": [Vector4(0.45, 0.5, 2.7, 120.0), Vector4(1.05, 0.7, 2.7, 80.0)],
			"steps": [Vector3(0.32, 0.45, 0.8), Vector3(0.88, 1.05, 0.9)],
			"stop": 1.5,
			"recover": 0.8,
			"range": Vector2(0.0, 2.8),
			"weight": 1.2,
			"holds": true,
			"then": [&"rim_punch", &"long_thrust"],
		},
		&"return_cut":
		{
			"clips": [["links/Turning_Cut", 13.0 / 30.0]],
			"strikes": [Vector4(0.4, 0.55, 2.7, 150.0)],
			"steps": [Vector3(0.28, 0.4, 0.6)],
			"stop": 1.5,
			"spin": Vector3(0.06, 0.42, 360.0),
			"recover": 0.75,
			"range": Vector2(0.0, 2.8),
			"weight": 0.8,
			"rounds": true,
			"then": [&"long_thrust", &"statue_blow", &"rim_punch"],
		},
		&"rim_punch":
		{
			"clips": [["melee/Punch_Shield_2", 0.3]],
			"strikes": [Vector4(0.42, 0.45, 2.2, 80.0)],
			"steps": [Vector3(0.28, 0.42, 0.9)],
			"stop": 1.2,
			"recover": 0.7,
			"range": Vector2(0.0, 2.4),
			"weight": 0.8,
			"breaks": true,
			"then": [&"return_cut", &"statue_blow"],
		},
		&"long_thrust":
		{
			"clips": [["links/Driving_Thrust", 11.0 / 30.0]],
			"strikes": [Vector4(0.6, 0.8, 3.0, 40.0)],
			"steps": [Vector3(0.4, 0.6, 3.0)],
			"stop": 1.8,
			"recover": 0.9,
			"range": Vector2(1.6, 5.0),
			"holds": true,
			"chases": true,
			"then": [&"return_cut"],
		},
		# Corre com o peso todo do ferro.
		&"iron_rush":
		{
			"clips": [["melee/Run_Slash", 0.4]],
			"strikes": [Vector4(0.75, 0.85, 2.6, 110.0)],
			"steps": [Vector3(0.25, 0.75, 4.6)],
			"stop": 1.5,
			"recover": 1.0,
			"range": Vector2(3.2, 6.4),
			"weight": 0.8,
			"chases": true,
			"then": [&"rim_punch"],
		},
		&"statue_blow":
		{
			"heavy": true,
			"clips": [["melee/Heavy_Slash", 1.0]],
			"strikes": [Vector4(0.95, 1.15, 2.8, 80.0)],
			"steps": [Vector3(0.75, 0.95, 1.0)],
			"stop": 1.5,
			"recover": 1.2,
			"range": Vector2(0.0, 3.0),
			"weight": 0.7,
			"breaks": true,
			"holds": true,
			"slams": true,
		},
	},
}
const ASSASSIN: Dictionary = {
	"name": "armor_assassin",
	"power": 0.6,
	"chain": 4,
	"go_on": 0.8,
	"moves":
	{
		&"twin_stab":
		{
			"clips": [["melee/Stab_Quick_Free", 0.2], ["melee/Thrust_Free", 8.0 / 30.0]],
			"strikes": [Vector4(0.3, 0.45, 2.2, 70.0), Vector4(0.56, 0.45, 2.2, 70.0)],
			"steps": [Vector3(0.18, 0.3, 0.9), Vector3(0.46, 0.56, 0.6)],
			"stop": 1.1,
			"recover": 0.5,
			"range": Vector2(0.0, 2.4),
			"weight": 1.3,
			"then": [&"slice", &"spin_cut", &"slip_away"],
		},
		&"slice":
		{
			"clips": [["links/Snap_Up_Free", 6.0 / 30.0]],
			"strikes": [Vector4(0.3, 0.5, 2.2, 130.0)],
			"steps": [Vector3(0.18, 0.3, 0.7)],
			"stop": 1.1,
			"recover": 0.5,
			"range": Vector2(0.0, 2.3),
			"then": [&"twin_stab", &"heart_seeker", &"slip_away"],
		},
		&"spin_cut":
		{
			"clips": [["links/Turning_Cut_Free", 13.0 / 30.0]],
			"strikes": [Vector4(0.4, 0.6, 2.2, 360.0)],
			"spin": Vector3(0.06, 0.42, 360.0),
			"recover": 0.6,
			"range": Vector2(0.0, 2.2),
			"weight": 0.6,
			"rounds": true,
			"then": [&"twin_stab", &"slip_away"],
		},
		&"dash_stab":
		{
			"clips": [["links/Driving_Thrust_Free", 11.0 / 30.0]],
			"strikes": [Vector4(0.42, 0.8, 2.3, 50.0)],
			"steps": [Vector3(0.22, 0.42, 4.6)],
			"stop": 1.3,
			"recover": 0.6,
			"range": Vector2(1.8, 5.6),
			"chases": true,
			"then": [&"slice", &"twin_stab"],
		},
		# A adaga erguida para as costas.
		&"heart_seeker":
		{
			"heavy": true,
			"clips": [["melee/Heavy_Thrust_Free", 1.0]],
			"strikes": [Vector4(0.75, 1.2, 2.3, 60.0)],
			"steps": [Vector3(0.58, 0.75, 1.4)],
			"stop": 1.2,
			"recover": 0.9,
			"range": Vector2(0.0, 2.8),
			"weight": 0.7,
			"holds": true,
		},
		&"slip_away":
		{
			"clips": [["melee/Dodge_Backward", 0.2]],
			"strikes": [],
			"steps": [Vector3(0.05, 0.3, -3.2)],
			"recover": 0.4,
			"range": Vector2(0.0, 3.0),
			"weight": 0.25,
			"carry": 0.0,
			"then": [&"dash_stab"],
		},
	},
}
## De onde sai o tiro, no osso da mão: a ponta da besta, a cabeça do cajado e a palma esquerda.
const BOLT_LEAVES: Array = ["hand_r", Vector3(-0.02, 0.68, 0.14)]
const ORB_LEAVES: Array = ["hand_r", Vector3(-0.02, -1.08, 0.0)]
const PALM_LEAVES: Array = ["hand_l", Vector3(0.0, 0.16, 0.0)]
const CROSSBOW: Dictionary = {
	"name": "armor_archer",
	"power": 0.7,
	"rest": 2.0,
	"chain": 3,
	"baked": "crossbow",
	"moves":
	{
		&"bolt":
		{
			"clip": &"bolt_shot",
			"leaves": BOLT_LEAVES,
			"strikes": [Vector4(0.4, 1.0, 0.0, 0.0)],
			"recover": 0.6,
			"range": Vector2(5.0, 25.0),
			"weight": 1.2,
			"shoots": 1,
			"then": [&"quick_bolt", &"three_bolts"],
		},
		&"quick_bolt":
		{
			"clip": &"hip_shot",
			"leaves": BOLT_LEAVES,
			"strikes": [Vector4(0.28, 0.7, 0.0, 0.0)],
			"recover": 0.5,
			"range": Vector2(4.0, 25.0),
			"weight": 0.5,
			"shoots": 1,
			"then": [&"quick_bolt", &"three_bolts"],
		},
		&"three_bolts":
		{
			"clip": &"fan_shot",
			"leaves": BOLT_LEAVES,
			"strikes": [Vector4(0.65, 0.6, 0.0, 0.0)],
			"recover": 0.9,
			"range": Vector2(4.0, 16.0),
			"weight": 0.7,
			"shoots": 3,
		},
		&"step_bolt":
		{
			"clip": &"leap_shot",
			"leaves": BOLT_LEAVES,
			"strikes": [Vector4(0.45, 0.8, 0.0, 0.0)],
			"steps": [Vector3(0.05, 0.32, -3.4)],
			"recover": 0.5,
			"range": Vector2(0.0, 9.0),
			"weight": 0.8,
			"shoots": 1,
			"then": [&"quick_bolt", &"step_bolt"],
		},
		&"stock_kick":
		{
			"clips": [["combat/Kick_Front", 0.36]],
			"strikes": [Vector4(0.45, 0.6, 2.3, 80.0)],
			"recover": 0.6,
			"range": Vector2(0.0, 2.4),
			"weight": 1.6,
			"breaks": true,
			"then": [&"step_bolt"],
		},
	},
}
const MAGE: Dictionary = {
	"name": "armor_mage",
	"power": 0.7,
	"rest": 2.2,
	"chain": 3,
	"baked": "staff",
	"moves":
	{
		&"orb":
		{
			"clip": &"orb_throw",
			"leaves": ORB_LEAVES,
			"strikes": [Vector4(0.5, 1.0, 0.0, 0.0)],
			"recover": 0.7,
			"range": Vector2(3.0, 20.0),
			"weight": 1.2,
			"shoots": 1,
			"then": [&"second_orb", &"palm_orb", &"orb_fan"],
		},
		&"second_orb":
		{
			"clip": &"orb_backhand",
			"leaves": ORB_LEAVES,
			"strikes": [Vector4(0.34, 0.7, 0.0, 0.0)],
			"recover": 0.6,
			"range": Vector2(3.0, 20.0),
			"weight": 0.2,
			"shoots": 1,
			"then": [&"palm_orb"],
		},
		# A mesma, com a outra mão: as duas se alternam.
		&"palm_orb":
		{
			"clip": &"orb_palm",
			"leaves": PALM_LEAVES,
			"strikes": [Vector4(0.34, 0.7, 0.0, 0.0)],
			"recover": 0.6,
			"range": Vector2(3.0, 20.0),
			"weight": 0.2,
			"shoots": 1,
			"then": [&"second_orb"],
		},
		&"orb_fan":
		{
			"clip": &"orb_fan",
			"leaves": ORB_LEAVES,
			"strikes": [Vector4(0.85, 0.65, 0.0, 0.0)],
			"recover": 1.0,
			"range": Vector2(3.0, 16.0),
			"weight": 0.7,
			"shoots": 3,
		},
		&"staff_sweep":
		{
			"clips": [["melee/Smash_Side_Free", 0.367], ["melee/Chop_High_Free", 0.333]],
			"strikes": [Vector4(0.45, 0.5, 2.6, 150.0), Vector4(0.95, 0.6, 2.6, 80.0)],
			"steps": [Vector3(0.32, 0.45, 0.6)],
			"stop": 1.4,
			"recover": 0.8,
			"range": Vector2(0.0, 2.6),
			"weight": 1.6,
			"rounds": true,
			"then": [&"blink_back"],
		},
		&"blink_back":
		{
			"clips": [["melee/Dodge_Backward", 0.2]],
			"strikes": [],
			"steps": [Vector3(0.05, 0.3, -4.0)],
			"recover": 0.4,
			"range": Vector2(0.0, 5.0),
			"weight": 0.5,
			"carry": 0.0,
			"then": [&"second_orb", &"palm_orb", &"orb_fan"],
		},
	},
}
