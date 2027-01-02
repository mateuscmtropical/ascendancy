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
## - recover: segundos sem atacar depois do último acerto, a abertura para revidar;
## - range: a que distância do herói ele o escolhe (mínima, máxima);
## - steps: avanços (do segundo, ao segundo, até tantos metros), sempre parando no herói;
## - phase: a partir de que fase; hop: altura do salto; slams: levanta poeira onde bate;
## - phases: as fases em que ele sai (em vez de phase); stop: a quanto do herói o avanço para;
## - then: fase -> golpes que podem emendar logo depois, sem abertura (BossChain sorteia); carry:
##   segundos do último acerto até a emenda; link: quanto do começo o golpe pula quando é emendado
##   (o aviso dele nunca fica abaixo de meio segundo);
## - leads: o golpe que vem sempre depois dele, esteja o herói onde estiver; flight: a altura dele
##   no ar, em pontos de segundo e metros (BossSteps);
## - punishes: fecha distância; é o que ele escolhe quando o herói se cura no meio da luta.
## clip: o clipe do golpe, se não tem o nome dele; breaks e chases: responde ao escudo erguido e a
## quem rola (BossChain).
## poses, os golpes em poses do corpo de bicho (PoseClips); throws e falls, no golpe, o que ele
## solta no lugar (BossHazards);
## size é o tamanho sobre o bicho da espécie; scene, o corpo próprio (só quem já o tem; os outros
## vestem o da espécie); trappings, o que ele usa por cima (BossTrappings); sheds_shield, larga o
## escudo do goblin; guards, quantos guardas chegam em cada fase (BossGuards), da espécie dele ou de
## guard_species, e clumsy, se o golpe dele pega neles também; outfit, a roupa e os clipes de quem
## tem corpo de bandido (BossOutfit);
## magic_share, quanto da magia passa; faces, para onde olha à espera (radianos), e rise_turns, em
## que segundo do levantar ele começa a virar para o herói (quem salta do trono), rise_seconds,
## quanto ele leva para levantar, e march, a passada e a que distância do herói ela acaba
## (BossEntrance); set, a roupa que
## deixa além da arma; jewel, o colar ou anel (Jewels); spoils, material e quanto dele; news,
## o que a tela diz depois; sheen, a luz da borda do corpo (BossSheen); fora do
## comum de Boss, poise_share (vida que quebra a postura), pause (espera entre golpes), chain (fase
## -> golpes numa corrente), pace (fase -> ritmo dos golpes, BossTempo; no golpe, parte dele, e
## steady para quem corre sempre no tempo escrito) e phase_shares (a vida em que começa cada fase
## depois da primeira):
## quem a tem mostra a vida em cima da cabeça, uma linha por fase, não pula fase e não apanha
## enquanto troca; arms, a arma de cada fase, e vows, como ele entra na fase (clip, seconds,
## is_quiet: sem estouro), e opens, o golpe com que abre cada uma; rage, o berserk (dano vezes
## damage até most, chance de seguir, espera e a abertura em que ele rodeia o herói).
## turn e commit, quanto ele vira por segundo e quanto antes do acerto para de virar
## (Boss; commit também num golpe só); stance, quanto o corpo dos golpes vai
## à frente dele, para não entrar no herói (BossSteps); voice, os sons próprios. No golpe, with é
## a arma que ele pede e draws a que fica nas mãos. level é o menor nível em que ele luta
## (HeroLevel.met_by).

## Vida em que começa a fase 2 dos três grandes.
const SECOND_PHASE_SHARE: float = 0.5
const FLOOR_KEY: StringName = &"floor_key_1"
const BOSSES: Dictionary[StringName, Dictionary] = {
	&"floor_boss":
	{
		"name": "Grashnak, the Goblin King",
		"level": 12,
		"health": 5200.0,
		"xp": 2400.0,
		"species": Creature.Species.GOBLIN,
		"trappings": "res://art/bosses/trappings_goblin_king.glb",
		"sheen": {"rim": Color(1.0, 0.72, 0.42), "strength": 0.55},
		"size": 2.1,
		"speed": Vector2(1.6, 4.6),
		"magic_share": 0.7,
		"phases": 2,
		# Como o Illfang, com guardas: um no começo, dois quando ele bate no escudo (fase 2).
		"guards": {1: 1, 2: 2},
		"clumsy": true,
		"prize": &"crownsplitter",
		"jewel": &"anel_rei",
		"gives_key": true,
		"poses": "res://features/floor/moves/king_clips.gd",
		"voice": "res://features/floor/beast_voice.gd",
		"sounds": KingMoves.SOUNDS,
		"ribbon": Color(1.0, 0.74, 0.4, 0.5),
		"pause": Vector2(0.2, 0.55),
		"chain": {1: 3, 2: 4},
		"pace": {1: 1.1, 2: 1.22},
		"faces": PI,
		"rise_turns": 1.3,
		"moves": KingMoves.MOVES,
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
		"sheen": {"rim": Color(0.55, 0.74, 1.0), "strength": 0.5},
		"size": 1.35,
		# Dono, 28/12: a corrida como a da luta que ele mandou, baixa e veloz.
		"speed": Vector2(1.8, 7.4),
		"stalk": Vector2(1.8, 3.0),
		# His lunges go this far ahead of him: nearer than that he was inside the hero.
		"stance": 0.7,
		# O Cavaleiro do Crisol segura 40% da magia.
		"magic_share": 0.6,
		"phases": 3,
		# Quebra uma vez por fase (cada uma tem 30% da vida ou mais, e a troca devolve a postura).
		"poise_share": 0.25,
		"pause": Vector2(0.1, 0.4),
		# Dono, 22/12: "muito fácil no nível 20" e "atacando ao contrário do lado que eu estava".
		"turn": 8.0,
		"commit": 0.18,
		# He drives the great sword into the floor before his throne and leaves it there (owner,
		# 2027-01-01), and turns to the hero only after it: where it stands is beside him.
		"rise_seconds": 4.2,
		"rise_turns": 3.3,
		"march": Vector2(1.8, 7.5),
		"shot": BossShot.FROM_THE_THRONE,
		# Dono, 21/12: troca de arma em 70% e berserk em 40%.
		"phase_shares": [0.7, 0.4],
		"chain": {1: 3, 2: 4, 3: 5},
		"arms": {1: KnightArms.DAGGERS, 2: KnightArms.SWORD, 3: KnightArms.SWORD},
		# The one of CALL (tools_src/knight_throne.py): he calls the sword and it flies to his hand.
		"vows": {2: {"clip": &"Call_Sword", "seconds": 3.8, "is_quiet": true}},
		"opens": {2: &"waltz_reel", 3: &"storm_onset"},
		# Berserk (dono, 21/12: "ataca bastante e dá bastante dano"): cada corrente vai até o fim e
		# troca de arma no meio; teto de 99, nenhum golpe mata de vida cheia.
		"rage":
		{
			"phase": 3,
			"damage": 1.25,
			"most": 99.0,
			"go_on": 1.0,
			"pause": Vector2(0.0, 0.1),
			# Dono, 01/01: no fim da corrente ele não cansa, anda em volta e estuda o herói.
			"opening": 1.9,
		},
		# Dono, 01/01: o golpe "sai lento" e ele "fica muito tempo parado depois".
		"hold_chance": 0.0,
		"hurry": 1.7,
		"returns": KnightReturns.BY_CLIP,
		"voice": "res://features/floor/knight_voice.gd",
		"music":
		{
			"main": "res://art/audio/music/temas/aldric_theme.ogg",
			"climax": "res://art/audio/music/temas/aldric_climax.ogg",
			"climax_phase": 3,
			"climax_offset": 42.785,
			"coda": "res://art/audio/music/temas/aldric_coda.ogg",
		},
		"prize": &"oathbreaker",
		"set": BossPrizes.KNIGHT_SET,
		"moves": KnightMoves.MOVES,
	},
	&"boss_3":
	{
		"name": "Mire, the Devouring Slime",
		"level": 8,
		"health": 3400.0,
		"xp": 1300.0,
		"species": Creature.Species.SLIME_BRUTE,
		"trappings": "res://art/bosses/trappings_mire_slime.glb",
		"poses": "res://features/floor/moves/mire_clips.gd",
		"voice": "res://features/floor/beast_voice.gd",
		"sounds": MireMoves.SOUNDS,
		"sheen": {"rim": Color(0.62, 1.0, 0.5), "strength": 0.32, "is_gel": true},
		"size": 1.4,
		"speed": Vector2(1.4, 4.2),
		"magic_share": 1.0,
		"phases": 2,
		"ribbon": Color(0.55, 0.92, 0.38, 0.4),
		"pause": Vector2(0.35, 0.8),
		"chain": {1: 3, 2: 4},
		"pace": {1: 1.08, 2: 1.2},
		# Na fase 2 ele se divide: os pedaços são slimes comuns do andar.
		"guards": {2: 2},
		"guard_species": Creature.Species.SLIME,
		"clumsy": true,
		"prize": &"mireglass",
		# Cresceu no poço onde o ferro da Corrente enferruja (andar1_completo.md, §8).
		"spoils": {&"chain_iron": 8},
		"moves": MireMoves.MOVES,
	},
	&"mini_island":
	{
		"name": "The Sunken Guardian",
		"level": 7,
		"health": 2150.0,
		"xp": 900.0,
		"species": Creature.Species.BANDIT,
		"size": 1.4,
		"speed": Vector2(1.2, 3.4),
		"magic_share": 0.8,
		"phases": 2,
		"ribbon": Color(0.45, 0.95, 0.85, 0.5),
		"pause": Vector2(0.45, 1.0),
		"chain": {1: 3, 2: 4},
		"pace": {1: 1.12, 2: 1.28},
		"prize": &"tidewarden",
		"jewel": &"colar_lago",
		"trappings": "res://art/bosses/trappings_sunken_guard.glb",
		"outfit":
		{
			"weapon": "lanca",
			"two_handed": true,
			"stone": true,
			"clips": GuardianMoves.CLIPS,
			"moves": GuardianMoves.MOVES,
			"motion": preload("res://features/floor/moves/guardian_motion.tres"),
		},
		"moves": GuardianMoves.MOVES,
	},
	&"mini_east":
	{
		"name": "Varric, the Bandit Captain",
		"level": 6,
		"health": 1900.0,
		"xp": 750.0,
		"species": Creature.Species.BANDIT,
		"size": 1.12,
		"speed": Vector2(1.5, 5.0),
		"magic_share": 1.0,
		"phases": 2,
		"ribbon": Color(1.0, 0.9, 0.78, 0.5),
		"pause": Vector2(0.35, 0.8),
		"chain": {1: 3, 2: 4},
		"pace": {1: 1.12, 2: 1.28},
		"prize": &"captains_warrant",
		# O ferro que ele vendia ao rei.
		"spoils": {&"chain_iron": 4},
		"news": "On him, the key to the sluice behind his fort",
		"trappings": "res://art/bosses/trappings_bandit_captain.glb",
		"outfit":
		{
			"weapon": "espada_do_capitao",
			"wears": [&"sobretudo_couro", &"botas_couro", &"luvas_couro"],
			"clips": VarricMoves.CLIPS,
			"moves": VarricMoves.MOVES,
			"motion": preload("res://features/floor/moves/varric_motion.tres"),
		},
		"moves": VarricMoves.MOVES,
	},
	&"mini_north":
	{
		"name": "Frostmane, Alpha of the Pack",
		"level": 5,
		"health": 1700.0,
		"xp": 600.0,
		"species": Creature.Species.WOLF,
		"trappings": "res://art/bosses/trappings_alpha_wolf.glb",
		"poses": "res://features/floor/moves/frostmane_clips.gd",
		"voice": "res://features/floor/beast_voice.gd",
		"sounds": FrostmaneMoves.SOUNDS,
		"sheen": {"rim": Color(0.62, 0.82, 1.0), "strength": 0.32},
		"size": 2.6,
		"speed": Vector2(1.9, 7.0),
		"magic_share": 1.0,
		"phases": 2,
		"ribbon": Color(0.6, 0.88, 1.0, 0.65),
		"pause": Vector2(0.3, 0.8),
		"chain": {1: 3, 2: 4},
		"pace": {1: 1.12, 2: 1.28},
		"guards": {2: 2},
		"prize": &"alphas_fang",
		"outfit": {"coat": [Color(1.0, 1.04, 1.12), Color(0.82, 0.86, 0.94)]},
		"moves": FrostmaneMoves.MOVES,
	},
	&"mini_southwest":
	{
		"name": "Ironhide, the Elder Boar",
		"level": 4,
		"health": 1650.0,
		"xp": 480.0,
		"species": Creature.Species.BOAR,
		"trappings": "res://art/bosses/trappings_elder_boar.glb",
		"sheen": {"rim": Color(0.9, 0.95, 1.0), "strength": 0.25},
		"size": 1.9,
		"speed": Vector2(1.6, 6.5),
		"magic_share": 1.0,
		"phases": 2,
		"poses": "res://features/floor/moves/ironhide_clips.gd",
		"voice": "res://features/floor/beast_voice.gd",
		"sounds": IronhideMoves.SOUNDS,
		"ribbon": Color(1.0, 0.82, 0.6, 0.5),
		"pause": Vector2(0.4, 0.9),
		"chain": {1: 3, 2: 4},
		"pace": {1: 1.12, 2: 1.28},
		"prize": &"tuskbreaker",
		# O elo pequeno preso na presa.
		"spoils": {&"chain_iron": 3},
		"moves": IronhideMoves.MOVES,
	},
	&"mini_south":
	{
		"name": "Grubnik, the Mine Foreman",
		"level": 3,
		"health": 1500.0,
		"xp": 350.0,
		"species": Creature.Species.GOBLIN,
		"trappings": "res://art/bosses/trappings_mine_foreman.glb",
		"poses": "res://features/floor/moves/foreman_clips.gd",
		"voice": "res://features/floor/beast_voice.gd",
		"sounds": ForemanMoves.SOUNDS,
		"sheds_shield": true,
		"sheen": {"rim": Color(1.0, 0.76, 0.48), "strength": 0.32},
		"size": 1.5,
		"speed": Vector2(1.3, 4.4),
		"magic_share": 1.0,
		"phases": 2,
		"ribbon": Color(1.0, 0.82, 0.5, 0.5),
		"pause": Vector2(0.3, 0.62),
		"chain": {1: 3, 2: 4},
		"pace": {1: 1.14, 2: 1.28},
		"prize": &"foremans_maul",
		"news": "On him, a map of the hill. East of it, an X",
		"moves": ForemanMoves.MOVES,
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


## Se a barra dele, embaixo da tela, tem uma linha por fase (senão, uma só com um risco).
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
