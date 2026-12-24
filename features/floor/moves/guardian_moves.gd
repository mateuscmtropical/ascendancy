class_name GuardianMoves
extends RefCounted
## Os golpes do guardião afundado (BossCatalog mini_island, os campos são os de lá), nos clipes de
## arma longa do herói. Lento e inteiro: a água é o braço comprido dele. Puxa quem se afasta (rolar
## ou correr vence o puxão) e varre em seguida; o baque dele levanta onda dentro das poças e, na
## segunda fase, em qualquer chão. Números do Claude.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"stone_sweep":
	{
		"strikes": [Vector4(0.95, 40.0, 3.7, 170.0), Vector4(1.85, 44.0, 3.7, 150.0)],
		"steps": [Vector3(1.6, 1.85, 1.6)],
		"recover": 1.6,
		"range": Vector2(0.0, 4.0),
	},
	&"spear_rush":
	{
		"strikes": [Vector4(1.05, 50.0, 3.2, 36.0)],
		"steps": [Vector3(0.8, 1.05, 6.5)],
		"recover": 1.7,
		"range": Vector2(3.5, 9.0),
		"punishes": true,
	},
	&"tide_stomp":
	{
		"strikes": [Vector4(1.25, 52.0, 3.8, 360.0)],
		"recover": 1.9,
		"range": Vector2(0.0, 3.8),
		"slams": true,
		"waves": [1.25],
	},
	# O puxão não fere; o que fere é a varrida no fim, de quem ele trouxe para perto.
	&"riptide":
	{
		"strikes": [Vector4(2.2, 54.0, 4.2, 360.0)],
		"recover": 2.1,
		"range": Vector2(4.0, 13.0),
		"pulls": Vector3(0.5, 1.9, 4.2),
		"weight": 1.3,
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
	},
}
## BossOutfit: golpe -> [clipe, segundo do acerto] por acerto.
const CLIPS: Dictionary[StringName, Array] = {
	&"stone_sweep":
	[["melee/Great_Horizontal", 10.0 / 30.0], ["melee/Great_Diagonal", 12.0 / 30.0]],
	&"spear_rush": [["melee/Great_Thrust_Long", 12.0 / 30.0]],
	&"tide_stomp": [["melee/Great_Smash", 17.0 / 30.0]],
	&"riptide": [["melee/Great_Heavy", 31.0 / 30.0]],
	&"flood": [["melee/Great_Smash", 17.0 / 30.0], ["melee/Great_Smash", 17.0 / 30.0]],
	&"Rise": [["melee/Jump_Land_Heavy_2H", 1.2]],
	&"Vow": [["melee/Heavy_Charged_2H", 1.0]],
	&"Broken": [["melee/Hit_2H", 0.4]],
}
