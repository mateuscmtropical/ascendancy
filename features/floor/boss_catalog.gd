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
## - phases: as fases em que ele sai (em vez de phase); stop: a quanto do herói o avanço para;
## - then: fase -> golpes que podem emendar logo depois, sem abertura (BossChain sorteia); carry:
##   segundos do último acerto até a emenda; link: quanto do começo o golpe pula quando é emendado
##   (o aviso dele nunca fica abaixo de meio segundo);
## - punishes: fecha distância; é o que ele escolhe quando o herói se cura no meio da luta.
## size é o tamanho sobre o bicho da espécie; scene, o corpo próprio (só quem já o tem; os outros
## vestem o da espécie); trappings, o que ele usa por cima (BossTrappings); sheds_shield, larga o
## escudo do goblin; guards, quantos guardas chegam em cada fase (BossGuards), da espécie dele ou de
## guard_species; outfit, a roupa e os clipes de quem tem corpo de bandido (BossOutfit);
## magic_share, quanto da magia passa; set, a roupa que deixa além da arma;
## jewel, o colar ou anel (Jewels); fora do comum de Boss,
## poise_share (vida que quebra a postura), pause (espera entre golpes), chain (fase -> golpes numa
## corrente) e phase_shares (a vida em que começa cada fase depois da primeira): quem a tem mostra a
## vida em cima da cabeça, uma linha por fase, não pula fase e não apanha enquanto troca; arms, a
## arma de cada fase, e vows, como ele entra na fase (clip, seconds, is_quiet: sem estouro); rage, o
## berserk (dano vezes damage até most, chance de seguir, espera, e a abertura sem fôlego
## no fim dela, com o clipe de cada arma); turn e commit, quanto ele vira por segundo e quanto antes
## do acerto para de virar (Boss); voice, os sons próprios. No golpe, with é a arma que ele pede e
## draws a que fica nas mãos. level é o menor nível em que ele luta (HeroLevel.met_by).

## Vida em que começa a fase 2 dos três grandes.
const SECOND_PHASE_SHARE: float = 0.5
const FLOOR_KEY: StringName = &"floor_key_1"
const BOSSES: Dictionary[StringName, Dictionary] = {
	&"floor_boss":
	{
		"name": "Grashnak, the Goblin King",
		"level": 12,
		"health": 3900.0,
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
		"jewel": &"anel_rei",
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
	# Mais difícil (dono, 21/12); números do Claude a partir do Cavaleiro do Crisol, da Margit e do
	# Artorias (docs/review/chefes_e_masmorras.md). Abaixo do Rei Goblin (ordem do dono): o ritmo,
	# a postura, as emendas e a cura punida fazem a dificuldade; aberturas no mínimo dos clipes.
	&"boss_2":
	{
		"name": "Aldric, the Forsworn Knight",
		"level": 10,
		"health": 3700.0,
		"xp": 2200.0,
		"species": Creature.Species.BANDIT,
		"scene": "res://features/floor/knight_model.tscn",
		"size": 1.35,
		"speed": Vector2(1.8, 5.2),
		# O Cavaleiro do Crisol segura 40% da magia.
		"magic_share": 0.6,
		"phases": 3,
		# Quebra uma vez por fase (cada uma tem 30% da vida ou mais, e a troca devolve a postura).
		"poise_share": 0.25,
		"pause": Vector2(0.1, 0.4),
		# Dono, 22/12: "muito fácil no nível 20" e "atacando ao contrário do lado que eu estava".
		"turn": 8.0,
		"commit": 0.18,
		# Dono, 21/12: troca de arma em 70% e berserk em 40%.
		"phase_shares": [0.7, 0.4],
		"chain": {1: 2, 2: 3, 3: 5},
		"arms": {1: KnightArms.DAGGERS, 2: KnightArms.SWORD, 3: KnightArms.SWORD},
		"vows": {2: {"clip": &"Draw_Sword", "seconds": 2.2, "is_quiet": true}},
		# Berserk (dono, 21/12: "ataca bastante e dá bastante dano"): cada corrente vai até o fim e
		# troca de arma no meio; teto de 99, nenhum golpe mata de vida cheia.
		"rage":
		{
			"phase": 3,
			"damage": 1.25,
			"most": 99.0,
			"go_on": 1.0,
			"pause": Vector2(0.0, 0.1),
			"opening": 1.9,
			"winded": {KnightArms.DAGGERS: &"Dagger_Winded", KnightArms.SWORD: &"Winded"},
		},
		"voice": "res://features/floor/knight_voice.gd",
		"prize": &"oathbreaker",
		"set": BossPrizes.KNIGHT_SET,
		"moves": KnightMoves.MOVES,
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
		"jewel": &"colar_lago",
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


## Os golpes que o chefe usa nesta fase.
static func moves_in_phase(boss_id: StringName, phase: int) -> Dictionary:
	var moves: Dictionary = of(boss_id).get("moves", {})
	var usable: Dictionary = {}

	for move: StringName in moves:
		var info: Dictionary = moves[move]

		if info["phases"].has(phase) if info.has("phases") else info.get("phase", 1) <= phase:
			usable[move] = info

	return usable


## Os golpes da fase que alcançam a esta distância; com punish, só os que punem, se algum alcança.
## weapon é a que ele tem nas mãos: golpe de outra (with) não sai.
static func moves_in_reach(
	id: StringName, phase: int, distance: float, punish: bool, weapon: StringName = &""
) -> Array:
	var moves: Dictionary = moves_in_phase(id, phase)
	var names: Array = moves.keys().filter(
		func(move: StringName) -> bool:
			var reach: Vector2 = moves[move]["range"]

			var is_at_hand: bool = weapon == &"" or moves[move].get("with", weapon) == weapon

			return is_at_hand and distance >= reach.x and distance <= reach.y
	)
	var punishing: Array = names.filter(
		func(move: StringName) -> bool: return moves[move].get("punishes", false)
	)

	return punishing if punish and not punishing.is_empty() else names


## Se o chefe tem golpe que pune a cura (só ele pune quem se cura).
static func punishes_heals(id: StringName) -> bool:
	return of(id).get("moves", {}).values().any(
		func(move: Dictionary) -> bool: return move.get("punishes", false)
	)


## A parte da vida em que começa a fase (a segunda em diante).
static func share_of_phase(id: StringName, phase: int) -> float:
	return of(id).get("phase_shares", [SECOND_PHASE_SHARE])[phase - 2]


## O berserk do chefe nesta fase (rage); vazio fora dela.
static func rage_of(id: StringName, phase: int) -> Dictionary:
	var rage: Dictionary = of(id).get("rage", {})

	return rage if rage.get("phase", 0) == phase else {}


## Se a vida dele fica em cima da cabeça, uma linha por fase (senão, na barra embaixo da tela).
static func has_stacked_bar(id: StringName) -> bool:
	return of(id).has("phase_shares")


## O que se ganha ao vencer: a arma do chefe, o set e a joia dele (se tem) e, no do andar, a chave.
static func rewards_of(boss_id: StringName) -> Array[StringName]:
	var boss: Dictionary = of(boss_id)
	var rewards: Array[StringName] = []

	if boss.is_empty():
		return rewards

	rewards.append(boss["prize"])
	rewards.append_array(boss.get("set", []))

	if boss.has("jewel"):
		rewards.append(boss["jewel"])

	if boss.get("gives_key", false):
		rewards.append(FLOOR_KEY)

	return rewards
