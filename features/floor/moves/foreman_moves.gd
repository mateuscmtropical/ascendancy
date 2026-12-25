class_name ForemanMoves
extends RefCounted
## Os golpes do Grubnik, o capataz da mina (BossCatalog mini_south, os campos são os de lá; as poses
## em ForemanClips). É o primeiro chefe: cada golpe ensina uma coisa. O giro duplo, esperar o
## segundo; o de cima, sair de lado e bater enquanto ele solta a picareta; a corrida, não ficar
## reto; o barril, devolver com um golpe; e o teto que cai (fase 2), olhar o chão. As pilhas de
## pedra do salão caem em cima dele se o golpe no chão sair ao pé delas. Números do Claude.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"pick_swing":
	{
		"strikes": [Vector4(0.85, 30.0, 3.1, 150.0), Vector4(1.5, 36.0, 3.1, 150.0)],
		"recover": 1.3,
		"range": Vector2(0.0, 3.4),
		"weight": 1.2,
		"then":
		{1: [&"haft_jab", &"pick_chop", &"pick_rip"], 2: [&"haft_jab", &"pick_chop", &"cave_in"]},
		"link": 0.25,
	},
	&"pick_chop":
	{
		"strikes": [Vector4(1.2, 55.0, 3.2, 50.0)],
		"steps": [Vector3(1.0, 1.2, 1.6)],
		"recover": 1.7,
		"range": Vector2(0.0, 4.2),
		"slams": true,
		"then": {1: [&"haft_jab"], 2: [&"haft_jab", &"pick_rip"]},
		"link": 0.4,
		"breaks": true,
	},
	&"mine_rush":
	{
		"strikes": [Vector4(1.1, 45.0, 2.8, 90.0)],
		"steps": [Vector3(0.75, 1.1, 9.0)],
		"recover": 1.4,
		"range": Vector2(4.0, 10.0),
		"slams": true,
		"then": {1: [&"pick_swing", &"haft_jab"], 2: [&"pick_swing", &"pick_rip", &"haft_jab"]},
		"link": 0.2,
		"chases": true,
	},
	# O barril fere pelo estouro (BossHazards); o acerto do gesto não tira nada.
	&"keg_toss":
	{
		"strikes": [Vector4(1.05, 0.0, 0.0, 0.0)],
		"recover": 1.1,
		"range": Vector2(5.0, 18.0),
		"throws": Vector2(0.35, 1.05),
		"weight": 1.3,
		"then": {1: [&"mine_rush"], 2: [&"mine_rush", &"pick_rip"]},
	},
	&"cave_in":
	{
		"strikes": [Vector4(1.2, 34.0, 3.4, 360.0)],
		"recover": 1.9,
		"range": Vector2(0.0, 14.0),
		"phase": 2,
		"slams": true,
		"falls": Vector4(1.2, 6.0, 0.95, 0.22),
		"then": {2: [&"pick_swing", &"mine_rush"]},
	},
	# O cabo no estômago, sem tomar balanço.
	&"haft_jab":
	{
		"strikes": [Vector4(0.5, 24.0, 2.8, 80.0)],
		"pace": 0.85,
		"steps": [Vector3(0.36, 0.5, 1.2)],
		"recover": 1.0,
		"range": Vector2(0.0, 3.2),
		"breaks": true,
		"then": {1: [&"pick_swing", &"pick_rip"], 2: [&"pick_rip", &"pick_swing", &"pick_chop"]},
	},
	# Arranca a picareta do chão para cima.
	&"pick_rip":
	{
		"strikes": [Vector4(0.62, 38.0, 3.1, 90.0)],
		"steps": [Vector3(0.44, 0.62, 2.4)],
		"recover": 1.3,
		"range": Vector2(0.0, 4.6),
		"weight": 0.9,
		"chases": true,
		"then": {1: [&"haft_jab", &"pick_swing"], 2: [&"pick_chop", &"pick_swing", &"haft_jab"]},
	},
}
const _CREATURES: String = "res://art/audio/creatures/"
## BeastVoice: som -> [arquivo, volume, tom].
const SOUNDS: Dictionary[StringName, Array] = {
	&"cut": ["res://art/audio/swing_kick.tres", 3.0, 0.62],
	&"slam": ["res://art/audio/knight/knight_slam.tres", 3.0, 0.9],
	&"roar": [_CREATURES + "creature_goblin_windup.tres", 7.0, 0.5],
	&"fall": [_CREATURES + "creature_goblin_strike.tres", 6.0, 0.45],
}
