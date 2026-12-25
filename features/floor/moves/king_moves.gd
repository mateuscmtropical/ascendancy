class_name KingMoves
extends RefCounted
## Os golpes do Grashnak, o rei goblin (BossCatalog floor_boss, os campos são os de lá; as poses em
## KingClips e KingFeats). É a prova final do andar, e cada golpe cobra o que um chefe de antes
## ensinou: esperar o que finge que desce (held_chop), não ficar reto (bull_charge), rolar duas
## vezes (cleaver_hurl vai e volta; enquanto ela voa, ele está de mão vazia), rolar para dentro da
## onda (throne_leap). Na segunda fase puxa a corrente da âncora em que se senta (chain_haul). Os
## ídolos do salão caem em cima dele se a corrida acabar ao pé deles.
## Números do Claude.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"cleaver_combo":
	{
		"strikes": [Vector4(0.8, 44.0, 3.4, 150.0), Vector4(1.5, 54.0, 3.4, 150.0)],
		"steps": [Vector3(0.66, 0.8, 1.2), Vector3(1.34, 1.5, 1.6)],
		"recover": 1.9,
		"range": Vector2(0.0, 4.0),
		"weight": 1.3,
		"then":
		{
			1: [&"shield_bash", &"rip_up", &"back_sweep"],
			2: [&"held_chop", &"back_sweep", &"rip_up", &"king_roar"]
		},
		"link": 0.22,
	},
	&"shield_bash":
	{
		"strikes": [Vector4(0.75, 46.0, 2.9, 80.0)],
		"steps": [Vector3(0.62, 0.75, 1.4)],
		"recover": 1.4,
		"range": Vector2(0.0, 3.0),
		"then":
		{
			1: [&"cleaver_combo", &"rip_up", &"low_poke"],
			2: [&"cleaver_combo", &"rip_up", &"held_chop"]
		},
		"link": 0.2,
		"breaks": true,
	},
	# Quem roda para as costas dele leva a volta inteira: vermelho, só se rola.
	&"back_sweep":
	{
		"strikes": [Vector4(0.8, 60.0, 3.3, 360.0)],
		"recover": 1.6,
		"range": Vector2(0.0, 3.4),
		"weight": 0.35,
		"then":
		{1: [&"low_poke", &"shield_bash"], 2: [&"held_chop", &"cleaver_combo", &"low_poke"]},
		"link": 0.2,
	},
	# O mais forte dos golpes do andar (a ordem de força é do dono), e o que mais avisa.
	&"held_chop":
	{
		"strikes": [Vector4(1.6, 100.0, 3.6, 50.0)],
		"steps": [Vector3(1.42, 1.6, 1.8)],
		"recover": 2.5,
		"range": Vector2(0.0, 4.6),
		"slams": true,
		"then": {2: [&"back_sweep"]},
		"link": 0.4,
		"breaks": true,
	},
	&"bull_charge":
	{
		"strikes": [Vector4(1.7, 80.0, 3.0, 100.0)],
		"steps": [Vector3(0.84, 1.7, 13.0)],
		"recover": 1.9,
		"range": Vector2(5.0, 15.0),
		"slams": true,
		"punishes": true,
		"then":
		{1: [&"cleaver_combo", &"back_sweep"], 2: [&"back_sweep", &"rip_up", &"cleaver_combo"]},
		"chases": true,
	},
	# O cutelo fere na ida e na volta (HurledBlade); o acerto do gesto não tira nada.
	&"cleaver_hurl":
	{
		"steady": true,
		"strikes": [Vector4(1.05, 0.0, 0.0, 0.0)],
		"recover": 2.9,
		"range": Vector2(5.0, 14.0),
		"hurls": Vector4(1.05, 0.75, 0.75, 56.0),
	},
	&"king_roar":
	{
		"strikes": [Vector4(1.2, 50.0, 4.6, 360.0)],
		"recover": 1.9,
		"range": Vector2(0.0, 4.2),
		"phase": 2,
		"slams": true,
		"then": {2: [&"bull_charge", &"throne_leap", &"low_poke"]},
		"link": 0.4,
	},
	&"throne_leap":
	{
		"strikes": [Vector4(1.3, 90.0, 3.6, 360.0)],
		"steps": [Vector3(0.72, 1.3, 11.0)],
		"hop": 3.2,
		"recover": 2.5,
		"range": Vector2(2.2, 13.0),
		"phase": 2,
		"slams": true,
		"waves": [1.3],
		"waves_anywhere": true,
		"wave_tint": Color(0.62, 0.5, 0.36),
		"then": {2: [&"back_sweep", &"rip_up"]},
		"chases": true,
	},
	# Ele puxa a corrente da âncora por baixo do chão (ChainLash): três faixas, uma de cada vez,
	# para onde o herói está; sai-se de lado, rola-se por dentro ou pula-se.
	&"chain_haul":
	{
		"steady": true,
		"strikes": [Vector4(3.05, 0.0, 0.0, 0.0)],
		"recover": 2.4,
		"range": Vector2(0.0, 16.0),
		"phase": 2,
		"weight": 0.8,
		"lashes": Vector4(0.9, 3.0, 0.65, 0.85),
	},
	# Rasga de baixo para cima, saindo do escudo ou da volta.
	&"rip_up":
	{
		"strikes": [Vector4(0.4, 58.0, 3.4, 90.0)],
		"steps": [Vector3(0.28, 0.4, 1.4)],
		"pace": 0.65,
		"recover": 1.6,
		"range": Vector2(0.0, 3.8),
		"weight": 0.8,
		"then":
		{1: [&"shield_bash", &"back_sweep"], 2: [&"held_chop", &"cleaver_combo", &"throne_leap"]},
	},
	# A estocada por baixo do escudo dele, que alcança quem recua.
	&"low_poke":
	{
		"strikes": [Vector4(0.42, 56.0, 3.6, 50.0)],
		"steps": [Vector3(0.28, 0.42, 3.4)],
		"pace": 0.65,
		"recover": 1.5,
		"range": Vector2(2.0, 6.0),
		"chases": true,
		"then": {1: [&"rip_up", &"cleaver_combo"], 2: [&"rip_up", &"cleaver_combo", &"back_sweep"]},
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
