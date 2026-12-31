class_name VarricMoves
extends RefCounted
## Os golpes do Varric, o capitão dos bandidos (BossCatalog mini_east, os campos são os de lá), nos
## clipes de espada do herói. É o chefe que luta como gente e trapaceia: o terceiro corte chega
## tarde de propósito, o chute emenda na estocada, os barris vêm do depósito dele, e na segunda fase
## ele some na fumaça e reaparece pelas costas (BossVeil). Números do Claude.

## Darriwil, 69–73 e 110–114 s. Passa raspando depois do giro e recolhe rápido na sequência.
const MOVES: Dictionary[StringName, Dictionary] = {
	&"quick_cuts":
	{
		"motion_timing": Vector3(0.075, 0.095, 0.67),
		"strikes":
		[
			Vector4(0.7, 28.0, 2.7, 130.0),
			Vector4(1.15, 30.0, 2.7, 130.0),
			Vector4(2.1, 44.0, 2.9, 120.0)
		],
		"steps": [Vector3(0.55, 0.7, 0.9), Vector3(1.0, 1.15, 0.9), Vector3(1.9, 2.1, 1.4)],
		"recover": 1.4,
		"range": Vector2(0.0, 3.2),
		"then":
		{
			1: [&"dust_kick", &"side_step", &"heel_spin"],
			2: [&"dust_kick", &"side_step", &"heel_spin", &"roll_cut"]
		},
		"link": 0.15,
	},
	&"dust_kick":
	{
		"strikes": [Vector4(0.7, 20.0, 2.3, 70.0)],
		"recover": 1.0,
		"range": Vector2(0.0, 2.6),
		"then":
		{1: [&"long_lunge", &"stab_flurry"], 2: [&"long_lunge", &"stab_flurry", &"roll_cut"]},
		"link": 0.15,
		"breaks": true,
	},
	&"long_lunge":
	{
		"motion_timing": Vector3(0.115, 0.125, 0.71),
		"strikes": [Vector4(1.0, 44.0, 3.0, 36.0)],
		"steps": [Vector3(0.78, 1.0, 6.5)],
		"recover": 1.6,
		"range": Vector2(3.0, 8.5),
		"punishes": true,
		"then":
		{1: [&"quick_cuts", &"heel_spin"], 2: [&"quick_cuts", &"heel_spin", &"stab_flurry"]},
		"link": 0.25,
		"chases": true,
	},
	&"running_cut":
	{
		"strikes": [Vector4(0.9, 42.0, 2.8, 90.0)],
		"steps": [Vector3(0.6, 0.9, 5.0)],
		"recover": 1.4,
		"range": Vector2(3.0, 7.0),
		"then":
		{1: [&"stab_flurry", &"dust_kick"], 2: [&"stab_flurry", &"heel_spin", &"dust_kick"]},
		"link": 0.2,
		"chases": true,
	},
	# O barril fere pelo estouro (PowderKeg) e volta com um golpe.
	&"powder_throw":
	{
		"strikes": [Vector4(1.0, 0.0, 0.0, 0.0)],
		"recover": 1.2,
		"range": Vector2(5.5, 16.0),
		"throws": Vector2(0.3, 1.0),
		"weight": 1.2,
		"then": {1: [&"running_cut", &"long_lunge"], 2: [&"running_cut", &"smoke_step"]},
	},
	&"smoke_step":
	{
		"strikes": [Vector4(2.05, 46.0, 3.0, 60.0)],
		"steps": [Vector3(1.85, 2.05, 2.4)],
		"recover": 1.8,
		"range": Vector2(2.0, 14.0),
		"phase": 2,
		"stalks": Vector4(0.35, 1.3, 3.6, 165.0),
		"is_smoke": true,
		"weight": 1.4,
		"then": {2: [&"stab_flurry", &"side_step"]},
	},
	&"roll_cut":
	{
		"motion_timing": Vector3(0.08, 0.135, 0.69),
		"strikes": [Vector4(0.95, 34.0, 2.8, 120.0), Vector4(1.7, 38.0, 2.8, 120.0)],
		"steps": [Vector3(0.5, 0.95, 4.5), Vector3(1.45, 1.7, 2.0)],
		"recover": 1.4,
		"range": Vector2(2.0, 6.5),
		"phase": 2,
		"then": {2: [&"dust_kick", &"heel_spin", &"side_step"]},
		"link": 0.2,
	},
	# Três estocadas de punho, a última mais funda.
	&"stab_flurry":
	{
		"motion_timing": Vector3(0.065, 0.06, 0.54),
		"strikes":
		[
			Vector4(0.6, 22.0, 2.7, 60.0),
			Vector4(0.88, 22.0, 2.7, 60.0),
			Vector4(1.3, 36.0, 3.0, 50.0)
		],
		"steps": [Vector3(0.46, 0.6, 0.9), Vector3(1.12, 1.3, 1.6)],
		"recover": 1.3,
		"range": Vector2(0.0, 3.2),
		"then": {1: [&"side_step", &"heel_spin"], 2: [&"side_step", &"heel_spin", &"dust_kick"]},
	},
	# O calcanhar em volta: a resposta a quem fica nas costas.
	&"heel_spin":
	{
		"strikes": [Vector4(0.65, 30.0, 2.6, 360.0)],
		"recover": 1.1,
		"range": Vector2(0.0, 2.5),
		"weight": 0.5,
		"then":
		{1: [&"quick_cuts", &"long_lunge"], 2: [&"quick_cuts", &"long_lunge", &"running_cut"]},
	},
	# Sai de perto e volta de outro jeito (o acerto não fere).
	&"side_step":
	{
		"strikes": [Vector4(0.25, 0.0, 0.0, 0.0)],
		"steps": [Vector3(0.05, 0.36, -3.6)],
		"carry": 0.16,
		"recover": 0.7,
		"range": Vector2(0.0, 3.2),
		"weight": 0.4,
		"then":
		{1: [&"long_lunge", &"running_cut"], 2: [&"long_lunge", &"running_cut", &"powder_throw"]},
	},
}
## BossOutfit: golpe -> [clipe, segundo do acerto] por acerto.
const CLIPS: Dictionary[StringName, Array] = {
	&"quick_cuts":
	[
		["links/Snap_Down", 6.5 / 30.0],
		["links/Snap_Up", 6.0 / 30.0],
		["melee/Heavy_Slash", 1.0],
	],
	&"dust_kick": [["combat/Kick_Front", 0.36]],
	&"long_lunge": [["melee/Thrust_Long", 10.0 / 30.0]],
	&"running_cut": [["melee/Run_Slash", 12.0 / 30.0]],
	&"powder_throw": [["combat/Punch_Cross", 0.29]],
	&"smoke_step": [["melee/Heavy_Thrust", 1.0]],
	&"roll_cut": [["melee/Roll_Slash", 8.0 / 30.0], ["melee/Slash_Rising", 12.0 / 30.0]],
	&"stab_flurry":
	[
		["melee/Stab_Quick", 0.2],
		["melee/Thrust", 8.0 / 30.0],
		["links/Driving_Thrust", 11.0 / 30.0]
	],
	&"heel_spin": [["combat/Kick_Roundhouse", 0.35]],
	&"side_step": [["melee/Dodge_Backward", 0.2]],
	&"Rise": [["melee/Draw", 1.0]],
	&"Vow": [["melee/Slash_Windup", 1.0]],
	&"Broken": [["melee/Hit", 0.4]],
}
