extends GutTest
## Metas de dificuldade do andar 1 (docs/combate_andar1.md), cada uma como uma luta roteirizada da
## cena de balanceamento (tests/shots/creature_fight.tscn) com o piloto de uma tática: javali fácil,
## slime fácil sozinho e justo em bando, lobo pede escudo ou esquiva, goblin pede magia, bandido
## pede esperar a abertura depois do corte dele (o broquel segura de frente); um bando
## custa esforço de verdade a quem joga direito e dois bandos derrubam. Mudou um
## número de bicho ou do jogador e a dificuldade saiu da meta: um destes falha. O tempo corre
## FAST_FORWARD vezes mais rápido, com o mesmo passo de física de 1/60 s do jogo.

const FIGHT_SCENE: PackedScene = preload("res://tests/shots/creature_fight.tscn")
const FAST_FORWARD: int = 6
## Folga de tempo real para uma luta inteira (CreatureFight.MAX_SECONDS de jogo).
const REAL_SECONDS_LIMIT: float = 120.0
const RANDOM_SEED: int = 11

var _time_scale: float
var _ticks_per_second: int
var _max_steps: int


func before_each() -> void:
	_time_scale = Engine.time_scale
	_ticks_per_second = Engine.physics_ticks_per_second
	_max_steps = Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = _ticks_per_second * FAST_FORWARD
	Engine.time_scale = FAST_FORWARD
	Engine.max_physics_steps_per_frame = _max_steps * FAST_FORWARD
	seed(RANDOM_SEED)


func after_each() -> void:
	Engine.time_scale = _time_scale
	Engine.physics_ticks_per_second = _ticks_per_second
	Engine.max_physics_steps_per_frame = _max_steps


func test_a_plain_sword_beats_a_boar_losing_under_a_third_of_the_health() -> void:
	var summary: FightSummary = await _fight(Creature.Species.BOAR, CreatureFight.Tactic.SWORD, 1)

	assert_true(summary.has_player_won(), summary.line())
	assert_lt(summary.health_lost_share, 0.3, summary.line())


func test_two_boars_charging_cost_a_plain_sword_real_effort() -> void:
	var summary: FightSummary = await _fight(Creature.Species.BOAR, CreatureFight.Tactic.SWORD, 2)

	assert_true(summary.has_player_won(), summary.line())
	assert_gt(summary.health_lost_share, 0.27, "a investida pesa: " + summary.line())


func test_a_plain_sword_beats_a_lone_slime_almost_untouched() -> void:
	var summary: FightSummary = await _fight(Creature.Species.SLIME, CreatureFight.Tactic.SWORD, 1)

	assert_true(summary.has_player_won(), summary.line())
	assert_lt(summary.health_lost_share, 0.15, summary.line())


func test_a_slime_group_is_a_fair_fight_for_a_plain_sword() -> void:
	var summary: FightSummary = await _fight(Creature.Species.SLIME, CreatureFight.Tactic.SWORD, 5)

	assert_true(summary.has_player_won(), summary.line())
	assert_gt(summary.health_lost_share, 0.15, "o bando cobra vida: " + summary.line())


func test_shield_and_dodge_cut_through_a_slime_group_with_real_effort() -> void:
	var summary: FightSummary = await _fight(Creature.Species.SLIME, CreatureFight.Tactic.GUARD, 5)

	assert_true(summary.has_player_won(), summary.line())
	assert_gt(summary.health_lost_share, 0.15, summary.line())


func test_two_slime_groups_bring_down_shield_and_dodge() -> void:
	var summary: FightSummary = await _fight(
		Creature.Species.SLIME, CreatureFight.Tactic.GUARD, 5, 2
	)

	assert_true(summary.has_player_died, summary.line())


func test_two_wolves_bring_down_a_plain_sword_or_leave_it_nearly_dead() -> void:
	var summary: FightSummary = await _fight(Creature.Species.WOLF, CreatureFight.Tactic.SWORD, 2)

	assert_true(summary.has_player_died or summary.health_lost_share > 0.75, summary.line())


func test_shield_and_dodge_beat_two_wolves_losing_under_half_the_health() -> void:
	var summary: FightSummary = await _fight(Creature.Species.WOLF, CreatureFight.Tactic.GUARD, 2)

	assert_true(summary.has_player_won(), summary.line())
	assert_lt(summary.health_lost_share, 0.5, summary.line())


func test_shield_and_dodge_beat_a_whole_wolf_pack_with_real_effort() -> void:
	var summary: FightSummary = await _fight(Creature.Species.WOLF, CreatureFight.Tactic.GUARD, 4)

	assert_true(summary.has_player_won(), summary.line())
	assert_gt(summary.health_lost_share, 0.3, summary.line())


func test_two_wolf_packs_bring_down_shield_and_dodge() -> void:
	var summary: FightSummary = await _fight(
		Creature.Species.WOLF, CreatureFight.Tactic.GUARD, 4, 2
	)

	assert_true(summary.has_player_died, summary.line())


func test_a_goblin_camp_beats_sword_and_shield() -> void:
	var summary: FightSummary = await _fight(Creature.Species.GOBLIN, CreatureFight.Tactic.GUARD, 4)

	assert_false(summary.has_player_won(), summary.line())


func test_a_goblin_pulled_away_alone_falls_to_sword_and_shield() -> void:
	var summary: FightSummary = await _fight(Creature.Species.GOBLIN, CreatureFight.Tactic.GUARD, 1)

	assert_true(summary.has_player_won(), summary.line())


func test_fireballs_win_against_a_goblin_camp() -> void:
	var summary: FightSummary = await _fight(Creature.Species.GOBLIN, CreatureFight.Tactic.MAGIC, 4)

	assert_true(summary.has_player_won(), summary.line())


func test_two_goblin_camps_bring_down_even_fireballs() -> void:
	var summary: FightSummary = await _fight(
		Creature.Species.GOBLIN, CreatureFight.Tactic.MAGIC, 4, 2
	)

	assert_true(summary.has_player_died, summary.line())


func test_a_bandit_camp_brings_down_a_plain_sword_on_its_buckler() -> void:
	var summary: FightSummary = await _fight(Creature.Species.BANDIT, CreatureFight.Tactic.SWORD, 3)

	assert_true(summary.has_player_died, summary.line())


func test_waiting_for_the_opening_beats_a_bandit_camp_with_real_effort() -> void:
	var summary: FightSummary = await _fight(Creature.Species.BANDIT, CreatureFight.Tactic.GUARD, 3)

	assert_true(summary.has_player_won(), summary.line())
	assert_between(summary.health_lost_share, 0.3, 0.8, summary.line())


func test_two_bandit_camps_bring_down_shield_and_dodge() -> void:
	var summary: FightSummary = await _fight(
		Creature.Species.BANDIT, CreatureFight.Tactic.GUARD, 3, 2
	)

	assert_true(summary.has_player_died, summary.line())


func _fight(
	species: Creature.Species, tactic: CreatureFight.Tactic, pack_size: int, groups: int = 1
) -> FightSummary:
	var fight: CreatureFight = FIGHT_SCENE.instantiate()

	fight.is_standalone = false
	fight.species = species
	fight.tactic = tactic
	fight.pack_size = pack_size
	fight.groups = groups
	add_child_autofree(fight)
	await wait_for_signal(fight.finished, REAL_SECONDS_LIMIT)
	gut.p(fight.summary().line())

	return fight.summary()
