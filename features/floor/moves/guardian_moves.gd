class_name GuardianMoves
extends RefCounted
## Os golpes do guardião afundado (BossCatalog mini_island, os campos são os de lá), nos clipes de
## arma longa do herói. Lento e inteiro: a água é o braço comprido dele. Puxa quem se afasta (rolar
## ou correr vence o puxão) e varre em seguida; o baque dele levanta onda dentro das poças e, na
## segunda fase, em qualquer chão. Números do Claude.

## Siluria, 49–56 s. O cabo atravessa o alvo devagar na varrida, mas recua logo nas pontas.
const MOVES: Dictionary[StringName, Dictionary] = {
	&"stone_sweep":
	{
		"motion_timing": Vector3(0.175, 0.17, 0.8),
		"strikes": [Vector4(0.95, 36.0, 3.7, 170.0), Vector4(1.85, 40.0, 3.7, 150.0)],
		"steps": [Vector3(1.6, 1.85, 1.6)],
		"recover": 1.6,
		"range": Vector2(0.0, 4.0),
		"then":
		{
			1: [&"stone_stab", &"haft_turn", &"tide_stomp"],
			2: [&"stone_stab", &"haft_turn", &"rolling_reap"]
		},
		"link": 0.3,
	},
	&"spear_rush":
	{
		"motion_timing": Vector3(0.105, 0.145, 0.72),
		"strikes": [Vector4(1.05, 50.0, 3.2, 36.0)],
		"steps": [Vector3(0.8, 1.05, 6.5)],
		"recover": 1.7,
		"range": Vector2(3.5, 9.0),
		"punishes": true,
		"then":
		{1: [&"haft_turn", &"stone_sweep"], 2: [&"haft_turn", &"stone_sweep", &"tide_stomp"]},
		"link": 0.3,
		"chases": true,
	},
	&"tide_stomp":
	{
		"motion_timing": Vector3(0.19, 0.195, 0.9),
		"strikes": [Vector4(1.25, 52.0, 3.8, 360.0)],
		"recover": 1.9,
		"range": Vector2(0.0, 3.8),
		"slams": true,
		"waves": [1.25],
		"then": {1: [&"stone_stab"], 2: [&"rolling_reap", &"stone_stab"]},
		"link": 0.35,
		"breaks": true,
	},
	# O puxão não fere; o que fere é a varrida no fim, de quem ele trouxe para perto.
	&"riptide":
	{
		"strikes": [Vector4(2.2, 54.0, 4.2, 360.0)],
		"recover": 2.1,
		"range": Vector2(4.0, 13.0),
		"pulls": Vector3(0.5, 1.9, 4.2),
		"weight": 1.3,
		"then": {1: [&"stone_stab"], 2: [&"tide_stomp", &"stone_stab"]},
	},
	&"flood":
	{
		"strikes": [Vector4(1.3, 40.0, 3.6, 360.0), Vector4(2.35, 46.0, 3.6, 360.0)],
		"recover": 2.2,
		"range": Vector2(0.0, 12.0),
		"phase": 2,
		"slams": true,
		"waves": [1.3, 2.35],
		"waves_anywhere": true,
		"then": {2: [&"spear_rush", &"rolling_reap"]},
	},
	# Duas estocadas curtas, quase juntas.
	&"stone_stab":
	{
		"motion_timing": Vector3(0.095, 0.08, 0.69),
		"strikes": [Vector4(0.7, 28.0, 3.6, 40.0), Vector4(1.1, 32.0, 3.7, 40.0)],
		"steps": [Vector3(0.55, 0.7, 1.0), Vector3(0.98, 1.1, 1.0)],
		"link": 0.1,
		"recover": 1.3,
		"range": Vector2(0.0, 4.4),
		"chases": true,
		"then":
		{1: [&"stone_sweep", &"haft_turn"], 2: [&"stone_sweep", &"haft_turn", &"tide_stomp"]},
	},
	# Roda a haste em volta: quem dá a volta nele leva.
	&"haft_turn":
	{
		"strikes": [Vector4(0.8, 36.0, 3.6, 360.0)],
		"link": 0.2,
		"recover": 1.4,
		"range": Vector2(0.0, 3.4),
		"weight": 0.5,
		"then":
		{1: [&"spear_rush", &"stone_stab"], 2: [&"spear_rush", &"stone_stab", &"tide_stomp"]},
	},
	# Rola por baixo e levanta ceifando.
	&"rolling_reap":
	{
		"strikes": [Vector4(0.9, 42.0, 3.5, 150.0)],
		"steps": [Vector3(0.35, 0.9, 6.0)],
		"link": 0.2,
		"recover": 1.6,
		"range": Vector2(2.4, 8.0),
		"phase": 2,
		"chases": true,
		"then": {2: [&"stone_sweep", &"haft_turn"]},
	},
}
## BossOutfit: golpe -> [clipe, segundo do acerto] por acerto.
const CLIPS: Dictionary[StringName, Array] = {
	&"stone_sweep":
	[["melee/Great_Diagonal", 12.0 / 30.0], ["melee/Great_Horizontal", 10.0 / 30.0]],
	&"spear_rush": [["melee/Great_Thrust_Long", 12.0 / 30.0]],
	&"tide_stomp": [["melee/Great_Chop_High", 14.0 / 30.0]],
	&"riptide": [["melee/Heavy_Sweep_2H", 10.0 / 30.0]],
	&"flood": [["melee/Great_Diagonal", 12.0 / 30.0], ["melee/Heavy_Chop_High_2H", 14.0 / 30.0]],
	&"stone_stab": [["melee/Great_Stab", 7.5 / 30.0], ["melee/Great_Thrust", 10.5 / 30.0]],
	&"haft_turn": [["melee/Great_Smash_Side", 10.0 / 30.0]],
	&"rolling_reap": [["melee/Great_Roll_Slash", 10.0 / 30.0]],
	&"Rise": [["melee/Jump_Land_Heavy_2H", 1.2]],
	&"Vow": [["melee/Great_Chop_High", 14.0 / 30.0]],
	&"Broken": [["melee/Hit_2H", 0.4]],
}
