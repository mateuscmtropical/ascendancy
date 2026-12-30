extends GutTest
## Metas de dificuldade do andar 1 (docs/combate_andar1.md), cada uma como uma luta roteirizada da
## cena de balanceamento (tests/shots/creature_fight.tscn) com o piloto de uma tática: javali fácil,
## slime fácil sozinho e justo em bando, lobo pede escudo ou esquiva, goblin pede magia, bandido
## pede esperar a abertura depois do corte dele (o broquel segura de frente); um bando
## custa esforço de verdade a quem joga direito e dois bandos derrubam. Mudou um
## número de bicho ou do jogador e a dificuldade saiu da meta: um destes falha. Cada luta roda
## num processo do Godot à parte, com --fixed-fps 60 (passo fixo de 1/60 s, sem relógio de parede,
## mais rápido que o tempo real) e a semente de CreatureFight.FIGHT_SEED: a mesma luta dá o mesmo
## placar em toda corrida. No mesmo processo do GUT o quadro depende do relógio de parede e dos
## outros testes, e o placar variava de corrida em corrida.

const FIGHT_SCENE_PATH: String = "res://tests/shots/creature_fight.tscn"
const FIXED_FPS: String = "60"
const NL: String = "\n"
## Sementes da luta de escudo contra o bando de slimes: numa semente só ela ficava na beira (5 a 7
## vitórias em 10 sementes), e a meta passa a ser vencer ao menos metade delas. Espaçadas: cada
## bicho sorteia com semente + índice, e sementes vizinhas dividiriam quase todos os sorteios.
## Seis sementes e "metade": números do Claude (o dono deixou decidir, 16/12).
const SLIME_GUARD_SEEDS: Array[int] = [1000, 2000, 3000, 4000, 5000, 6000]
## As mesmas contra a espada simples. Sete sementes, a mediana e "perde no máximo duas": números do
## Claude.
const SLIME_GROUP_SEEDS: Array[int] = [1, 1000, 2000, 3000, 4000, 5000, 6000]
## A goblin camp against sword and shield. Six seeds and "wins one at most": Claude's numbers.
const GOBLIN_GUARD_SEEDS: Array[int] = [1000, 2000, 3000, 4000, 5000, 6000]
## Three bandits against the plain sword. Twelve seeds, the mean and "loses two at most": Claude's
## numbers.
const BANDIT_SWORD_SEEDS: Array[int] = [
	1, 1000, 1100, 2000, 3000, 4000, 5000, 6000, 7000, 8000, 9000, 10000
]
const SPECIES_ARGUMENT: Dictionary[Creature.Species, String] = {
	Creature.Species.BOAR: "boar",
	Creature.Species.SLIME: "slime",
	Creature.Species.WOLF: "wolf",
	Creature.Species.GOBLIN: "goblin",
	Creature.Species.BANDIT: "bandit",
}
const TACTIC_ARGUMENT: Dictionary[CreatureFight.Tactic, String] = {
	CreatureFight.Tactic.SWORD: "sword",
	CreatureFight.Tactic.GUARD: "guard",
	CreatureFight.Tactic.MAGIC: "magic",
}


func test_a_plain_sword_beats_a_boar_losing_well_under_half_the_health() -> void:
	var summary: FightSummary = _fight(Creature.Species.BOAR, CreatureFight.Tactic.SWORD, 1)

	assert_true(summary.has_player_won(), summary.line())
	assert_lt(summary.health_lost_share, 0.4, summary.line())


func test_two_boars_charging_cost_a_plain_sword_real_effort() -> void:
	var summary: FightSummary = _fight(Creature.Species.BOAR, CreatureFight.Tactic.SWORD, 2)

	assert_true(summary.has_player_won(), summary.line())
	assert_gt(summary.health_lost_share, 0.27, "a investida pesa: " + summary.line())


func test_a_plain_sword_beats_a_lone_slime_almost_untouched() -> void:
	var summary: FightSummary = _fight(Creature.Species.SLIME, CreatureFight.Tactic.SWORD, 1)

	assert_true(summary.has_player_won(), summary.line())
	assert_lt(summary.health_lost_share, 0.15, summary.line())


## Since every blow of the hand takes at least 70% of its full damage (CreatureBlows), the floor-1
## creatures are easy on purpose (owner: a level 1 player has to be able to beat them).
## One seed alone is a lottery: on the same code the pilot lost from 0% to 92% of the health
## (measured on 2026-12-20, seven seeds), and another processor changes which seed is the lucky one.
func test_a_slime_group_falls_to_a_plain_sword_in_most_fights() -> void:
	var fights: Array = SLIME_GROUP_SEEDS.map(
		func(fight_seed: int) -> FightSummary:
			return _fight(Creature.Species.SLIME, CreatureFight.Tactic.SWORD, 5, 1, fight_seed)
	)
	var won: Array = fights.filter(func(fight: FightSummary) -> bool: return fight.has_player_won())
	var losses: Array = fights.map(
		func(fight: FightSummary) -> float: return fight.health_lost_share
	)

	losses.sort()
	@warning_ignore("integer_division")
	assert_lt(losses[losses.size() / 2], 0.5, "metade das lutas custa menos de meia vida")
	assert_gte(won.size(), fights.size() - 2, "e quase todas são vitória")


func test_shield_and_dodge_cut_through_a_slime_group_with_real_effort() -> void:
	var fights: Array = SLIME_GUARD_SEEDS.map(
		func(fight_seed: int) -> FightSummary:
			return _fight(Creature.Species.SLIME, CreatureFight.Tactic.GUARD, 5, 1, fight_seed)
	)
	var won: Array = fights.filter(func(fight: FightSummary) -> bool: return fight.has_player_won())

	assert_gte(won.size() * 2, fights.size(), "vence ao menos metade das lutas")
	assert_true(
		won.all(func(fight: FightSummary) -> bool: return fight.health_lost_share > 0.15),
		"e cada vitória custa esforço"
	)


func test_two_slime_groups_bring_down_shield_and_dodge() -> void:
	var summary: FightSummary = _fight(Creature.Species.SLIME, CreatureFight.Tactic.GUARD, 5, 2)

	assert_true(summary.has_player_died, summary.line())


func test_shield_and_dodge_beat_two_wolves_losing_under_half_the_health() -> void:
	var summary: FightSummary = _fight(Creature.Species.WOLF, CreatureFight.Tactic.GUARD, 2)

	assert_true(summary.has_player_won(), summary.line())
	assert_lt(summary.health_lost_share, 0.5, summary.line())


func test_shield_and_dodge_beat_a_whole_wolf_pack_with_real_effort() -> void:
	var summary: FightSummary = _fight(Creature.Species.WOLF, CreatureFight.Tactic.GUARD, 4)

	assert_true(summary.has_player_won(), summary.line())
	assert_gt(summary.health_lost_share, 0.3, summary.line())


func test_two_wolf_packs_bring_down_shield_and_dodge() -> void:
	var summary: FightSummary = _fight(Creature.Species.WOLF, CreatureFight.Tactic.GUARD, 4, 2)

	assert_true(summary.has_player_died, summary.line())


## One seed alone is a lottery here too: with the faster combo of the hero the pilot wins one fight
## in eight (measured on 2026-12-25, none in eight before it).
func test_a_goblin_camp_beats_sword_and_shield_in_most_fights() -> void:
	var fights: Array = GOBLIN_GUARD_SEEDS.map(
		func(fight_seed: int) -> FightSummary:
			return _fight(Creature.Species.GOBLIN, CreatureFight.Tactic.GUARD, 4, 1, fight_seed)
	)
	var won: Array = fights.filter(func(fight: FightSummary) -> bool: return fight.has_player_won())

	assert_lte(won.size(), 1, "o acampamento pede magia")


func test_a_goblin_pulled_away_alone_falls_to_sword_and_shield() -> void:
	var summary: FightSummary = _fight(Creature.Species.GOBLIN, CreatureFight.Tactic.GUARD, 1)

	assert_true(summary.has_player_won(), summary.line())


func test_fireballs_win_against_a_goblin_camp() -> void:
	var summary: FightSummary = _fight(Creature.Species.GOBLIN, CreatureFight.Tactic.MAGIC, 4)

	assert_true(summary.has_player_won(), summary.line())


func test_two_goblin_camps_bring_down_even_fireballs() -> void:
	var summary: FightSummary = _fight(Creature.Species.GOBLIN, CreatureFight.Tactic.MAGIC, 4, 2)
	# More than a whole health bar lost also counts as brought down: with the stagger of a blow
	# taken (PlayerStagger) the pilot sometimes outlives the second camp only because the level
	# gained in the middle of the fight refilled the bar.
	var is_brought_down: bool = summary.has_player_died or summary.health_lost_share >= 1.0

	assert_true(is_brought_down, summary.line())


## The bandit targets follow the lighter weapons of e3145cd and the blow floor: a plain sword now
## gets through the camp, but only just.
## Twelve seeds and the mean: one fight alone went from 26% to 85% of the health on the same code
## (measured on 2026-12-21; mean 68% before the new sword strings and 61% after).
func test_a_bandit_camp_costs_a_plain_sword_most_of_the_health() -> void:
	var fights: Array = BANDIT_SWORD_SEEDS.map(
		func(fight_seed: int) -> FightSummary:
			return _fight(Creature.Species.BANDIT, CreatureFight.Tactic.SWORD, 3, 1, fight_seed)
	)
	var won: Array = fights.filter(func(fight: FightSummary) -> bool: return fight.has_player_won())
	var lost: float = fights.reduce(
		func(sum: float, fight: FightSummary) -> float: return sum + fight.health_lost_share, 0.0
	)

	assert_gt(lost / fights.size(), 0.5, "em média custa mais de meia vida")
	assert_gte(won.size(), fights.size() - 2, "e quase todas são vitória")


func test_waiting_for_the_opening_beats_a_bandit_camp_with_real_effort() -> void:
	var summary: FightSummary = _fight(Creature.Species.BANDIT, CreatureFight.Tactic.GUARD, 3)

	assert_true(summary.has_player_won(), summary.line())
	assert_between(summary.health_lost_share, 0.15, 0.6, summary.line())


func test_two_bandit_camps_bring_down_shield_and_dodge() -> void:
	var summary: FightSummary = _fight(Creature.Species.BANDIT, CreatureFight.Tactic.GUARD, 3, 2)

	assert_true(summary.has_player_died, summary.line())


func test_the_same_fight_twice_gives_the_same_scoreboard() -> void:
	var first: FightSummary = _fight(Creature.Species.WOLF, CreatureFight.Tactic.GUARD, 2)
	var second: FightSummary = _fight(Creature.Species.WOLF, CreatureFight.Tactic.GUARD, 2)

	assert_eq(second.to_data(), first.to_data(), "a luta tem de ser reproduzível")


func _fight(
	species: Creature.Species,
	tactic: CreatureFight.Tactic,
	pack_size: int,
	groups: int = 1,
	fight_seed: int = CreatureFight.FIGHT_SEED
) -> FightSummary:
	var arguments: PackedStringArray = [
		"--headless",
		"--render-thread",
		"safe",
		"--audio-driver",
		"Dummy",
		"--fixed-fps",
		FIXED_FPS,
		"--path",
		ProjectSettings.globalize_path("res://"),
		FIGHT_SCENE_PATH,
		"--",
		"--creature=%s" % SPECIES_ARGUMENT[species],
		"--tactic=%s" % TACTIC_ARGUMENT[tactic],
		"--pack=%d" % pack_size,
		"--groups=%d" % groups,
		"%s%d" % [CreatureFight.SEED_ARGUMENT, fight_seed],
	]
	var output: Array = []
	var summary: FightSummary

	OS.execute(OS.get_executable_path(), arguments, output)
	summary = _summary_in(output[0])
	gut.p(summary.line())

	return summary


## O placar que a luta imprimiu (a linha CreatureFight.DATA_PREFIX); sem ela, a luta falhou.
func _summary_in(text: String) -> FightSummary:
	var lines: Array = Array(text.split(NL)).filter(
		func(line: String) -> bool: return line.begins_with(CreatureFight.DATA_PREFIX)
	)

	assert_eq(lines.size(), 1, "a luta não imprimiu o placar: " + text.right(600))

	return FightSummary.from_data(
		JSON.parse_string(lines[0].trim_prefix(CreatureFight.DATA_PREFIX))
	)
