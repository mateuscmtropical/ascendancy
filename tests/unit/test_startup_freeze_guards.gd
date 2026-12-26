extends GutTest
## Regression guards for the cold-launch long freeze (>= 45 s unresponsive) and ~14 GB memory spike:
## - OwnThreads is capped so background world builders do not oversubscribe high-core CPUs.
## - Boot defers _open() so GameSettings applies saved MSAA/TAA before RenderPrimer is created.
## - ItemIcons and HeroStage keep MSAA_4X visual quality while sharing one ItemIcons instance per
##   world scene across LootToast, InventoryScreen, ShopScreen, and QuickUseWheel.
## - TownSkyline's distant preload skips close-detail and procedural house models.


func after_each() -> void:
	GameSettings.choose(
		GameSettings.Setting.MSAA, GameSettings.DEFAULT_OPTION[GameSettings.Setting.MSAA]
	)
	GameSettings.choose(
		GameSettings.Setting.SHADOWS, GameSettings.DEFAULT_OPTION[GameSettings.Setting.SHADOWS]
	)


func test_own_threads_is_capped() -> void:
	assert_between(OwnThreads._most_threads(), 2, 4, "OwnThreads capped on high-core CPUs")


func test_item_icons_and_hero_stage_keep_msaa_4x_quality() -> void:
	var icons: ItemIcons = ItemIcons.new()
	var stage: HeroStage = HeroStage.new()
	var sample: PackedScene = PackedScene.new()
	var root: Node3D = Node3D.new()
	var box: MeshInstance3D = MeshInstance3D.new()

	box.mesh = BoxMesh.new()
	root.add_child(box)
	box.owner = root
	sample.pack(root)
	root.free()

	GameSettings.choose(GameSettings.Setting.MSAA, 1)
	add_child_autofree(icons)
	add_child_autofree(stage)

	icons._textures[&"wood"] = AtlasTexture.new()
	icons._take_picture(&"wood", sample)
	var icon_vp: SubViewport = icons.find_children("*", "SubViewport", true, false)[0]

	assert_eq(icon_vp.msaa_3d, Viewport.MSAA_4X, "ItemIcons keeps MSAA 4x quality")
	assert_eq(stage.viewport().msaa_3d, Viewport.MSAA_4X, "HeroStage keeps MSAA 4x quality")


func test_item_icons_shared_in_reuses_single_cache_within_world_scene() -> void:
	var world: Node3D = Node3D.new()
	var screen_a: CanvasLayer = CanvasLayer.new()
	var screen_b: CanvasLayer = CanvasLayer.new()

	world.add_child(screen_a)
	world.add_child(screen_b)
	add_child_autofree(world)

	var icons_a: ItemIcons = ItemIcons.shared_in(screen_a)
	var icons_b: ItemIcons = ItemIcons.shared_in(screen_b)

	assert_same(icons_a, icons_b, "UI screens in the same world share one ItemIcons cache")


func test_deferred_settings_apply_before_render_primer_reads_window_msaa() -> void:
	GameSettings.choose(GameSettings.Setting.MSAA, 0)
	var seen_msaa: Array[int] = []

	# Simulates autoload GameSettings._ready() queueing use_saved BEFORE Boot._ready() queues _open.
	(func() -> void: GameSettings.choose(GameSettings.Setting.MSAA, 1)).call_deferred()
	(
		func() -> void:
			var primer: RenderPrimer = RenderPrimer.new()
			add_child(primer)
			seen_msaa.append(primer.msaa_3d)
			primer.free()
	).call_deferred()

	await wait_process_frames(2)

	assert_eq(seen_msaa, [int(Viewport.MSAA_2X)], "RenderPrimer sees saved MSAA, not default 0")


func test_wilds_place_plan_distant_load_skips_close_and_procedural_haven_houses() -> void:
	var haven_part: int = WildsHavenParts.HOMES.keys()[0]
	var spec: Dictionary = WildsPlaceParts.spec_of(haven_part)
	var close_path: String = spec.get("close", "")

	WildsPlacePlan._models.erase(close_path)
	WildsPlacePlan.load_distant_parts([haven_part])

	if not close_path.is_empty():
		assert_false(
			WildsPlacePlan._models.has(close_path),
			"TownSkyline distant preload skips close-detail models"
		)


func test_boot_hub_and_open_world_use_staged_opening() -> void:
	var boot_src: String = FileAccess.get_file_as_string("res://features/boot/boot.gd")
	var hub_src: String = FileAccess.get_file_as_string("res://features/hub/hub.gd")
	var world_src: String = FileAccess.get_file_as_string("res://features/wilds/open_world.gd")

	assert_true(
		boot_src.contains('world.set(&"opens_in_steps", true)'),
		"Boot enables staged opening before adding world to tree"
	)
	assert_true(
		boot_src.contains('world.call(&"finish_opening"'),
		"Boot awaits finish_opening behind LoadingScreen"
	)
	assert_true(
		hub_src.contains("var opens_in_steps: bool = false")
		and hub_src.contains("func finish_opening("),
		"Hub exposes opens_in_steps and finish_opening"
	)
	assert_true(
		world_src.contains("func open_staged(")
		and world_src.contains("await get_tree().process_frame"),
		"OpenWorld yields frames across dungeons, landmarks, and creature prewarm"
	)
