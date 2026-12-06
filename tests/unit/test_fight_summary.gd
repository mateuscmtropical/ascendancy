extends GutTest
## A linha do placar da luta de balanceamento (FightSummary.line), que também é a legenda do vídeo.


func test_a_fight_still_going_says_it_is_going_not_that_time_ran_out() -> void:
	var summary: FightSummary = FightSummary.new()

	summary.total = 2
	summary.seconds = 3.0

	assert_string_contains(summary.line(), "lutando")
	assert_false(summary.line().contains("tempo esgotado"))


func test_a_fight_that_ends_with_creatures_alive_says_time_ran_out() -> void:
	var summary: FightSummary = FightSummary.new()

	summary.total = 2
	summary.kills = 1
	summary.is_over = true

	assert_string_contains(summary.line(), "tempo esgotado")


func test_a_won_fight_says_won_even_before_it_is_marked_over() -> void:
	var summary: FightSummary = FightSummary.new()

	summary.total = 1
	summary.kills = 1

	assert_string_contains(summary.line(), "venceu")
