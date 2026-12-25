extends GutTest
## As missões e o mapa explorado de uma sessão para a outra: o caderno e o mapa de antes são
## largados e outros se abrem do disco, como quem fecha o jogo e volta.

const HUB_SCENE: PackedScene = preload("res://features/hub/hub.tscn")
const SAVE: String = "user://test_saved_progress.cfg"
const BOARS: QuestCatalog.Quest = QuestCatalog.Quest.BOARS
const FIRES: QuestCatalog.Quest = QuestCatalog.Quest.FIRES
const IRON: QuestCatalog.Quest = QuestCatalog.Quest.IRON
const EGG: QuestCatalog.Quest = QuestCatalog.Quest.EGG
const WICK: QuestCatalog.Quest = QuestCatalog.Quest.WICK
const HERE: Vector2 = Vector2(1000.0, -2000.0)

var _kept_path: String


func before_each() -> void:
	_kept_path = BossLedger.path
	BossLedger.path = SAVE
	_wipe()


func after_each() -> void:
	_wipe()
	BossLedger.path = _kept_path


func test_a_quest_goes_on_from_where_it_stopped() -> void:
	var quests: QuestLog = _open_log()

	quests.accept(BOARS)
	quests.count_kill(Creature.Species.BOAR)
	quests.count_kill(Creature.Species.BOAR)
	quests = _open_log()

	assert_eq(quests.state_of(BOARS), QuestLog.State.ACTIVE)
	assert_eq(quests.progress_of(BOARS), 2)

	for kill in 3:
		quests.count_kill(Creature.Species.BOAR)

	assert_eq(_open_log().state_of(BOARS), QuestLog.State.READY)


func test_a_quest_handed_in_never_pays_again() -> void:
	var bag: Inventory = add_child_autofree(Inventory.new())
	var quests: QuestLog = _open_log()
	var paid: int

	bag.add_to_group(Inventory.GROUP)
	quests.achieve(WICK)
	quests.accept(WICK)
	quests.turn_in(WICK)
	paid = bag.coins

	quests = _open_log()
	# O Pavio aceso conta de novo a cada sessão (Spirewick).
	quests.achieve(WICK)
	quests.accept(WICK)
	quests.turn_in(WICK)

	assert_eq(quests.state_of(WICK), QuestLog.State.DONE)
	assert_eq(bag.coins, paid)


## Os faróis acesos se anunciam a cada sessão, antes ou depois de o caderno abrir.
func test_deeds_told_again_are_not_counted_twice() -> void:
	var quests: QuestLog = _open_log()

	quests.accept(FIRES)
	quests.achieve(FIRES)
	quests.achieve(FIRES)

	for is_told_before: bool in [true, false]:
		quests = add_child_autofree(QuestLog.new())

		if is_told_before:
			quests.achieve(FIRES)
			quests.achieve(FIRES)

		quests.open_book()

		if not is_told_before:
			quests.achieve(FIRES)
			quests.achieve(FIRES)

		assert_eq(quests.progress_of(FIRES), 2)
		assert_eq(quests.state_of(FIRES), QuestLog.State.ACTIVE)

	quests.achieve(FIRES)
	assert_eq(quests.state_of(FIRES), QuestLog.State.READY, "the third one is new")


## A missão de juntar não guarda a conta: volta a olhar o que há na bolsa.
func test_a_gathering_quest_looks_at_the_bag_again() -> void:
	var bag: Inventory = add_child_autofree(Inventory.new())
	var quests: QuestLog = _open_log(bag)

	bag.add_item(Temper.IRON, 3)
	quests.accept(IRON)
	assert_eq(quests.state_of(IRON), QuestLog.State.READY)

	quests = _open_log(add_child_autofree(Inventory.new()))
	assert_eq(quests.state_of(IRON), QuestLog.State.ACTIVE, "an empty bag")
	assert_eq(quests.progress_of(IRON), 0)


func test_a_file_from_before_keeps_all_it_had() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.set_value(BossLedger.SECTION, BossLedger.DEFEATED, PackedStringArray(["mine_foreman"]))
	file.set_value("posts", "north_post", true)
	assert_eq(file.save(SAVE), OK)
	Temper.learn()

	var quests: QuestLog = _open_log()

	assert_eq(quests.state_of(IRON), QuestLog.State.DONE, "the smith already knows how")
	assert_eq(quests.state_of(EGG), QuestLog.State.OPEN)
	assert_eq(quests.state_of(BOARS), QuestLog.State.OPEN)
	quests.accept(BOARS)
	assert_true(BossLedger.is_defeated(&"mine_foreman"))
	file.clear()
	assert_eq(file.load(SAVE), OK)
	assert_true(file.get_value("posts", "north_post", false))


func test_what_the_game_does_not_know_is_left_out() -> void:
	var file: ConfigFile = ConfigFile.new()

	file.set_value(QuestLedger.SECTION, "NO_SUCH_QUEST", {"state": "DONE", "progress": 1})
	file.set_value(QuestLedger.SECTION, "BOARS", {"state": "NO_SUCH_STATE", "progress": 1})
	file.set_value(QuestLedger.SECTION, "WOLVES", "torn")
	file.set_value(QuestLedger.SECTION, "SLIMES", {"state": "ACTIVE", "progress": 6})
	assert_eq(file.save(SAVE), OK)

	var quests: QuestLog = _open_log()

	assert_eq(quests.state_of(BOARS), QuestLog.State.OPEN)
	assert_eq(quests.state_of(QuestCatalog.Quest.WOLVES), QuestLog.State.OPEN)
	assert_eq(quests.progress_of(QuestCatalog.Quest.SLIMES), 6)


func test_a_log_nobody_opened_writes_nothing() -> void:
	var quests: QuestLog = add_child_autofree(QuestLog.new())
	var map: ExploredMap = ExploredMap.new()

	quests.accept(BOARS)
	map.reveal_around(HERE)
	map.keep(true)
	assert_false(FileAccess.file_exists(SAVE))
	assert_false(FileAccess.file_exists(ExploredMap.file_path()))


func test_the_map_stays_open_where_the_hero_walked() -> void:
	var map: ExploredMap = _open_map()

	map.reveal_around(HERE)
	map.keep()
	map.reveal_around(-HERE)
	map.keep(true)
	map = ExploredMap.new()
	map.reveal_around(Vector2.ZERO)
	map.open_book()

	assert_eq(map.share_at(HERE), 1.0)
	assert_eq(map.share_at(-HERE), 1.0, "what the first writing was too early for")
	assert_eq(map.share_at(Vector2.ZERO), 1.0, "opened before the file was read")
	assert_eq(map.share_at(Vector2(3000.0, 3000.0)), 0.0)


func test_a_torn_map_file_leaves_the_map_blank_and_working() -> void:
	var file: FileAccess = FileAccess.open(ExploredMap.file_path(), FileAccess.WRITE)

	file.store_string("not a picture")
	file.close()

	var map: ExploredMap = _open_map()

	assert_engine_error_count(4, "the engine says, four times over, that it is no picture")
	map.reveal_around(HERE)
	map.keep(true)
	assert_eq(_open_map().share_at(HERE), 1.0)


func test_the_admin_view_never_reaches_the_disk() -> void:
	var map: ExploredMap = _open_map()

	map.reveal_around(HERE)
	map.reveal_all()
	map.reveal_around(-HERE)
	map.keep(true)
	map = _open_map()
	assert_eq(map.share_at(HERE), 1.0)
	assert_eq(map.share_at(-HERE), 0.0)


## A vila inteira aberta, fechada e aberta outra vez.
func test_the_whole_game_closed_and_opened_again() -> void:
	var hub: Hub = await _open_game()
	var quests: QuestLog = hub.get_node(^"QuestLog")
	var bag: Inventory = hub.get_node(^"Player/Inventory")
	var map: ExploredMap = (hub.get_node(^"Player/WorldMapScreen") as WorldMapScreen).explored
	var paid: int

	quests.accept(BOARS)

	for kill in 5:
		quests.count_kill(Creature.Species.BOAR)

	quests.turn_in(BOARS)
	quests.accept(FIRES)
	quests.achieve(FIRES)
	map.reveal_around(HERE)
	hub.free()

	hub = await _open_game()
	quests = hub.get_node(^"QuestLog")
	bag = hub.get_node(^"Player/Inventory")
	map = (hub.get_node(^"Player/WorldMapScreen") as WorldMapScreen).explored
	paid = bag.coins
	assert_eq(quests.state_of(BOARS), QuestLog.State.DONE)
	quests.accept(BOARS)
	quests.turn_in(BOARS)
	assert_eq(bag.coins, paid, "paid in the other session")
	assert_eq(quests.state_of(FIRES), QuestLog.State.ACTIVE)
	assert_eq(quests.progress_of(FIRES), 1)
	assert_eq(map.share_at(HERE), 1.0)
	hub.free()


func _open_game() -> Hub:
	var hub: Hub = HUB_SCENE.instantiate()

	hub.keeps_progress = true
	add_child(hub)

	# Com herói guardado o jogo já entra sozinho, sem a escolha do corpo.
	if HeroLedger.read().is_empty():
		hub.start_playing(CharacterSelect.Choice.MALE)

	await wait_physics_frames(3)

	return hub


func _open_log(bag: Inventory = null) -> QuestLog:
	var quests: QuestLog = add_child_autofree(QuestLog.new())

	if bag != null:
		quests.watch(bag)

	quests.open_book()

	return quests


func _open_map() -> ExploredMap:
	var map: ExploredMap = ExploredMap.new()

	map.open_book()

	return map


func _wipe() -> void:
	for path: String in [SAVE, ExploredMap.file_path(), HeroLedger.file_path()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
