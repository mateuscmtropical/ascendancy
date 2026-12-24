class_name FrostmaneMoves
extends RefCounted
## Os golpes da Frostmane, a alfa (BossCatalog mini_north, os campos são os de lá; as poses em
## FrostmaneClips). A ideia dela: ler um corpo sem arma. A mordida dupla se rola para o lado de que
## a cabeça vem; a segunda patada espera; o salto termina pesado, e ao pé de um pilar de gelo ela o
## derruba em cima de si. Na segunda fase uiva, vêm dois lobos, o chão congela em linha (o anel
## avisa onde o gelo sobe) e ela some na névoa: só os olhos e o rosnado dizem de onde vem o salto.
## Números do Claude.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"twin_bite":
	{
		"strikes": [Vector4(0.75, 25.0, 3.5, 80.0), Vector4(1.35, 29.0, 3.6, 80.0)],
		"steps": [Vector3(0.6, 0.75, 1.0), Vector3(1.15, 1.35, 1.6)],
		"stop": 2.1,
		"recover": 1.1,
		"range": Vector2(0.0, 4.2),
		"weight": 1.2,
		"then":
		{
			1: [&"rake", &"lunge_bite", &"tail_whirl", &"spring_back"],
			2: [&"rake", &"tail_whirl", &"pounce", &"spring_back"]
		},
		"link": 0.25,
	},
	&"rake":
	{
		"strikes": [Vector4(0.8, 26.0, 3.4, 130.0), Vector4(1.65, 34.0, 3.5, 130.0)],
		"steps": [Vector3(0.66, 0.8, 0.8), Vector3(1.45, 1.65, 1.2)],
		"stop": 2.1,
		"recover": 1.25,
		"range": Vector2(0.0, 3.8),
		"then":
		{
			1: [&"twin_bite", &"tail_whirl", &"spring_back"],
			2: [&"pounce", &"lunge_bite", &"tail_whirl"]
		},
		"link": 0.3,
	},
	&"pounce":
	{
		"strikes": [Vector4(1.15, 54.0, 3.0, 130.0)],
		"steps": [Vector3(0.87, 1.15, 8.5)],
		"stop": 1.4,
		"hop": 1.7,
		"recover": 1.6,
		"range": Vector2(4.0, 12.0),
		"slams": true,
		"weight": 1.3,
		"then": {1: [&"twin_bite", &"tail_whirl"], 2: [&"rake", &"twin_bite", &"tail_whirl"]},
		"link": 0.35,
		"chases": true,
	},
	&"tail_whirl":
	{
		"strikes": [Vector4(0.85, 28.0, 3.5, 360.0)],
		"recover": 1.3,
		"range": Vector2(0.0, 2.7),
		"weight": 0.6,
		"then": {1: [&"lunge_bite", &"spring_back"], 2: [&"lunge_bite", &"rake", &"spring_back"]},
		"link": 0.25,
	},
	# O sopro não fere: fere o gelo que ele puxa do chão (BossHazards "spikes").
	&"rime_breath":
	{
		"strikes": [Vector4(1.05, 0.0, 0.0, 0.0)],
		"recover": 1.5,
		"range": Vector2(4.5, 17.0),
		"phase": 2,
		"spikes": Vector4(0.95, 7.0, 0.62, 0.1),
		"weight": 1.2,
		"then": {2: [&"pounce", &"lunge_bite"]},
	},
	&"mist_hunt":
	{
		"strikes": [Vector4(3.25, 48.0, 2.8, 130.0)],
		"steps": [Vector3(2.97, 3.25, 8.0)],
		"stop": 1.4,
		"hop": 1.5,
		"recover": 1.9,
		"range": Vector2(0.0, 15.0),
		"phase": 2,
		"slams": true,
		"stalks": Vector4(0.45, 2.3, 7.6, 130.0),
		"weight": 1.6,
	},
	# Bote rasteiro, de um acerto: o que ela emenda em quem tenta abrir distância.
	&"lunge_bite":
	{
		"strikes": [Vector4(0.44, 30.0, 3.4, 70.0)],
		"steps": [Vector3(0.28, 0.44, 5.0)],
		"stop": 2.1,
		"pace": 0.7,
		"recover": 1.1,
		"range": Vector2(2.2, 7.0),
		"chases": true,
		"then":
		{1: [&"twin_bite", &"rake", &"tail_whirl"], 2: [&"twin_bite", &"rake", &"tail_whirl"]},
	},
	# Salta para trás e, no mesmo fôlego, volta (o acerto não fere).
	&"spring_back":
	{
		"clip": &"back_hop",
		"strikes": [Vector4(0.3, 0.0, 0.0, 0.0)],
		"steps": [Vector3(0.14, 0.44, -5.0)],
		"pace": 0.85,
		"hop": 0.5,
		"carry": 0.18,
		"recover": 0.7,
		"range": Vector2(0.0, 3.6),
		"weight": 0.4,
		"then": {1: [&"pounce", &"lunge_bite"], 2: [&"pounce", &"rime_breath", &"lunge_bite"]},
	},
}
const _CREATURES: String = "res://art/audio/creatures/"
## BeastVoice: som -> [arquivo, volume, tom].
const SOUNDS: Dictionary[StringName, Array] = {
	&"cut": ["res://art/audio/swing_kick.tres", 2.0, 0.8],
	&"slam": ["res://art/audio/knight/knight_slam.tres", 0.0, 1.15],
	&"roar": [_CREATURES + "creature_wolf_windup.tres", 9.0, 0.5],
	&"growl": [_CREATURES + "creature_wolf_windup.tres", 7.0, 0.66],
	&"fall": [_CREATURES + "creature_wolf_strike.tres", 6.0, 0.45],
}
