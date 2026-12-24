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
	},
	&"side_swipe":
	{
		"strikes": [Vector4(0.8, 34.0, 3.2, 150.0), Vector4(1.55, 38.0, 3.2, 150.0)],
		"steps": [Vector3(0.68, 0.8, 1.0), Vector3(1.42, 1.55, 1.2)],
		"recover": 1.05,
		"range": Vector2(0.0, 3.6),
	},
	&"long_charge":
	{
		"strikes": [Vector4(1.6, 58.0, 3.0, 80.0)],
		"steps": [Vector3(1.0, 1.6, 16.0)],
		"recover": 2.1,
		"range": Vector2(4.0, 18.0),
		"slams": true,
		"punishes": true,
	},
	&"trample":
	{
		"strikes": [Vector4(1.2, 50.0, 3.6, 360.0)],
		"recover": 1.8,
		"range": Vector2(0.0, 3.4),
		"slams": true,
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
