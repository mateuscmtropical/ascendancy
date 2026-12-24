class_name KingMoves
extends RefCounted
## Os golpes do Grashnak, o rei goblin (BossCatalog floor_boss, os campos são os de lá; as poses em
## KingClips e KingFeats). É a prova final do andar, e cada golpe cobra o que um chefe de antes
## ensinou: esperar o que finge que desce (held_chop), não ficar reto (bull_charge), rolar duas
## vezes (cleaver_hurl vai e volta; enquanto ela voa, ele está de mão vazia), rolar para dentro da
## onda (throne_leap). Os ídolos do salão caem em cima dele se a corrida acabar ao pé deles.
## Números do Claude.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"cleaver_combo":
	{
		"strikes": [Vector4(0.8, 28.0, 3.4, 150.0), Vector4(1.5, 34.0, 3.4, 150.0)],
		"steps": [Vector3(0.66, 0.8, 1.2), Vector3(1.34, 1.5, 1.6)],
		"recover": 1.9,
		"range": Vector2(0.0, 4.0),
		"weight": 1.3,
		"then": {2: [&"held_chop"]},
	},
	&"shield_bash":
	{
		"strikes": [Vector4(0.75, 20.0, 2.9, 80.0)],
		"steps": [Vector3(0.62, 0.75, 1.4)],
		"recover": 1.4,
		"range": Vector2(0.0, 3.0),
		"then": {1: [&"cleaver_combo"], 2: [&"cleaver_combo"]},
	},
	&"held_chop":
	{
		"strikes": [Vector4(1.6, 100.0, 3.6, 50.0)],
		"steps": [Vector3(1.42, 1.6, 1.8)],
		"recover": 2.5,
		"range": Vector2(0.0, 4.6),
		"slams": true,
	},
	&"bull_charge":
	{
		"strikes": [Vector4(1.7, 46.0, 3.0, 100.0)],
		"steps": [Vector3(0.84, 1.7, 13.0)],
		"recover": 1.9,
		"range": Vector2(5.0, 15.0),
		"slams": true,
		"punishes": true,
	},
	# O cutelo fere na ida e na volta (HurledBlade); o acerto do gesto não tira nada.
	&"cleaver_hurl":
	{
		"strikes": [Vector4(1.05, 0.0, 0.0, 0.0)],
		"recover": 2.9,
		"range": Vector2(5.0, 14.0),
		"hurls": Vector4(1.05, 0.75, 0.75, 30.0),
	},
	&"king_roar":
	{
		"strikes": [Vector4(1.2, 26.0, 4.6, 360.0)],
		"recover": 1.9,
		"range": Vector2(0.0, 4.2),
		"phase": 2,
		"slams": true,
	},
	&"throne_leap":
	{
		"strikes": [Vector4(1.3, 54.0, 3.6, 360.0)],
		"steps": [Vector3(0.72, 1.3, 11.0)],
		"hop": 3.2,
		"recover": 2.5,
		"range": Vector2(4.0, 13.0),
		"phase": 2,
		"slams": true,
		"waves": [1.3],
		"waves_anywhere": true,
		"wave_tint": Color(0.62, 0.5, 0.36),
	},
}
const _CREATURES: String = "res://art/audio/creatures/"
## BeastVoice: som -> [arquivo, volume, tom].
const SOUNDS: Dictionary[StringName, Array] = {
	&"cut": ["res://art/audio/swing_kick.tres", 5.0, 0.5],
	&"slam": ["res://art/audio/knight/knight_slam.tres", 5.0, 0.75],
	&"roar": [_CREATURES + "creature_goblin_windup.tres", 9.0, 0.38],
	&"fall": [_CREATURES + "creature_goblin_strike.tres", 8.0, 0.34],
}
