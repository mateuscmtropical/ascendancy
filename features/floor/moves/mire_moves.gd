class_name MireMoves
extends RefCounted
## Os golpes do Mire (BossCatalog boss_3, os campos são os de lá; as poses em MireClips). A ideia
## dele: o chão importa. No seco, o baque dele só baqueia; dentro de uma das poças do salão, levanta
## uma onda (WaveRing) que se passa rolando para dentro ou pulando. Quem o traz para o seco luta
## metade do chefe. De longe ele vira poça e dá o bote por baixo (sink). Na segunda fase ele se
## parte em slimes, bate três ondas seguidas, com ou sem poça, e suga antes de morder (deep_gulp).
## Números do Claude.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"body_flop":
	{
		"strikes": [Vector4(1.25, 48.0, 4.0, 360.0)],
		"steps": [Vector3(0.82, 1.25, 7.5)],
		"stop": 1.2,
		"hop": 2.6,
		"recover": 2.3,
		"range": Vector2(1.5, 10.0),
		"slams": true,
		"waves": [1.25],
		"then": {1: [&"arm_jab", &"tendril_lash"], 2: [&"arm_jab", &"clap", &"tendril_lash"]},
		"link": 0.25,
		"chases": true,
	},
	&"tendril_lash":
	{
		"strikes": [Vector4(0.9, 27.0, 5.0, 120.0), Vector4(1.78, 31.0, 5.0, 110.0)],
		"steps": [Vector3(0.76, 0.9, 0.8), Vector3(1.62, 1.78, 1.2)],
		"recover": 1.7,
		"range": Vector2(0.0, 5.4),
		"then": {1: [&"clap", &"arm_jab"], 2: [&"bog_hammer", &"clap", &"deep_gulp"]},
		"link": 0.25,
	},
	&"bog_hammer":
	{
		"strikes": [Vector4(1.3, 80.0, 4.6, 46.0)],
		"steps": [Vector3(1.08, 1.3, 1.6)],
		"recover": 2.4,
		"range": Vector2(0.0, 4.8),
		"slams": true,
		"waves": [1.3],
		"then": {2: [&"arm_jab", &"sink"]},
		"link": 0.35,
		"breaks": true,
	},
	# O lodo fere onde cai (BogGlob).
	&"bog_spit":
	{
		"strikes": [Vector4(1.05, 0.0, 0.0, 0.0)],
		"recover": 1.4,
		"range": Vector2(6.0, 20.0),
		"spits": Vector4(1.05, 3.0, 1.0, 0.16),
		# MireArms: termina a terceira golfada (1,37 s) e volta à guarda em 1,55 s.
		"carry": 0.5,
		"weight": 1.2,
		"then": {1: [&"body_flop"], 2: [&"body_flop", &"sink"]},
	},
	# Vira poça, corre por baixo do herói e dá o bote (BogDive).
	&"sink":
	{
		"strikes": [Vector4(2.45, 54.0, 2.7, 360.0)],
		"dives": Vector3(0.6, 1.65, 8.5),
		"recover": 2.5,
		"range": Vector2(0.0, 14.0),
		"slams": true,
		"punishes": true,
		"then": {1: [&"clap"], 2: [&"tendril_lash", &"clap"]},
	},
	# Suga tudo para a boca e morde na frente.
	&"deep_gulp":
	{
		"strikes": [Vector4(1.75, 66.0, 3.4, 110.0)],
		"steps": [Vector3(1.58, 1.75, 1.6)],
		"pulls": Vector3(0.45, 1.45, 3.4),
		"recover": 3.0,
		"range": Vector2(0.0, 8.0),
		"phase": 2,
	},
	&"undertow":
	{
		"strikes":
		[
			Vector4(1.4, 28.0, 3.4, 360.0),
			Vector4(2.1, 28.0, 3.4, 360.0),
			Vector4(2.8, 28.0, 3.4, 360.0)
		],
		"recover": 2.8,
		"range": Vector2(0.0, 12.0),
		"phase": 2,
		"slams": true,
		"waves": [1.4, 2.1, 2.8],
		"waves_anywhere": true,
	},
	# Um braço só, de repente, até onde os dois não vão.
	&"arm_jab":
	{
		"strikes": [Vector4(0.44, 40.0, 5.6, 40.0)],
		"pace": 0.7,
		"recover": 1.4,
		"range": Vector2(1.5, 5.8),
		"then": {1: [&"tendril_lash", &"clap"], 2: [&"tendril_lash", &"bog_hammer", &"clap"]},
	},
	# Fecha as duas mãos em quem está no meio.
	&"clap":
	{
		"strikes": [Vector4(0.58, 52.0, 4.4, 120.0)],
		"pace": 0.8,
		"recover": 1.7,
		"range": Vector2(0.0, 4.4),
		"weight": 0.8,
		"breaks": true,
		"then": {1: [&"arm_jab"], 2: [&"bog_hammer", &"undertow", &"arm_jab"]},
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
