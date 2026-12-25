extends GutTest
## Round 2 stutter/loading invariants: UI style & card reuse, deferred settings saves,
## coalesced quest saves, cached VFX resources, staggered tavern spawning and polling offsets.

const TEMP_PROGRESS: String = "user://test_fps_stutters_progress.cfg"


func test_inventory_style_caches_fonts_and_gradients() -> void:
	var font_a: FontVariation = InventoryStyle.font(800)
	var font_b: FontVariation = InventoryStyle.font(800)
	var font_bold: FontVariation = InventoryStyle.font(900)
	var grad_a: GradientTexture2D = InventoryStyle.gradient(3)
	var grad_b: GradientTexture2D = InventoryStyle.gradient(3)
	var grad_gold: GradientTexture2D = InventoryStyle.gradient(5)

	assert_same(font_a, font_b, "same weight reuses FontVariation")
	assert_ne(font_a, font_bold, "different weights keep separate FontVariations")
	assert_same(grad_a, grad_b, "same rarity reuses GradientTexture2D")
	assert_ne(grad_a, grad_gold, "different rarities keep separate gradients")


func test_item_card_and_grids_reuse_nodes_across_refreshes() -> void:
	var inv: Inventory = add_child_autofree(Inventory.new())
	var screen: InventoryScreen = InventoryScreen.new()

	inv.add_item(&"espada_longa", 1)
	inv.add_item(&"bread", 4)
	screen.inventory = inv
	add_child_autofree(screen)
	screen.set_open(true)
	screen.show_tab(ItemCatalog.Tab.WEAPONS)

	var grid: BagGrid = screen.get("_grid") as BagGrid
	var first_card: ItemCard = grid.card_of(screen.shown_items()[0])

	screen.show_tab(ItemCatalog.Tab.CONSUMABLES)
	assert_eq(screen.shown_items(), [&"bread"] as Array[StringName])
	assert_same(grid.card_of(&"bread"), first_card, "tab switch reuses the existing ItemCard node")
	assert_eq(first_card.item, &"bread")
	assert_string_contains(first_card.footer().text, "x4")

	screen.set_open(false)
	get_tree().paused = false


func test_hero_doll_and_totals_reuse_nodes_and_reflect_gear_changes() -> void:
	var inv: Inventory = add_child_autofree(Inventory.new())
	var screen: InventoryScreen = InventoryScreen.new()

	inv.add_item(&"elmo_ferro", 1)
	screen.inventory = inv
	add_child_autofree(screen)
	screen.set_open(true)

	var doll: HeroDoll = screen.find_children("*", "HeroDoll", true, false)[0] as HeroDoll
	var head_tile: Node = doll.get("_tiles").get_node(NodePath(str(ItemCatalog.Slot.HEAD)))

	assert_eq(doll.item_in_tile(ItemCatalog.Slot.HEAD), &"")
	inv.equip(&"elmo_ferro")
	assert_same(
		doll.get("_tiles").get_node(NodePath(str(ItemCatalog.Slot.HEAD))),
		head_tile,
		"equipment update reuses the slot tile node"
	)
	assert_eq(doll.item_in_tile(ItemCatalog.Slot.HEAD), &"elmo_ferro")

	screen.set_open(false)
	get_tree().paused = false


func test_temper_and_gear_roll_fast_parsing_matches_edge_cases() -> void:
	assert_eq(Temper.level_of(&"espada_curta"), 0)
	assert_eq(Temper.level_of(&"espada_curta+1"), 1)
	assert_eq(Temper.level_of(&"espada_curta+9"), 9)
	assert_eq(Temper.level_of(&"espada_curta+0"), 0)
	assert_eq(Temper.level_of(&"espada_curta+10"), 0)
	assert_eq(Temper.level_of(&"+1"), 0)
	assert_eq(Temper.plain(&"espada_curta+2"), &"espada_curta")
	assert_eq(Temper.plain(&"espada_curta"), &"espada_curta")
	assert_eq(GearRoll.kind_of(&"gibao~3~50"), &"gibao")
	assert_eq(GearRoll.kind_of(&"espada_curta+2"), &"espada_curta")


func test_game_settings_defers_save_when_requested_and_flushes() -> void:
	var path_abs: String = ProjectSettings.globalize_path(GameSettings.SETTINGS_PATH)
	var had_file: bool = FileAccess.file_exists(GameSettings.SETTINGS_PATH)
	var backup: PackedByteArray = (
		FileAccess.get_file_as_bytes(GameSettings.SETTINGS_PATH) if had_file else PackedByteArray()
	)
	var was_saving: bool = GameSettings._is_saving_enabled
	var prev_vol: int = GameSettings.chosen_option(GameSettings.Setting.MASTER_VOLUME)

	if FileAccess.file_exists(GameSettings.SETTINGS_PATH):
		DirAccess.remove_absolute(path_abs)

	GameSettings._is_saving_enabled = true
	GameSettings.choose(GameSettings.Setting.MASTER_VOLUME, 42, false)
	assert_eq(GameSettings.chosen_option(GameSettings.Setting.MASTER_VOLUME), 42)
	assert_false(
		FileAccess.file_exists(GameSettings.SETTINGS_PATH),
		"slider drag defers disk write until flush_save"
	)

	GameSettings.flush_save()
	assert_true(FileAccess.file_exists(GameSettings.SETTINGS_PATH), "flush_save writes settings")

	GameSettings._is_saving_enabled = was_saving
	GameSettings.choose(GameSettings.Setting.MASTER_VOLUME, prev_vol)
	if had_file:
		var out: FileAccess = FileAccess.open(GameSettings.SETTINGS_PATH, FileAccess.WRITE)
		out.store_buffer(backup)
		out.close()
	elif FileAccess.file_exists(GameSettings.SETTINGS_PATH):
		DirAccess.remove_absolute(path_abs)


func test_quest_log_skips_redundant_write_on_unchanged_open_and_saves_accept_with_deeds() -> void:
	var kept_path: String = BossLedger.path

	BossLedger.path = TEMP_PROGRESS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PROGRESS))

	var ql: QuestLog = add_child_autofree(QuestLog.new())

	ql.open_book()
	assert_false(FileAccess.file_exists(TEMP_PROGRESS), "no write when nothing changed on open")

	ql.achieve(QuestCatalog.Quest.WICK)
	ql.accept(QuestCatalog.Quest.WICK)
	assert_true(FileAccess.file_exists(TEMP_PROGRESS), "accept with prior deed persists")

	var reloaded: QuestLog = add_child_autofree(QuestLog.new())

	reloaded.open_book()
	assert_eq(reloaded.state_of(QuestCatalog.Quest.WICK), QuestLog.State.READY)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PROGRESS))
	BossLedger.path = kept_path


func test_combat_vfx_and_debris_reuse_shared_resources() -> void:
	var s1: HitSparks = HitSparks.build(Vector3.FORWARD, false)
	var s2: HitSparks = HitSparks.build(Vector3.FORWARD, false)
	var e1: Array[Node] = s1.find_children("*", "CPUParticles3D", false, false)
	var e2: Array[Node] = s2.find_children("*", "CPUParticles3D", false, false)

	assert_same((e1[0] as CPUParticles3D).color_ramp, (e2[0] as CPUParticles3D).color_ramp)
	assert_same((e1[1] as CPUParticles3D).mesh, (e2[1] as CPUParticles3D).mesh)
	s1.free()
	s2.free()

	var inv: Inventory = add_child_autofree(Inventory.new())
	var wheel: QuickUseWheel = QuickUseWheel.new()

	wheel.inventory = inv
	add_child_autofree(wheel)
	var m1: GPUParticles3D = wheel._use_motes()
	var m2: GPUParticles3D = wheel._use_motes()

	assert_same(m1.process_material, m2.process_material)
	assert_same(m1.draw_pass_1, m2.draw_pass_1)
	m1.free()
	m2.free()

	var debris: BlastDebris = add_child_autofree(BlastDebris.new())
	var keeper: ParticleProcessMaterial = debris._shader_keeper

	debris.play(60.0, 0.7)
	assert_same(debris._rocks.process_material, keeper, "BlastDebris mutates process in place")
	assert_almost_eq(keeper.emission_sphere_radius, 60.0 * BlastDebris.LAUNCH_SHARE, 0.01)


func test_tavern_step_frame_staggers_guest_spawns_and_voices_cache_is_isolated() -> void:
	var listener: Node3D = add_child_autofree(Node3D.new())
	var crowd: TavernCrowd = add_child_autofree(TavernCrowd.new())

	crowd.listener = listener
	crowd.real_seconds_per_day = 1440.0
	crowd.time_of_day = 0.75
	listener.global_position = Vector3(3.0, 0.5, -7.0)

	crowd.step_frame(0.016)
	var after_one: int = (
		crowd.guests().filter(func(g: TavernGuest) -> bool: return g.has_model()).size()
	)
	assert_eq(after_one, TavernCrowd.SPAWNS_PER_FRAME, "spawns one guest per frame in gameplay")

	for _step in 20:
		crowd.step_frame(0.016)

	var after_all: int = (
		crowd.guests().filter(func(g: TavernGuest) -> bool: return g.has_model()).size()
	)
	assert_eq(after_all, crowd.guest_count_tonight(), "eventually spawns the full crowd")

	var clips_a: Dictionary[StringName, Array] = TavernVoices.load_clips()

	clips_a.clear()
	var clips_b: Dictionary[StringName, Array] = TavernVoices.load_clips()

	assert_false(clips_b.is_empty(), "mutating returned clips dict does not corrupt cache")


func test_catalog_voices_cache_loaded_streams() -> void:
	var s1: AudioStream = ShopCatalog.voice_of(ShopCatalog.Shop.SMITH, ShopCatalog.Line.GREETING)
	var s2: AudioStream = ShopCatalog.voice_of(ShopCatalog.Shop.SMITH, ShopCatalog.Line.GREETING)
	var q1: AudioStream = QuestCatalog.voice_of(QuestCatalog.Quest.BOARS, QuestCatalog.Line.OFFER)
	var q2: AudioStream = QuestCatalog.voice_of(QuestCatalog.Quest.BOARS, QuestCatalog.Line.OFFER)

	assert_not_null(s1)
	assert_same(s1, s2)
	assert_same(q1, q2)


func test_polling_subsystems_start_with_staggered_phases() -> void:
	var wv: WaterVoices = add_child_autofree(WaterVoices.new())
	var lf: LeafFall = add_child_autofree(LeafFall.new())
	var bs: ButterflySwarm = add_child_autofree(ButterflySwarm.new())
	var wm: WorldMapScreen = add_child_autofree(WorldMapScreen.new())
	var phases: Array[float] = [
		wv._refresh_left,
		lf._refresh_left,
		bs._refresh_left,
		wm._seconds_to_check,
	]
	var unique: Dictionary[float, bool] = {}

	for phase in phases:
		assert_gt(phase, 0.0, "polling timer starts off-phase from frame 0")
		unique[phase] = true

	assert_eq(unique.size(), phases.size(), "each polling subsystem starts on a distinct phase")
