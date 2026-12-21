class_name BossCatalog
extends RefCounted
## Os oito chefes do andar 1 num lugar só: nome na barra, nível esperado do herói, vida, XP, golpes
## com os tempos, fase 2 e prêmio (arma com nome próprio, PRIZES). O ponto e a ordem de força são
## do dono (08/12): sudeste > sudoeste > oeste > mini chefes; arma rara em todos, épica na ilha, e
## a chave do andar no sudeste. Todo o resto são números do Claude, o dono não escolheu: partem dos
## chefes de docs/review/chefes_e_masmorras.md (dois ou três golpes cabem em cada abertura, fase 2
## na metade da vida) e da força do herói no nível esperado (um corte tira de 55 a 75).
##
## Cada golpe:
## - strikes: um Vector4 por acerto (segundos desde o começo, dano, alcance em metros, arco
##   em graus); o primeiro acerto é o fim do aviso;
## - recover: segundos parado depois do último acerto, a abertura para revidar;
## - range: a que distância do herói ele o escolhe (mínima, máxima);
## - steps: avanços (do segundo, ao segundo, até tantos metros), sempre parando no herói;
## - phase: a partir de que fase; hop: altura do salto; slams: levanta poeira onde bate;
## - then: fase -> golpe que emenda logo depois, sem abertura (uma emenda por vez);
## - punishes: fecha distância; é o que ele escolhe quando o herói se cura no meio da luta.
## size é o tamanho sobre o bicho da espécie; scene, o corpo próprio (só quem já o tem; os outros
## vestem o da espécie); trappings, o que ele usa por cima (BossTrappings); sheds_shield, larga o
## escudo do goblin; guards, quantos guardas chegam em cada fase (BossGuards), da espécie dele ou de
## guard_species; outfit, a roupa e os clipes de quem tem corpo de bandido (BossOutfit);
## magic_share, quanto da magia passa; set, as peças de roupa que ele deixa além da arma; e, para
## quem foge do comum de Boss, poise_share (parte da vida que quebra a postura), pause (espera entre
## dois golpes, mínima e máxima) e second_phase (parte da vida em que jura de novo).

## Vida em que começa a fase 2 dos três grandes.
const SECOND_PHASE_SHARE: float = 0.5
const FLOOR_KEY: StringName = &"floor_key_1"
const BOSSES: Dictionary[StringName, Dictionary] = {
	&"floor_boss":
	{
		"name": "Grashnak, the Goblin King",
		"level": 12,
		"health": 2700.0,
		"xp": 2400.0,
		"species": Creature.Species.GOBLIN,
		"trappings": "res://art/bosses/trappings_goblin_king.glb",
		"size": 2.1,
		"speed": Vector2(1.6, 4.6),
		"magic_share": 0.7,
		"phases": 2,
		# Como o Illfang: dois guardas, que voltam uma vez na fase 2.
		"guards": {1: 2, 2: 2},
		"prize": &"crownsplitter",
		"gives_key": true,
		"moves":
		{
			&"cleaver_combo":
			{
				"strikes": [Vector4(0.7, 55.0, 3.2, 140.0), Vector4(1.3, 65.0, 3.2, 140.0)],
				"recover": 1.1,
				"range": Vector2(0.0, 3.6),
			},
			&"held_chop":
			{
				"strikes": [Vector4(1.3, 98.0, 3.4, 60.0)],
				"recover": 1.6,
				"range": Vector2(0.0, 4.0),
				"slams": true,
			},
			&"charge":
			{
				"strikes": [Vector4(1.0, 75.0, 2.4, 90.0)],
				"steps": [Vector3(0.6, 1.0, 6.0)],
				"recover": 1.2,
				"range": Vector2(4.0, 8.0),
			},
			&"king_roar":
			{
				"strikes": [Vector4(1.1, 60.0, 4.5, 360.0)],
				"recover": 1.3,
				"range": Vector2(0.0, 4.0),
				"phase": 2,
				"slams": true,
			},
			&"throne_leap":
			{
				"strikes": [Vector4(1.2, 100.0, 3.8, 360.0)],
				"steps": [Vector3(0.7, 1.2, 9.0)],
				"hop": 3.0,
				"recover": 1.5,
				"range": Vector2(4.0, 10.0),
				"phase": 2,
				"slams": true,
			},
		},
	},
	# Cavaleiro mais difícil (dono, 21/12: fácil demais). Números do Claude, o dono não escolheu, a
	# partir do Cavaleiro do Crisol (Elden Ring: 2.782 de vida, postura alta, pisão sempre seguido
	# do mergulho), da Margit (golpe que espera no alto, sequências longas, adaga em quem bebe o
	# frasco) e do Artorias (Dark Souls: sem pausa, salta em quem bebe Estus). Abaixo do Rei Goblin
	# na vida e no golpe mais forte (ordem do dono); a dificuldade vem do ritmo, da postura, das
	# emendas e de punir a cura. As aberturas ficam no mínimo que os clipes do corpo permitem.
	&"boss_2":
	{
		"name": "Aldric, the Forsworn Knight",
		"level": 10,
		"health": 2600.0,
		"xp": 2200.0,
		"species": Creature.Species.BANDIT,
		"scene": "res://features/floor/knight_model.tscn",
		"size": 1.35,
		"speed": Vector2(1.8, 5.2),
		# O Cavaleiro do Crisol segura 40% da magia.
		"magic_share": 0.6,
		"phases": 2,
		"poise_share": 0.35,
		"pause": Vector2(0.1, 0.4),
		"second_phase": 0.6,
		"prize": &"oathbreaker",
		"set": BossPrizes.KNIGHT_SET,
		"moves":
		{
			# Na fase 1 os dois cortes emendam no golpe que espera no alto (Margit).
			&"cross_cuts":
			{
				"strikes": [Vector4(0.75, 58.0, 3.3, 150.0), Vector4(1.45, 66.0, 3.3, 150.0)],
				"steps": [Vector3(0.55, 0.75, 0.9), Vector3(1.2, 1.45, 0.9)],
				"recover": 0.9,
				"range": Vector2(0.0, 3.8),
				"weight": 3.0,
				"then": {1: &"held_overhead"},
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
				"then": {2: &"lunging_thrust"},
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
				"then": {2: &"falling_judgement"},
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
		},
	},
	&"boss_3":
	{
		"name": "Mire, the Devouring Slime",
		"level": 8,
		"health": 1700.0,
		"xp": 1300.0,
		"species": Creature.Species.SLIME_BRUTE,
		"trappings": "res://art/bosses/trappings_mire_slime.glb",
		"size": 2.0,
		"speed": Vector2(1.2, 3.4),
		"magic_share": 1.0,
		"phases": 2,
		# Na fase 2 ele se divide: os pedaços são slimes comuns do andar.
		"guards": {2: 3},
		"guard_species": Creature.Species.SLIME,
		"prize": &"mireglass",
		"moves":
		{
			&"body_slam":
			{
				"strikes": [Vector4(1.1, 80.0, 3.4, 360.0)],
				"steps": [Vector3(0.6, 1.1, 5.0)],
				"hop": 2.0,
				"recover": 1.5,
				"range": Vector2(0.0, 6.0),
				"slams": true,
			},
			&"tendril_lash":
			{
				"strikes": [Vector4(0.8, 50.0, 4.2, 120.0), Vector4(1.5, 50.0, 4.2, 120.0)],
				"recover": 1.1,
				"range": Vector2(0.0, 4.4),
			},
			&"flood_wave":
			{
				"strikes": [Vector4(1.3, 70.0, 6.0, 360.0)],
				"recover": 1.6,
				"range": Vector2(0.0, 6.0),
				"phase": 2,
				"slams": true,
			},
		},
	},
	&"mini_island":
	{
		"name": "The Sunken Guardian",
		"level": 7,
		"health": 1250.0,
		"xp": 900.0,
		"species": Creature.Species.BANDIT,
		"size": 1.4,
		"speed": Vector2(1.2, 3.4),
		"magic_share": 0.8,
		"phases": 1,
		"prize": &"tidewarden",
		"trappings": "res://art/bosses/trappings_sunken_guard.glb",
		"outfit":
		{
			"weapon": "lanca",
			"stone": true,
			"clips":
			{
				&"stone_sweep": [["melee/Great_Horizontal", 10.0 / 30.0]],
				&"spear_rush": [["melee/Great_Thrust_Long", 12.0 / 30.0]],
				&"tide_stomp": [["melee/Great_Smash", 17.0 / 30.0]],
			},
		},
		"moves":
		{
			&"stone_sweep":
			{
				"strikes": [Vector4(0.9, 55.0, 3.6, 180.0)],
				"recover": 1.2,
				"range": Vector2(0.0, 3.8),
			},
			&"spear_rush":
			{
				"strikes": [Vector4(0.95, 60.0, 3.0, 40.0)],
				"steps": [Vector3(0.7, 0.95, 5.0)],
				"recover": 1.2,
				"range": Vector2(3.5, 7.5),
			},
			&"tide_stomp":
			{
				"strikes": [Vector4(1.2, 70.0, 4.0, 360.0)],
				"recover": 1.6,
				"range": Vector2(0.0, 3.6),
				"slams": true,
			},
		},
	},
	&"mini_east":
	{
		"name": "Varric, the Bandit Captain",
		"level": 6,
		"health": 1120.0,
		"xp": 750.0,
		"species": Creature.Species.BANDIT,
		"size": 1.12,
		"speed": Vector2(1.5, 5.0),
		"magic_share": 1.0,
		"phases": 1,
		"prize": &"captains_warrant",
		"trappings": "res://art/bosses/trappings_bandit_captain.glb",
		"outfit":
		{
			"weapon": "espada_longa",
			"wears": [&"sobretudo_couro", &"botas_couro", &"luvas_couro"],
			"clips":
			{
				&"quick_cuts": [["melee/Slash_Diagonal", 0.27], ["melee/Slash_Horizontal", 0.23]],
				&"dust_kick": [["combat/Kick_Front", 0.36]],
				&"running_cut": [["melee/Run_Slash", 12.0 / 30.0]],
			},
		},
		"moves":
		{
			&"quick_cuts":
			{
				"strikes": [Vector4(0.7, 35.0, 2.6, 130.0), Vector4(1.15, 40.0, 2.6, 130.0)],
				"recover": 1.0,
				"range": Vector2(0.0, 3.0),
			},
			&"dust_kick":
			{
				"strikes": [Vector4(0.7, 25.0, 2.2, 70.0)],
				"recover": 0.9,
				"range": Vector2(0.0, 2.4),
			},
			&"running_cut":
			{
				"strikes": [Vector4(0.9, 60.0, 2.8, 90.0)],
				"steps": [Vector3(0.6, 0.9, 5.0)],
				"recover": 1.3,
				"range": Vector2(3.0, 7.0),
			},
		},
	},
	&"mini_north":
	{
		"name": "Frostmane, Alpha of the Pack",
		"level": 5,
		"health": 1000.0,
		"xp": 600.0,
		"species": Creature.Species.WOLF,
		"trappings": "res://art/bosses/trappings_alpha_wolf.glb",
		"size": 1.9,
		"speed": Vector2(2.0, 7.0),
		"magic_share": 1.0,
		"phases": 1,
		"guards": {1: 2},
		"prize": &"alphas_fang",
		"outfit": {"coat": [Color(1.0, 1.04, 1.12), Color(0.82, 0.86, 0.94)]},
		"moves":
		{
			&"double_bite":
			{
				"strikes": [Vector4(0.7, 35.0, 2.6, 90.0), Vector4(1.2, 35.0, 2.6, 90.0)],
				"recover": 1.0,
				"range": Vector2(0.0, 3.0),
			},
			&"pounce":
			{
				"strikes": [Vector4(0.9, 55.0, 2.4, 120.0)],
				"steps": [Vector3(0.6, 0.9, 7.0)],
				"hop": 1.4,
				"recover": 1.3,
				"range": Vector2(3.0, 9.0),
			},
			&"tail_whirl":
			{
				"strikes": [Vector4(0.8, 40.0, 2.8, 360.0)],
				"recover": 1.1,
				"range": Vector2(0.0, 2.6),
			},
		},
	},
	&"mini_southwest":
	{
		"name": "Ironhide, the Elder Boar",
		"level": 4,
		"health": 920.0,
		"xp": 480.0,
		"species": Creature.Species.BOAR,
		"trappings": "res://art/bosses/trappings_elder_boar.glb",
		"size": 1.9,
		"speed": Vector2(1.6, 6.5),
		"magic_share": 1.0,
		"phases": 1,
		"prize": &"tuskbreaker",
		"moves":
		{
			&"tusk_toss":
			{
				"strikes": [Vector4(0.75, 45.0, 2.8, 100.0)],
				"recover": 1.1,
				"range": Vector2(0.0, 3.0),
			},
			&"long_charge":
			{
				"strikes": [Vector4(1.3, 60.0, 2.6, 70.0)],
				"steps": [Vector3(0.8, 1.3, 11.0)],
				"recover": 1.8,
				"range": Vector2(4.0, 12.0),
			},
			&"trample":
			{
				"strikes": [Vector4(1.1, 50.0, 3.2, 360.0)],
				"recover": 1.3,
				"range": Vector2(0.0, 3.0),
				"slams": true,
			},
		},
	},
	&"mini_south":
	{
		"name": "Grubnik, the Mine Foreman",
		"level": 3,
		"health": 820.0,
		"xp": 350.0,
		"species": Creature.Species.GOBLIN,
		"trappings": "res://art/bosses/trappings_mine_foreman.glb",
		"sheds_shield": true,
		"size": 1.45,
		"speed": Vector2(1.3, 4.2),
		"magic_share": 1.0,
		"phases": 1,
		"prize": &"foremans_maul",
		"moves":
		{
			&"pick_swing":
			{
				"strikes": [Vector4(0.8, 35.0, 2.6, 120.0)],
				"recover": 1.2,
				"range": Vector2(0.0, 3.0),
			},
			&"pick_chop":
			{
				"strikes": [Vector4(1.2, 55.0, 2.8, 50.0)],
				"recover": 1.7,
				"range": Vector2(0.0, 3.2),
				"slams": true,
			},
			&"rock_shove":
			{
				"strikes": [Vector4(1.0, 35.0, 2.4, 70.0)],
				"steps": [Vector3(0.7, 1.0, 4.0)],
				"recover": 1.3,
				"range": Vector2(3.0, 6.0),
			},
		},
	},
}


static func of(boss_id: StringName) -> Dictionary:
	return BOSSES.get(boss_id, {})


## Os golpes que o chefe usa nesta fase (1 ou 2).
static func moves_in_phase(boss_id: StringName, phase: int) -> Dictionary:
	var moves: Dictionary = of(boss_id).get("moves", {})
	var usable: Dictionary = {}

	for move: StringName in moves:
		if moves[move].get("phase", 1) <= phase:
			usable[move] = moves[move]

	return usable


## Os golpes da fase que alcançam a esta distância; com punish, só os que punem, se algum alcança.
static func moves_in_reach(id: StringName, phase: int, distance: float, punish: bool) -> Array:
	var moves: Dictionary = moves_in_phase(id, phase)
	var names: Array = moves.keys().filter(
		func(move: StringName) -> bool:
			var reach: Vector2 = moves[move]["range"]

			return distance >= reach.x and distance <= reach.y
	)
	var punishing: Array = names.filter(
		func(move: StringName) -> bool: return moves[move].get("punishes", false)
	)

	return punishing if punish and not punishing.is_empty() else names


## A parte da vida em que o chefe jura de novo.
static func second_phase_of(id: StringName) -> float:
	return of(id).get("second_phase", SECOND_PHASE_SHARE)


## O que se ganha ao vencer: a arma do chefe, o set dele (se tem) e, no do andar, a chave.
static func rewards_of(boss_id: StringName) -> Array[StringName]:
	var boss: Dictionary = of(boss_id)
	var rewards: Array[StringName] = []

	if boss.is_empty():
		return rewards

	rewards.append(boss["prize"])
	rewards.append_array(boss.get("set", []))

	if boss.get("gives_key", false):
		rewards.append(FLOOR_KEY)

	return rewards
