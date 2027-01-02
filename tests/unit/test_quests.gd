extends GutTest
## As missões: aceitar, contar os bichos certos que o jogador derruba, ficar pronta, entregar e
## receber moedas e XP; o sinal sobre quem pede, os botões da conversa e o rastreador.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOARS: QuestCatalog.Quest = QuestCatalog.Quest.BOARS

var _player: PlayerController
var _log: QuestLog
var _dialog: QuestDialog


func before_each() -> void:
	_player = PLAYER_SCENE.instantiate()
	add_child_autofree(_player)
	_log = QuestLog.new()
	add_child_autofree(_log)
	_dialog = QuestDialog.new()
	_dialog.quest_log = _log
	add_child_autofree(_dialog)


func after_each() -> void:
	get_tree().paused = false


func test_only_the_asked_creatures_count_and_only_once_accepted() -> void:
	var goal: int = QuestCatalog.QUESTS[BOARS]["count"]

	_log.count_kill(Creature.Species.BOAR)
	assert_eq(_log.progress_of(BOARS), 0, "sem aceitar não conta")

	_log.accept(BOARS)
	_log.count_kill(Creature.Species.WOLF)
	_log.count_kill(Creature.Species.BOAR)
	assert_eq(_log.progress_of(BOARS), 1, "lobo não é javali")

	for kill in goal - 1:
		_log.count_kill(Creature.Species.BOAR)

	assert_eq(_log.state_of(BOARS), QuestLog.State.READY)


func test_the_slime_quest_counts_the_brute_too() -> void:
	_log.accept(QuestCatalog.Quest.SLIMES)
	_log.count_kill(Creature.Species.SLIME_BRUTE)

	assert_eq(_log.progress_of(QuestCatalog.Quest.SLIMES), 1)


func test_handing_in_pays_coins_and_xp_once() -> void:
	var inventory: Inventory = _player.get_node("Inventory")
	var combat: PlayerCombat = _player.get_node("PlayerCombat")
	var coins: int = inventory.coins
	var data: Dictionary = QuestCatalog.QUESTS[BOARS]

	_log.accept(BOARS)
	_log.turn_in(BOARS)
	assert_eq(inventory.coins, coins, "não paga antes de pronta")

	_finish(BOARS)
	_log.turn_in(BOARS)
	_log.turn_in(BOARS)

	assert_eq(_log.state_of(BOARS), QuestLog.State.DONE)
	assert_eq(inventory.coins, coins + int(data["coins"]), "paga uma vez só")
	assert_almost_eq(combat.xp, float(data["xp"]), 0.01)


func test_the_mark_over_the_giver_shows_offer_then_return() -> void:
	var giver: QuestGiver = QuestGiver.new(BOARS, _log, _dialog)

	add_child_autofree(giver)
	assert_eq(giver.mark(), "!", "missão para oferecer")

	_log.accept(BOARS)
	assert_eq(giver.mark(), "", "em andamento")

	_finish(BOARS)
	assert_eq(giver.mark(), "?", "volte para entregar")


func test_the_dialog_offers_then_hands_in() -> void:
	_dialog.open_for(BOARS)
	assert_true(get_tree().paused, "a conversa pausa o jogo")
	assert_eq(_dialog.button_texts(), PackedStringArray(["Not now", "Accept"]))

	_dialog.accept()
	assert_false(_dialog.visible)
	assert_eq(_log.state_of(BOARS), QuestLog.State.ACTIVE)

	_finish(BOARS)
	_dialog.open_for(BOARS)
	assert_eq(_dialog.button_texts(), PackedStringArray(["Hand in"]))

	_dialog.hand_in()
	assert_eq(_log.state_of(BOARS), QuestLog.State.DONE)
	assert_false(get_tree().paused)


func test_the_tracker_lists_running_quests_with_their_score() -> void:
	var tracker: QuestTracker = QuestTracker.new(_log)

	add_child_autofree(tracker)
	assert_eq(tracker.lines().size(), 0, "sem missão, nada")

	_log.accept(BOARS)
	_log.count_kill(Creature.Species.BOAR)

	assert_eq(tracker.lines()[0], QuestCatalog.QUESTS[BOARS]["title"])
	assert_string_contains(tracker.lines()[1], "1/%d" % QuestCatalog.QUESTS[BOARS]["count"])

	_finish(BOARS)
	assert_string_contains(tracker.lines()[1], "Return to")


func test_tracker_slots_keep_order_and_reset_ready_color_after_a_hand_in() -> void:
	var tracker := QuestTracker.new(_log)
	add_child_autofree(tracker)
	_log.accept(BOARS)
	_log.accept(QuestCatalog.Quest.SLIMES)
	var first_goal := tracker._list.get_child(1) as Label
	var first: QuestCatalog.Quest = _log.running()[0]
	var next: QuestCatalog.Quest = _log.running()[1]

	_finish(first)
	assert_eq(first_goal.get_theme_color(&"font_color"), QuestTracker.READY_GREEN)
	_log.turn_in(first)
	assert_eq(tracker.lines().size(), 2)
	assert_eq(tracker.lines()[0], QuestCatalog.QUESTS[next]["title"])
	assert_eq(tracker._list.get_child(1), first_goal, "a linha existente pode trocar de missão")
	assert_eq(first_goal.get_theme_color(&"font_color"), InventoryStyle.BEIGE)
	assert_eq(first_goal.get_theme_constant(&"outline_size"), 6)
	_finish(next)
	_log.turn_in(next)
	assert_true(tracker.lines().is_empty())
	assert_false(tracker._list.visible)
	await wait_process_frames(2)
	assert_false(is_instance_valid(first_goal), "as linhas removidas foram liberadas")


func test_a_boar_killed_by_the_player_counts_for_the_farmer() -> void:
	var boar: Creature = Creature.new()

	boar.species = Creature.Species.BOAR
	boar.prey = _player
	boar.ground = func(_x: float, _z: float) -> float: return 0.0
	boar.position = Vector3(1.5, 0.0, 0.0)
	boar.group = [boar]
	add_child_autofree(boar)
	_log.accept(BOARS)
	await wait_physics_frames(2)
	boar.take_world_impact(_blow_at(boar), _player)

	assert_eq(_log.progress_of(BOARS), 1)


func test_every_quest_has_its_giver_title_and_lines() -> void:
	for quest in QuestCatalog.QUESTS:
		var data: Dictionary = QuestCatalog.QUESTS[quest]

		assert_true(data.has("npc") or data.has("spot"), "%s tem quem peça" % data["title"])
		assert_eq((data["lines"] as Dictionary).size(), QuestCatalog.Line.size())


func test_a_deed_done_before_anyone_asks_counts_when_they_do() -> void:
	_log.achieve(QuestCatalog.Quest.WICK)
	assert_eq(_log.state_of(QuestCatalog.Quest.WICK), QuestLog.State.OPEN)
	_log.accept(QuestCatalog.Quest.WICK)
	assert_eq(_log.state_of(QuestCatalog.Quest.WICK), QuestLog.State.READY)


func _finish(quest: QuestCatalog.Quest) -> void:
	if (QuestCatalog.QUESTS[quest]["species"] as Array).is_empty():
		_log.achieve(quest)

		return

	var species: Creature.Species = QuestCatalog.QUESTS[quest]["species"][0]

	while _log.state_of(quest) == QuestLog.State.ACTIVE:
		_log.count_kill(species)


func _blow_at(creature: Creature) -> Impact:
	var center: Vector3 = creature.global_position + Vector3.UP * 0.5

	return Impact.new(center, Vector3.FORWARD, 1.0, 100000.0)


func test_only_goblins_who_climbed_the_barrow_count_as_stowaways() -> void:
	var raider: Node = autofree(Node.new())

	_log.accept(QuestCatalog.Quest.STOWAWAYS)
	_log.count_kill(Creature.Species.GOBLIN_RAGGED, autofree(Node.new()))
	assert_eq(_log.progress_of(QuestCatalog.Quest.STOWAWAYS), 0, "goblin do campo não conta")
	raider.add_to_group(BarrowRaid.BAND)
	_log.count_kill(Creature.Species.GOBLIN_RAGGED, raider)
	assert_eq(_log.progress_of(QuestCatalog.Quest.STOWAWAYS), 1)


## Dois faróis acesos antes de o capitão pedir contam; o terceiro fecha a missão.
func test_the_three_fires_count_one_by_one() -> void:
	_log.achieve(QuestCatalog.Quest.FIRES)
	_log.achieve(QuestCatalog.Quest.FIRES)
	_log.accept(QuestCatalog.Quest.FIRES)
	assert_eq(_log.progress_of(QuestCatalog.Quest.FIRES), 2)
	assert_eq(_log.state_of(QuestCatalog.Quest.FIRES), QuestLog.State.ACTIVE)
	_log.achieve(QuestCatalog.Quest.FIRES)
	assert_eq(_log.state_of(QuestCatalog.Quest.FIRES), QuestLog.State.READY)


func test_the_kite_girl_sews_a_bird_once_her_quest_is_handed_in() -> void:
	var egg: QuestCatalog.Quest = QuestCatalog.Quest.EGG
	var kept_path: String = BossLedger.path

	BossLedger.path = "user://test_kite.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BossLedger.path))

	var kite: GlasshavenKite = add_child_autofree(GlasshavenKite.new())

	kite.follow(_log)
	_log.achieve(egg)
	_log.accept(egg)
	assert_eq(_log.progress_of(egg), 1, "fed before being asked")
	_log.achieve(egg)
	_log.achieve(egg)
	assert_false(kite.is_bird)
	_log.turn_in(egg)
	assert_true(kite.is_bird)
	assert_true((autofree(GlasshavenKite.new()) as GlasshavenKite).is_bird, "still flying later")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BossLedger.path))
	BossLedger.path = kept_path


func test_the_iron_quest_counts_the_bag_takes_the_iron_and_teaches_the_smith() -> void:
	var iron: QuestCatalog.Quest = QuestCatalog.Quest.IRON
	var bag: Inventory = _player.get_node(^"Inventory")
	var kept_path: String = BossLedger.path

	BossLedger.path = "user://test_iron_quest.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BossLedger.path))
	_log.watch(bag)
	bag.add_item(Temper.IRON, 1)
	_log.accept(iron)
	assert_eq(_log.progress_of(iron), 1, "what is already in the bag counts")
	bag.add_item(Temper.IRON, 3)
	assert_eq(_log.state_of(iron), QuestLog.State.READY)
	bag.remove_item(Temper.IRON, 2)
	assert_eq(_log.state_of(iron), QuestLog.State.ACTIVE, "sold in the meantime")
	bag.add_item(Temper.IRON, 2)
	assert_false(Temper.is_known())
	_log.turn_in(iron)
	assert_eq(bag.count_of(Temper.IRON), 1, "three stay with the smith")
	assert_true(Temper.is_known())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BossLedger.path))
	BossLedger.path = kept_path


func test_the_floor_key_is_shown_and_stays_with_the_hero() -> void:
	var key: QuestCatalog.Quest = QuestCatalog.Quest.KEY
	var bag: Inventory = add_child_autofree(Inventory.new())

	assert_eq(QuestCatalog.QUESTS[key]["item"], BossCatalog.FLOOR_KEY)
	_log.watch(bag)
	_log.accept(key)
	assert_eq(_log.state_of(key), QuestLog.State.ACTIVE)
	bag.add_item(BossCatalog.FLOOR_KEY, 1)
	assert_eq(_log.state_of(key), QuestLog.State.READY)
	_log.turn_in(key)
	assert_eq(_log.state_of(key), QuestLog.State.DONE)
	assert_eq(bag.count_of(BossCatalog.FLOOR_KEY), 1)


func test_the_reeve_of_anchorfoot_stands_in_her_square() -> void:
	var ground: Callable = func(_x: float, _z: float) -> float: return 90.0
	var town: Anchorfoot = add_child_autofree(Anchorfoot.new(ground, null, null))

	assert_not_null(town.get_node_or_null(QuestCatalog.QUESTS[QuestCatalog.Quest.KEY]["npc"]))
