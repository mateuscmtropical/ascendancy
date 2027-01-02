extends GutTest
## Os oito chefes do andar 1 como dados: a ordem de força e os prêmios que o dono pediu, e golpes
## que dão para ler (aviso, abertura).

## Do mais forte ao mais fraco, na ordem do dono: sudeste, sudoeste, oeste e os mini chefes.
const GREAT_BOSSES: Array[StringName] = [&"floor_boss", &"boss_2", &"boss_3"]
const RARE: int = 3
const EPIC: int = 4
## O menor aviso (segundos de verdade, no ritmo mais rápido da última fase) do golpe que abre a
## corrente e do que emenda.
const LEAST_WARNING: float = 0.4
const LEAST_LINKED_WARNING: float = 0.3
const LEAST_OPENING: float = 0.9


func test_there_are_three_great_bosses_four_mini_bosses_and_the_one_on_the_island() -> void:
	var minis: Array = BossCatalog.BOSSES.keys().filter(
		func(id: StringName) -> bool: return not GREAT_BOSSES.has(id)
	)

	assert_eq(BossCatalog.BOSSES.size(), 8)
	assert_eq(minis.size(), 5)
	assert_has(minis, &"mini_island")


func test_the_strength_follows_the_owner_order() -> void:
	var weakest_great: Dictionary = BossCatalog.of(&"boss_3")

	for index in GREAT_BOSSES.size() - 1:
		var stronger: Dictionary = BossCatalog.of(GREAT_BOSSES[index])
		var weaker: Dictionary = BossCatalog.of(GREAT_BOSSES[index + 1])

		assert_gt(stronger["health"], weaker["health"])
		assert_gt(_hardest_blow(stronger), _hardest_blow(weaker))
		assert_gt(stronger["level"], weaker["level"])

	for id: StringName in BossCatalog.BOSSES:
		if not GREAT_BOSSES.has(id):
			assert_lt(BossCatalog.of(id)["health"], weakest_great["health"], id)
			assert_lt(_hardest_blow(BossCatalog.of(id)), _hardest_blow(weakest_great), id)


## The small bosses get their second wind one place at a time, as each place is built.
func test_the_second_phase_brings_new_moves() -> void:
	for id: StringName in BossCatalog.BOSSES:
		var first: Dictionary = BossCatalog.moves_in_phase(id, 1)
		var new_moves: Array = BossCatalog.moves_in_phase(id, 2).keys().filter(
			func(move: StringName) -> bool: return not first.has(move)
		)

		assert_eq(not new_moves.is_empty(), BossCatalog.of(id)["phases"] > 1, id)

	for id in GREAT_BOSSES:
		assert_gt(BossCatalog.of(id)["phases"], 1, id)


func test_every_blow_warns_and_leaves_an_opening() -> void:
	for id: StringName in BossCatalog.BOSSES:
		var moves: Dictionary = BossCatalog.of(id)["moves"]

		for move: StringName in moves:
			var info: Dictionary = moves[move]
			var what: String = "%s %s" % [id, move]
			var pace: float = _fastest(BossCatalog.of(id), info)

			# O recuo não fere: não precisa avisar nem abrir a guarda.
			if info["strikes"][0].y <= 0.0:
				continue

			assert_gte(info["recover"], LEAST_OPENING, what)

			assert_gte(info["strikes"][0].x / pace, LEAST_WARNING, what)
			assert_gte(
				(info["strikes"][0].x - info.get("link", 0.0)) / pace, LEAST_LINKED_WARNING, what
			)


## Todo chefe liga golpes em toda fase, e todo golpe que emenda existe e sai naquela fase.
func test_every_boss_links_its_blows_in_every_phase() -> void:
	for id: StringName in BossCatalog.BOSSES:
		var info: Dictionary = BossCatalog.of(id)

		for phase in range(1, info["phases"] + 1):
			var moves: Dictionary = BossCatalog.moves_in_phase(id, phase)
			var linking: Array = moves.values().filter(
				func(move: Dictionary) -> bool:
					return not move.get("then", {}).get(phase, []).is_empty()
			)

			assert_gte(moves.size(), 6, "%s, phase %d" % [id, phase])
			assert_gte(info["chain"][phase], 3, "%s, phase %d" % [id, phase])
			assert_gte(linking.size() * 3, moves.size() * 2, "%s, phase %d" % [id, phase])

			for move: Dictionary in linking:
				for next: StringName in move["then"][phase]:
					assert_has(moves, next, "%s, phase %d" % [id, phase])


func test_every_boss_gives_its_own_named_weapon_rare_and_epic_on_the_island() -> void:
	var names: Dictionary[String, bool] = {}

	for id: StringName in BossCatalog.BOSSES:
		var prize: Dictionary = ItemCatalog.info(BossCatalog.of(id)["prize"])

		names[prize["name"]] = true
		assert_eq(prize["tab"], ItemCatalog.Tab.WEAPONS, id)
		assert_eq(prize["rarity"], EPIC if id == &"mini_island" else RARE, id)
		assert_true(ResourceLoader.exists(prize["model"]), prize["model"])

	assert_eq(names.size(), BossCatalog.BOSSES.size(), "no two bosses give the same weapon")


func test_only_the_floor_boss_gives_the_floor_key() -> void:
	for id: StringName in BossCatalog.BOSSES:
		var rewards: Array[StringName] = BossCatalog.rewards_of(id)

		assert_eq(rewards.has(BossCatalog.FLOOR_KEY), id == &"floor_boss", id)

	assert_true(ResourceLoader.exists(ItemCatalog.info(BossCatalog.FLOOR_KEY)["model"]))


func test_the_knight_leaves_a_rare_set_for_every_place_of_the_body() -> void:
	var slots: Dictionary[ItemCatalog.Slot, bool] = {}

	assert_eq(BossCatalog.rewards_of(&"boss_2").slice(1), BossPrizes.KNIGHT_SET)

	for piece in BossPrizes.KNIGHT_SET:
		var card: Dictionary = ItemCatalog.info(piece)

		slots[card["slot"]] = true
		assert_eq(card["tab"], ItemCatalog.Tab.APPAREL, piece)
		assert_eq(card["rarity"], RARE, piece)
		assert_true(ResourceLoader.exists(card["model"]), card["model"])
		assert_eq(card["model"], PlayerOutfit.WORN_PATH % [piece, "male"], "its own model")

	assert_eq(slots.size(), PlayerOutfit.APPAREL_SLOTS.size())


func test_two_bosses_leave_the_best_jewels() -> void:
	assert_has(BossCatalog.rewards_of(&"floor_boss"), &"anel_rei")
	assert_has(BossCatalog.rewards_of(&"mini_island"), &"colar_lago")


func test_only_moves_that_close_in_punish_a_heal() -> void:
	assert_eq(BossCatalog.moves_in_reach(&"boss_2", 1, 3.3, true), [&"viper_lunge"])
	assert_eq(BossCatalog.moves_in_reach(&"boss_2", 1, 3.3, false).size(), 6)
	assert_eq(BossCatalog.moves_in_reach(&"boss_2", 1, 1.0, true).size(), 5, "none reaches: any")


func test_a_chained_blow_never_warns_for_less_than_half_a_second() -> void:
	for move: StringName in KnightMoves.MOVES:
		var info: Dictionary = KnightMoves.MOVES[move]

		var warning: float = info["strikes"][0].x - info.get("link", 0.0)

		assert_gte(warning / info.get("pace", 1.0), 0.499, move)


func test_the_knight_has_six_blows_or_more_with_each_weapon() -> void:
	assert_gte(BossCatalog.moves_in_phase(&"boss_2", 1).size(), 6)
	assert_gte(BossCatalog.moves_in_phase(&"boss_2", 2).size(), 6)


func _fastest(boss: Dictionary, move: Dictionary) -> float:
	var usual: float = boss.get("pace", {}).get(boss["phases"], 1.0)

	return (
		1.0
		if move.get("steady", false)
		else (usual * move.get("pace", 1.0) * (1.0 + BossTempo.SPREAD))
	)


func _hardest_blow(boss: Dictionary) -> float:
	var hardest: float = 0.0

	for move: Dictionary in boss["moves"].values():
		for strike: Vector4 in move["strikes"]:
			hardest = maxf(hardest, strike.y)

	return hardest
