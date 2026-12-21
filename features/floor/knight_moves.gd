class_name KnightMoves
extends RefCounted
## Os golpes do Cavaleiro renegado (boss_2), no formato do BossCatalog. Números do Claude, dono não
## escolheu.

const MOVES: Dictionary[StringName, Dictionary] = {
	# Na fase 1 os dois cortes emendam no golpe que espera no alto (Margit).
	&"cross_cuts":
	{
		"strikes": [Vector4(0.75, 58.0, 3.3, 150.0), Vector4(1.45, 66.0, 3.3, 150.0)],
		"steps": [Vector3(0.55, 0.75, 0.9), Vector3(1.2, 1.45, 0.9)],
		"recover": 0.9,
		"range": Vector2(0.0, 3.8),
		"weight": 3.0,
		"then": {1: [&"held_overhead"], 2: [&"held_overhead", &"wide_spin"]},
	},
	# O golpe que espera no alto (Margit): quem rola cedo leva.
	&"held_overhead":
	{
		"strikes": [Vector4(1.25, 98.0, 3.4, 50.0)],
		"steps": [Vector3(1.05, 1.25, 1.0)],
		"recover": 1.2,
		"range": Vector2(0.0, 4.0),
		"weight": 2.0,
		"slams": true,
	},
	&"lunging_thrust":
	{
		"strikes": [Vector4(0.85, 78.0, 3.2, 40.0)],
		"steps": [Vector3(0.6, 0.85, 4.5)],
		"recover": 0.9,
		"range": Vector2(3.5, 7.5),
		"weight": 3.0,
		"punishes": true,
	},
	# Na fase 2 o giro emenda no mergulho (o pisão e o mergulho do Crisol).
	&"wide_spin":
	{
		"strikes": [Vector4(0.8, 72.0, 3.4, 360.0)],
		"recover": 0.9,
		"range": Vector2(0.0, 3.0),
		"weight": 1.5,
		"then": {2: [&"lunging_thrust", &"held_overhead"], 3: [&"lunging_thrust"]},
	},
	# O terceiro corte atrasa de propósito: a sequência da fase 1 acabava no segundo. Emenda
	# no salto: quatro tempos, como o Artorias.
	&"broken_vow":
	{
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
		"phase": 2,
		"slams": true,
		"then": {2: [&"falling_judgement"], 3: [&"falling_judgement"]},
	},
	&"falling_judgement":
	{
		"strikes": [Vector4(1.1, 99.0, 3.2, 360.0)],
		"steps": [Vector3(0.55, 1.1, 8.0)],
		"hop": 2.4,
		"recover": 1.0,
		"range": Vector2(3.5, 10.0),
		"weight": 4.0,
		"phase": 2,
		"slams": true,
		"punishes": true,
	},
}
