class_name MireMoves
extends RefCounted
## Os golpes do Mire (BossCatalog boss_3, os campos são os de lá; as poses em MireClips). A ideia
## dele: o chão importa. No seco, o baque dele só baqueia; dentro de uma das poças do salão, levanta
## uma onda (WaveRing) que se passa rolando para dentro ou pulando. Quem o traz para o seco luta
## metade do chefe. Na segunda fase ele se parte em slimes e bate três ondas seguidas, com ou sem
## poça. Números do Claude.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"body_flop":
	{
		"strikes": [Vector4(1.25, 72.0, 3.6, 360.0)],
		"steps": [Vector3(0.82, 1.25, 7.5)],
		"stop": 1.2,
		"hop": 2.6,
		"recover": 2.3,
		"range": Vector2(2.5, 10.0),
		"slams": true,
		"waves": [1.25],
	},
	&"tendril_lash":
	{
		"strikes": [Vector4(0.9, 44.0, 4.6, 130.0), Vector4(1.78, 50.0, 4.8, 130.0)],
		"steps": [Vector3(0.76, 0.9, 0.8), Vector3(1.62, 1.78, 1.2)],
		"recover": 1.2,
		"range": Vector2(0.0, 5.0),
		"weight": 1.2,
		"then": {2: [&"bog_hammer"]},
	},
	&"bog_hammer":
	{
		"strikes": [Vector4(1.3, 78.0, 4.4, 56.0)],
		"steps": [Vector3(1.08, 1.3, 1.6)],
		"recover": 2.1,
		"range": Vector2(0.0, 4.8),
		"slams": true,
		"waves": [1.3],
	},
	# O lodo fere onde cai (BogGlob).
	&"bog_spit":
	{
		"strikes": [Vector4(1.05, 0.0, 0.0, 0.0)],
		"recover": 1.4,
		"range": Vector2(6.0, 20.0),
		"spits": Vector4(1.05, 3.0, 1.0, 0.16),
		"weight": 1.2,
	},
	&"undertow":
	{
		"strikes":
		[
			Vector4(1.4, 56.0, 3.8, 360.0),
			Vector4(2.1, 56.0, 3.8, 360.0),
			Vector4(2.8, 56.0, 3.8, 360.0)
		],
		"recover": 2.2,
		"range": Vector2(0.0, 12.0),
		"phase": 2,
		"slams": true,
		"waves": [1.4, 2.1, 2.8],
		"waves_anywhere": true,
	},
}
const _CREATURES: String = "res://art/audio/creatures/"
## BeastVoice: som -> [arquivo, volume, tom].
const SOUNDS: Dictionary[StringName, Array] = {
	&"cut": ["res://art/audio/swing_kick.tres", 1.0, 0.55],
	&"slam": [_CREATURES + "creature_slime_strike.tres", 9.0, 0.42],
	&"roar": [_CREATURES + "creature_slime_windup.tres", 9.0, 0.4],
	&"fall": [_CREATURES + "creature_slime_strike.tres", 8.0, 0.34],
}
