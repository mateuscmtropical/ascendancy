class_name IronhideMoves
extends RefCounted
## Os golpes do Ironhide, o javali velho (BossCatalog mini_southwest, os campos são os de lá; as
## poses em IronhideClips). A luta é de lugar: ele corre o salão inteiro em linha reta, então o
## herói escolhe para onde. Com um pilar do aqueduto (FallingLoad) no fim da corrida, é ele que cai.
## Na segunda fase as corridas vêm de três em três. Números do Claude.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"tusk_toss":
	{
		"strikes": [Vector4(0.82, 46.0, 3.2, 90.0)],
		"steps": [Vector3(0.7, 0.82, 1.2)],
		"recover": 1.45,
		"range": Vector2(0.0, 3.6),
		"then":
		{1: [&"quick_hook", &"back_kick"], 2: [&"side_swipe", &"back_kick", &"wheel_charge"]},
		"link": 0.25,
		"breaks": true,
	},
	&"side_swipe":
	{
		"strikes": [Vector4(0.8, 34.0, 3.2, 150.0), Vector4(1.55, 38.0, 3.2, 150.0)],
		"steps": [Vector3(0.68, 0.8, 1.0), Vector3(1.42, 1.55, 1.2)],
		"recover": 1.05,
		"range": Vector2(0.0, 3.6),
		"then": {1: [&"tusk_toss", &"trample"], 2: [&"tusk_toss", &"trample", &"wheel_charge"]},
		"link": 0.25,
	},
	&"long_charge":
	{
		"strikes": [Vector4(1.6, 58.0, 3.0, 80.0)],
		"steps": [Vector3(1.0, 1.6, 16.0)],
		"recover": 2.1,
		"range": Vector2(4.0, 18.0),
		"slams": true,
		"punishes": true,
		"then":
		{1: [&"side_swipe", &"quick_hook"], 2: [&"side_swipe", &"wheel_charge", &"quick_hook"]},
		"chases": true,
	},
	&"trample":
	{
		"strikes": [Vector4(1.2, 50.0, 3.6, 360.0)],
		"recover": 1.8,
		"range": Vector2(0.0, 3.4),
		"slams": true,
		"then": {1: [&"quick_hook"], 2: [&"wheel_charge", &"quick_hook"]},
		"link": 0.4,
	},
	&"stampede":
	{
		"strikes":
		[
			Vector4(1.9, 44.0, 3.0, 80.0),
			Vector4(3.2, 44.0, 3.0, 80.0),
			Vector4(4.5, 52.0, 3.0, 80.0)
		],
		"steps": [Vector3(1.35, 1.9, 15.0), Vector3(2.65, 3.2, 15.0), Vector3(3.95, 4.5, 15.0)],
		"recover": 1.7,
		"range": Vector2(3.0, 18.0),
		"phase": 2,
		"slams": true,
		"then": {2: [&"side_swipe", &"tusk_toss"]},
	},
	# Gancho para um lado e já para o outro.
	&"quick_hook":
	{
		"strikes": [Vector4(0.38, 26.0, 3.2, 120.0), Vector4(0.72, 30.0, 3.2, 120.0)],
		"steps": [Vector3(0.26, 0.38, 1.0), Vector3(0.6, 0.72, 1.0)],
		"pace": 0.65,
		"recover": 1.1,
		"range": Vector2(0.0, 3.6),
		"then": {1: [&"tusk_toss", &"trample"], 2: [&"tusk_toss", &"trample", &"wheel_charge"]},
	},
	# O coice em quem dá a volta.
	&"back_kick":
	{
		"strikes": [Vector4(0.4, 38.0, 3.1, 360.0)],
		"pace": 0.7,
		"recover": 1.1,
		"range": Vector2(0.0, 3.0),
		"weight": 0.4,
		"then": {1: [&"quick_hook"], 2: [&"wheel_charge", &"side_swipe"]},
	},
	# A volta da corrida: gira onde parou e sai de novo, sem raspar o chão.
	&"wheel_charge":
	{
		"clip": &"long_charge",
		"strikes": [Vector4(1.6, 50.0, 3.0, 80.0)],
		"steps": [Vector3(1.0, 1.6, 14.0)],
		"link": 0.6,
		"recover": 1.8,
		"range": Vector2(3.0, 16.0),
		"weight": 0.5,
		"slams": true,
		"chases": true,
		"phase": 2,
		"then": {2: [&"side_swipe", &"tusk_toss"]},
	},
}
const _CREATURES: String = "res://art/audio/creatures/"
## BeastVoice: som -> [arquivo, volume, tom].
const SOUNDS: Dictionary[StringName, Array] = {
	&"cut": ["res://art/audio/swing_kick.tres", 3.0, 0.55],
	&"slam": ["res://art/audio/knight/knight_slam.tres", 3.0, 0.7],
	&"roar": [_CREATURES + "creature_boar_windup.tres", 8.0, 0.55],
	&"fall": [_CREATURES + "creature_boar_strike.tres", 7.0, 0.45],
}
