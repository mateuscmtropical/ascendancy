class_name KnightMoves
extends RefCounted
## Os golpes do Cavaleiro renegado (boss_2), no formato do BossCatalog: na primeira fase duas
## adagas, leves, rápidas e que emendam em quase tudo (a Rellana do Elden Ring: o mesmo começo com
## fins diferentes); depois a espada grande, lenta e pesada. Números do Claude, dono não escolheu.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"twin_fangs":
	{
		"strikes": [Vector4(0.75, 30.0, 2.7, 130.0), Vector4(1.05, 34.0, 2.7, 130.0)],
		"steps": [Vector3(0.55, 0.75, 1.2), Vector3(0.9, 1.05, 0.7)],
		"recover": 0.9,
		"range": Vector2(0.0, 3.6),
		"weight": 3.0,
		"phases": [1],
		"stop": 1.5,
		"carry": 0.16,
		"link": 0.25,
		"then": {1: [&"low_rake", &"whirling_fangs", &"parting_cut"]},
	},
	# De longe, e em quem se cura.
	&"viper_lunge":
	{
		"strikes": [Vector4(0.8, 52.0, 2.7, 50.0)],
		"steps": [Vector3(0.55, 0.8, 5.0)],
		"recover": 1.1,
		"range": Vector2(3.0, 7.0),
		"weight": 3.0,
		"phases": [1],
		"punishes": true,
		"stop": 1.5,
		"carry": 0.2,
		"link": 0.2,
		"then": {1: [&"twin_fangs", &"low_rake"]},
	},
	&"whirling_fangs":
	{
		"strikes": [Vector4(0.85, 32.0, 2.8, 360.0), Vector4(1.15, 36.0, 2.8, 360.0)],
		"steps": [Vector3(0.7, 1.15, 1.0)],
		"recover": 1.1,
		"range": Vector2(0.0, 2.8),
		"weight": 1.5,
		"phases": [1],
		"stop": 1.5,
		"carry": 0.2,
		"link": 0.3,
		"then": {1: [&"falling_scissors", &"parting_cut"]},
	},
	# O quarto corte atrasa de propósito: quem conta três e revida leva. Depois dele, a abertura maior.
	&"fang_flurry":
	{
		"strikes":
		[
			Vector4(0.8, 22.0, 2.7, 130.0),
			Vector4(1.0, 22.0, 2.7, 130.0),
			Vector4(1.2, 22.0, 2.7, 130.0),
			Vector4(1.6, 44.0, 2.8, 90.0),
		],
		"steps": [Vector3(0.6, 0.8, 1.2), Vector3(0.9, 1.2, 0.8), Vector3(1.45, 1.6, 0.9)],
		"recover": 1.3,
		"range": Vector2(0.0, 3.4),
		"weight": 2.0,
		"phases": [1],
		"stop": 1.5,
		"link": 0.25,
	},
	&"low_rake":
	{
		"strikes": [Vector4(0.7, 34.0, 2.8, 160.0)],
		"steps": [Vector3(0.5, 0.7, 1.0)],
		"recover": 0.9,
		"range": Vector2(0.0, 3.4),
		"weight": 2.0,
		"phases": [1],
		"stop": 1.5,
		"carry": 0.16,
		"link": 0.2,
		"then": {1: [&"fang_flurry", &"falling_scissors"]},
	},
	# Corta e salta para trás: quem persegue encontra o bote.
	&"parting_cut":
	{
		"strikes": [Vector4(0.7, 36.0, 2.6, 110.0)],
		"steps": [Vector3(0.78, 1.1, -2.6)],
		"hop": 0.35,
		"recover": 0.9,
		"range": Vector2(0.0, 2.6),
		"weight": 1.5,
		"phases": [1],
		"stop": 1.5,
		"carry": 0.42,
		"link": 0.2,
		"then": {1: [&"viper_lunge"]},
	},
	&"falling_scissors":
	{
		"strikes": [Vector4(1.0, 62.0, 2.7, 100.0)],
		"steps": [Vector3(0.5, 1.0, 4.5)],
		"hop": 1.3,
		"recover": 1.4,
		"range": Vector2(2.2, 6.0),
		"weight": 2.0,
		"phases": [1],
		"stop": 1.5,
		"link": 0.25,
		"slams": true,
	},
	# Os dois cortes emendam no golpe que espera no alto (Margit).
	&"cross_cuts":
	{
		"phases": [2, 3],
		"strikes": [Vector4(0.75, 58.0, 3.3, 150.0), Vector4(1.45, 66.0, 3.3, 150.0)],
		"steps": [Vector3(0.55, 0.75, 0.9), Vector3(1.2, 1.45, 0.9)],
		"recover": 0.9,
		"range": Vector2(0.0, 3.8),
		"weight": 3.0,
		"then": {2: [&"held_overhead", &"wide_spin"], 3: [&"held_overhead", &"wide_spin"]},
	},
	# O golpe que espera no alto (Margit): quem rola cedo leva.
	&"held_overhead":
	{
		"phases": [2, 3],
		"strikes": [Vector4(1.25, 98.0, 3.4, 50.0)],
		"steps": [Vector3(1.05, 1.25, 1.0)],
		"recover": 1.2,
		"range": Vector2(0.0, 4.0),
		"weight": 2.0,
		"slams": true,
	},
	&"lunging_thrust":
	{
		"phases": [2, 3],
		"strikes": [Vector4(0.85, 78.0, 3.2, 40.0)],
		"steps": [Vector3(0.6, 0.85, 4.5)],
		"recover": 0.9,
		"range": Vector2(3.5, 7.5),
		"weight": 3.0,
		"punishes": true,
	},
	# O giro emenda no mergulho (o pisão e o mergulho do Crisol).
	&"wide_spin":
	{
		"phases": [2, 3],
		"strikes": [Vector4(0.8, 72.0, 3.4, 360.0)],
		"recover": 0.9,
		"range": Vector2(0.0, 3.0),
		"weight": 1.5,
		"then": {2: [&"lunging_thrust", &"held_overhead"], 3: [&"lunging_thrust"]},
	},
	# O terceiro corte atrasa de propósito, depois de dois no compasso. Emenda no salto: quatro
	# tempos, como o Artorias.
	&"broken_vow":
	{
		"phases": [2, 3],
		"strikes":
		[
			Vector4(0.75, 58.0, 3.3, 150.0),
			Vector4(1.35, 62.0, 3.3, 150.0),
			Vector4(2.3, 96.0, 3.5, 60.0),
		],
		"steps":
		[
			Vector3(0.55, 0.75, 0.9),
			Vector3(1.15, 1.35, 0.9),
			Vector3(2.1, 2.3, 1.2),
		],
		"recover": 1.1,
		"range": Vector2(0.0, 4.0),
		"weight": 3.0,
		"slams": true,
		"then": {2: [&"falling_judgement"], 3: [&"falling_judgement"]},
	},
	&"falling_judgement":
	{
		"phases": [2, 3],
		"strikes": [Vector4(1.1, 99.0, 3.2, 360.0)],
		"steps": [Vector3(0.55, 1.1, 8.0)],
		"hop": 2.4,
		"recover": 1.0,
		"range": Vector2(3.5, 10.0),
		"weight": 4.0,
		"slams": true,
		"punishes": true,
	},
}
