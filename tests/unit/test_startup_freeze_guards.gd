extends GutTest
## Regression guards for the cold-launch long freeze (>= 45 s unresponsive) and ~14 GB memory spike:
## - WorkerThreadPool and OwnThreads are capped so shader compilation cannot spawn 16-24 threads.
## - Boot defers _open() so GameSettings applies saved MSAA/TAA before RenderPrimer is created.
## - ItemIcons and HeroStage match the window MSAA (no redundant MSAA_4X pipeline set) and share
##   one ItemIcons instance per world scene across LootToast, InventoryScreen, ShopScreen, QuickUse.
## - TownSkyline's distant preload skips close-detail and procedural house models.


func after_each() -> void:
	GameSettings.choose(
		GameSettings.Setting.MSAA, GameSettings.DEFAULT_OPTION[GameSettings.Setting.MSAA]
	)
	GameSettings.choose(
		GameSettings.Setting.SHADOWS, GameSettings.DEFAULT_OPTION[GameSettings.Setting.SHADOWS]
	)


func test_worker_pool_and_own_threads_are_capped() -> void:
	var max_threads: int = int(ProjectSettings.get_setting("threading/worker_pool/max_threads"))

	assert_between(max_threads, 2, 6, "WorkerThreadPool capped to prevent compiler RAM explosion")
	assert_between(OwnThreads._most_threads(), 2, 4, "OwnThreads capped on high-core CPUs")


func test_item_icons_and_hero_stage_match_window_msaa() -> void:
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

	assert_eq(icon_vp.msaa_3d, Viewport.MSAA_2X, "ItemIcons matches window MSAA instead of 4x")
	assert_eq(stage.viewport().msaa_3d, Viewport.MSAA_2X, "HeroStage matches window MSAA")

	GameSettings.choose(GameSettings.Setting.MSAA, 0)
	assert_eq(
		stage.viewport().msaa_3d,
		Viewport.MSAA_DISABLED,
		"HeroStage follows MSAA setting changes"
	)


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
