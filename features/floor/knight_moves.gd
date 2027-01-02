class_name KnightMoves
extends RefCounted
## Os golpes do Cavaleiro renegado (boss_2), no formato do BossCatalog: na primeira fase duas
## adagas, leves, rápidas e que emendam em quase tudo (a Rellana do Elden Ring: o mesmo começo com
## fins diferentes); depois a espada grande, lenta e pesada, e os poderes que ele lança com ela; no
## berserk, a tempestade (KnightStormMoves). Números do Claude, dono não escolheu.

const MOVES: Dictionary[StringName, Dictionary] = {
	&"twin_fangs":
	{
		"pace": 1.1,
		"strikes": [Vector4(0.75, 40.0, 2.7, 130.0), Vector4(1.05, 46.0, 2.7, 130.0)],
		"steps": [Vector3(0.55, 0.75, 1.2), Vector3(0.9, 1.05, 0.7)],
		"recover": 0.9,
		"range": Vector2(0.0, 3.6),
		"weight": 3.0,
		"phases": [1, 3],
		"with": KnightArms.DAGGERS,
		"carry": 0.1667,
		"link": 0.2000,
		"then":
		{
			1: [&"low_rake", &"whirling_fangs", &"parting_cut"],
			3: [&"low_rake", &"whirling_fangs", &"parting_cut", &"drawn_judgement"],
		},
		"stop": 1.5,
	},
	# De longe, e em quem se cura.
	&"viper_lunge":
	{
		"pace": 1.12,
		"strikes": [Vector4(0.8, 70.0, 2.7, 50.0)],
		"steps": [Vector3(0.55, 0.8, 5.0)],
		"recover": 1.1,
		"range": Vector2(3.0, 7.0),
		"weight": 3.0,
		"phases": [1, 3],
		"with": KnightArms.DAGGERS,
		"carry": 0.2000,
		"link": 0.1667,
		"then":
		{
			1: [&"twin_fangs", &"low_rake"],
			3: [&"twin_fangs", &"low_rake", &"drawn_judgement"],
		},
		"punishes": true,
		"stop": 1.5,
	},
	# De longe, sobre clipes prontos (tools_src/knight_rush.py; dono, 28/12: o cavaleiro "não é
	# dinâmico", com a luta que ele mandou de modelo): junta-se, voa baixo até o herói, abre as duas
	# adagas, salta com elas no alto e desce em cruz. Depois fica no chão um instante: a abertura.
	&"forsworn_rush":
	{
		"pace": 1.1,
		"strikes": [Vector4(0.6, 36.0, 2.9, 170.0), Vector4(1.3667, 62.0, 2.8, 110.0)],
		"steps": [Vector3(0.2, 0.5333, 5.0), Vector3(0.9833, 1.3667, 3.2)],
		"hops": [0.12, 0.8],
		"recover": 1.2,
		"range": Vector2(2.6, 7.0),
		"weight": 5.0,
		"phases": [1, 3],
		"with": KnightArms.DAGGERS,
		"carry": 0.2,
		"link": 0.0,
		"then":
		{
			1: [&"low_rake", &"whirling_fangs"],
			3: [&"low_rake", &"whirling_fangs", &"drawn_judgement"],
		},
		"stop": 1.7,
		"slams": true,
		"own_dust": true,
	},
	&"whirling_fangs":
	{
		"pace": 1.12,
		"strikes": [Vector4(0.85, 43.0, 2.8, 360.0), Vector4(1.15, 49.0, 2.8, 360.0)],
		"steps": [Vector3(0.65, 1.28, 1.9)],
		"hop": 0.12,
		"recover": 1.1,
		"range": Vector2(0.0, 2.8),
		"weight": 1.5,
		"phases": [1, 3],
		"with": KnightArms.DAGGERS,
		"carry": 0.2500,
		"link": 0.2000,
		"then":
		{
			1: [&"falling_scissors", &"parting_cut"],
			3: [&"falling_scissors", &"parting_cut", &"drawn_judgement"],
		},
		"stop": 1.5,
	},
	# O quarto corte atrasa de propósito: quem conta três e revida leva. Depois dele, a abertura maior.
	&"fang_flurry":
	{
		"pace": 1.1,
		"strikes":
		[
			Vector4(0.8, 30.0, 2.7, 130.0),
			Vector4(1.0, 30.0, 2.7, 130.0),
			Vector4(1.2, 30.0, 2.7, 130.0),
			Vector4(1.6, 59.0, 2.8, 90.0),
		],
		"steps": [Vector3(0.6, 0.8, 1.2), Vector3(0.9, 1.2, 0.8), Vector3(1.45, 1.6, 0.9)],
		"recover": 1.3,
		"range": Vector2(0.0, 3.4),
		"weight": 2.0,
		"phases": [1, 3],
		"with": KnightArms.DAGGERS,
		"carry": 0.2000,
		"link": 0.2000,
		"then":
		{
			3: [&"parting_cut", &"drawn_judgement"],
		},
		"stop": 1.5,
	},
	&"low_rake":
	{
		"pace": 1.06,
		"strikes": [Vector4(0.7, 46.0, 2.8, 160.0)],
		"steps": [Vector3(0.5, 0.7, 1.0)],
		"recover": 0.9,
		"range": Vector2(0.0, 3.4),
		"weight": 2.0,
		"phases": [1, 3],
		"with": KnightArms.DAGGERS,
		"carry": 0.1667,
		"link": 0.1667,
		"then":
		{
			1: [&"fang_flurry", &"falling_scissors"],
			3: [&"fang_flurry", &"falling_scissors", &"drawn_judgement"],
		},
		"stop": 1.5,
	},
	# Corta e salta para trás: quem persegue encontra o bote.
	&"parting_cut":
	{
		"pace": 1.06,
		"strikes": [Vector4(0.7, 49.0, 2.6, 110.0)],
		"steps": [Vector3(0.78, 1.1, -4.0)],
		"hop": 0.6,
		"recover": 0.9,
		"range": Vector2(0.0, 2.6),
		"weight": 1.5,
		"phases": [1, 3],
		"with": KnightArms.DAGGERS,
		"carry": 0.4000,
		"link": 0.1667,
		"then":
		{
			1: [&"viper_lunge", &"forsworn_rush"],
			3: [&"viper_lunge", &"forsworn_rush", &"drawn_judgement"],
		},
		"stop": 1.5,
	},
	&"falling_scissors":
	{
		"pace": 1.15,
		"strikes": [Vector4(1.0, 84.0, 2.7, 100.0)],
		"steps": [Vector3(0.5, 1.0, 4.5)],
		"hop": 1.5,
		"recover": 1.4,
		"range": Vector2(2.2, 6.0),
		"weight": 2.0,
		"phases": [1, 3],
		"with": KnightArms.DAGGERS,
		"carry": 0.2000,
		"link": 0.1000,
		"then":
		{
			3: [&"twin_fangs", &"drawn_judgement"],
		},
		"stop": 1.5,
		"slams": true,
		"own_dust": true,
	},
	# A espada grande: o corpo entra antes da lâmina e é arrastado depois dela.
	&"cross_cuts":
	{
		"pace": 1.25,
		"strikes": [Vector4(0.9, 67.0, 3.3, 150.0), Vector4(1.65, 76.0, 3.3, 150.0)],
		"steps": [Vector3(0.65, 0.9, 1.0), Vector3(1.35, 1.65, 1.0)],
		"recover": 1.0,
		"range": Vector2(0.0, 3.8),
		"weight": 3.0,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.1333,
		"then":
		{
			2: [&"held_overhead", &"wide_spin", &"rising_cleave", &"oath_rift"],
			3:
			[
				&"held_overhead",
				&"wide_spin",
				&"rising_cleave",
				&"lunging_thrust",
				&"oath_rift",
				&"drawn_fangs",
			],
		},
	},
	# O golpe que espera no alto (Margit): quem rola cedo leva.
	&"held_overhead":
	{
		"pace": 1.2,
		"strikes": [Vector4(1.35, 99.0, 3.4, 50.0)],
		"steps": [Vector3(1.1, 1.35, 1.2)],
		"recover": 1.3,
		"range": Vector2(0.0, 4.0),
		"weight": 2.0,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.2000,
		"slams": true,
		"own_dust": true,
		"then":
		{
			2: [&"rising_cleave", &"low_reap", &"flying_crescent"],
			3:
			[
				&"rising_cleave",
				&"low_reap",
				&"lunging_thrust",
				&"flying_crescent",
				&"drawn_fangs",
			],
		},
	},
	&"lunging_thrust":
	{
		"pace": 1.28,
		"strikes": [Vector4(0.95, 90.0, 3.2, 40.0)],
		"steps": [Vector3(0.7, 0.95, 4.5)],
		"recover": 1.0,
		"range": Vector2(3.5, 7.5),
		"weight": 3.0,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.2333,
		"punishes": true,
		"then":
		{
			2: [&"rising_cleave", &"low_reap", &"flying_crescent"],
			3:
			[
				&"rising_cleave",
				&"low_reap",
				&"falling_judgement",
				&"flying_crescent",
				&"drawn_fangs",
			],
		},
	},
	&"wide_spin":
	{
		"pace": 1.25,
		"strikes": [Vector4(0.9, 83.0, 3.4, 360.0)],
		"steps": [Vector3(0.7, 0.9, 0.8)],
		"recover": 1.0,
		"range": Vector2(0.0, 3.0),
		"weight": 1.5,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.1333,
		"then":
		{2: [&"low_reap", &"lunging_thrust"], 3: [&"low_reap", &"lunging_thrust", &"drawn_fangs"]},
	},
	# Ceifada baixa, da esquerda: acaba onde o corte de baixo para cima começa.
	&"low_reap":
	{
		"pace": 1.35,
		"strikes": [Vector4(0.85, 71.0, 3.4, 170.0)],
		"steps": [Vector3(0.6, 0.85, 1.0)],
		"recover": 1.0,
		"range": Vector2(0.0, 3.6),
		"weight": 2.0,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.1333,
		"then":
		{
			2: [&"rising_cleave", &"wide_spin", &"flying_crescent"],
			3:
			[
				&"rising_cleave",
				&"wide_spin",
				&"falling_judgement",
				&"flying_crescent",
				&"drawn_fangs",
			],
		},
	},
	# De baixo para cima, o corpo levantando junto; a lâmina fica no alto, pronta para cair.
	&"rising_cleave":
	{
		"pace": 1.3,
		"strikes": [Vector4(0.85, 78.0, 3.4, 80.0)],
		"steps": [Vector3(0.6, 0.85, 1.4)],
		"recover": 1.0,
		"range": Vector2(0.0, 3.8),
		"weight": 2.0,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.1333,
		"then":
		{
			2: [&"held_overhead", &"low_reap", &"falling_judgement", &"oath_rift"],
			3: [&"held_overhead", &"low_reap", &"falling_judgement", &"oath_rift", &"drawn_fangs"],
		},
	},
	# O terceiro corte atrasa de propósito, depois de dois no compasso (Artorias). Mais rápido que
	# isto, o segundo pegava 3 de cada 4 vezes quem rolou o primeiro (BossArena, 31/12).
	&"broken_vow":
	{
		"pace": 1.04,
		"strikes":
		[
			Vector4(0.9, 67.0, 3.3, 150.0),
			Vector4(1.55, 71.0, 3.3, 150.0),
			Vector4(2.6, 99.0, 3.5, 60.0)
		],
		"steps": [Vector3(0.65, 0.9, 1.0), Vector3(1.3, 1.55, 1.0), Vector3(2.35, 2.6, 1.3)],
		"recover": 1.2,
		"range": Vector2(0.0, 4.0),
		"weight": 2.0,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.0000,
		"slams": true,
		"own_dust": true,
		"then":
		{
			2: [&"falling_judgement", &"rising_cleave", &"flying_crescent"],
			3: [&"falling_judgement", &"rising_cleave", &"flying_crescent", &"drawn_fangs"],
		},
	},
	&"falling_judgement":
	{
		"pace": 1.2,
		"strikes": [Vector4(1.15, 99.0, 3.2, 360.0)],
		"steps": [Vector3(0.6, 1.15, 8.0)],
		"recover": 1.2,
		"range": Vector2(3.5, 10.0),
		"weight": 4.0,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.0000,
		"hop": 2.4,
		"slams": true,
		"own_dust": true,
		"waves": [1.15],
		"waves_anywhere": true,
		"is_fire": true,
		"punishes": true,
		"then": {3: [&"wide_spin", &"lunging_thrust", &"drawn_fangs"]},
	},
	# Os poderes que ele lança de longe (dono, 31/12: "falta o cavaleiro lançar poder"), cada um no
	# clipe de um golpe que ele já tem. O corte de baixo para cima sai da lâmina e corre em pé até o
	# herói: um passo para o lado o deixa passar.
	&"flying_crescent":
	{
		"clip": &"rising_cleave",
		"pace": 1.3,
		"strikes": [Vector4(0.85, 40.0, 3.4, 80.0)],
		"steps": [Vector3(0.6, 0.85, 0.8)],
		"crescents": [Vector2(0.85, 1.2)],
		"recover": 1.0,
		"range": Vector2(4.0, 12.0),
		"weight": 3.0,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.1333,
		"then":
		{
			2: [&"falling_judgement", &"oath_rift"],
			3:
			[
				&"twin_crescents",
				&"falling_judgement",
				&"lunging_thrust",
				&"oath_rift",
				&"drawn_fangs",
			],
		},
	},
	# Berserk: dois cortes deitados, um atrás do outro; rola-se por dentro de cada um.
	&"twin_crescents":
	{
		"clip": &"cross_cuts",
		"pace": 1.25,
		"strikes": [Vector4(0.9, 40.0, 3.3, 150.0), Vector4(1.65, 40.0, 3.3, 150.0)],
		"steps": [Vector3(0.65, 0.9, 0.8), Vector3(1.35, 1.65, 0.8)],
		"crescents": [Vector2(0.9, -0.5), Vector2(1.65, -0.2)],
		"recover": 1.0,
		"range": Vector2(4.0, 12.0),
		"weight": 3.0,
		"phases": [3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.1333,
		"then": {3: [&"lunging_thrust", &"oath_rift", &"drawn_fangs"]},
	},
	# A espada cai e o chão racha até o herói; da fenda sobem cinco colunas de fogo.
	&"oath_rift":
	{
		"clip": &"held_overhead",
		"pace": 1.2,
		"strikes": [Vector4(1.35, 40.0, 3.4, 50.0)],
		"steps": [Vector3(1.1, 1.35, 0.8)],
		"rift": Vector4(1.35, 5.0, 0.45, 0.13),
		"recover": 1.3,
		"range": Vector2(4.0, 10.0),
		"weight": 2.5,
		"phases": [2, 3],
		"with": KnightArms.SWORD,
		"carry": 0.3000,
		"link": 0.2000,
		"slams": true,
		"own_dust": true,
		"then":
		{
			2: [&"flying_crescent", &"rising_cleave", &"low_reap"],
			3: [&"flying_crescent", &"lunging_thrust", &"low_reap", &"drawn_fangs"],
		},
	},
	# Berserk, de perto: a espada vai para as costas e as adagas saem da cintura já cortando.
	&"drawn_fangs":
	{
		"pace": 1.12,
		"strikes": [Vector4(0.85, 54.0, 2.8, 130.0), Vector4(1.2, 68.0, 2.8, 100.0)],
		"steps": [Vector3(0.65, 0.85, 1.6), Vector3(1.05, 1.2, 0.8)],
		"recover": 1.1,
		"range": Vector2(0.0, 3.4),
		"weight": 2.0,
		"phases": [3],
		"with": KnightArms.SWORD,
		"carry": 0.2000,
		"link": 0.0000,
		"draws": KnightArms.DAGGERS,
		"stop": 1.5,
		"then": {3: [&"whirling_fangs", &"fang_flurry", &"parting_cut", &"viper_lunge"]},
	},
	# Berserk, de longe: larga as adagas na cintura e cai do salto com a espada das costas.
	&"drawn_judgement":
	{
		"pace": 1.15,
		"strikes": [Vector4(1.2, 92.0, 3.4, 90.0)],
		"steps": [Vector3(0.65, 1.2, 8.0)],
		"recover": 1.2,
		"range": Vector2(3.0, 9.5),
		"weight": 3.0,
		"phases": [3],
		"with": KnightArms.DAGGERS,
		"carry": 0.3000,
		"link": 0.0000,
		"draws": KnightArms.SWORD,
		"hop": 2.0,
		"slams": true,
		"own_dust": true,
		"punishes": true,
		"then": {3: [&"cross_cuts", &"wide_spin", &"low_reap", &"lunging_thrust"]},
	},
	&"waltz_reel": KnightWaltzMoves.REEL,
	&"waltz_leap": KnightWaltzMoves.LEAP,
	&"waltz_fall": KnightWaltzMoves.FALL,
	&"storm_onset": KnightStormMoves.ONSET,
	&"storm_fall": KnightStormMoves.FALL,
	&"storm_step": KnightStormMoves.STEP,
	&"storm_snare": KnightStormMoves.SNARE,
	&"storm_verdict": KnightStormMoves.VERDICT,
}


## The clip a blow is played on: its own, or the one of another that it borrows ("clip").
static func clip_of(blow: StringName) -> StringName:
	return MOVES.get(blow, {}).get("clip", blow)
