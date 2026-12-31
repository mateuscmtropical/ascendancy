extends GutTest
## A entrada do jogo: a tela de carregamento na frente até o mundo estar na cena e quente. Entrar
## direto na cena da vila volta a compilar shader com quem joga já andando.

const SMALL_WORLD: String = "res://features/hub/fps_counter.tscn"

var _scene_before: Node


func before_each() -> void:
	_scene_before = get_tree().current_scene


func test_the_game_opens_through_the_loading_screen() -> void:
	var opened: String = ProjectSettings.get_setting("application/run/main_scene")
	var entrance: Node = autofree((load(opened) as PackedScene).instantiate())
	var launcher: String = FileAccess.get_file_as_string("res://jogar.bat")

	assert_true(entrance is Boot, "a cena principal")
	assert_false(
		launcher.contains("res://"), "o jogar.bat abre a cena principal, sem escolher outra"
	)


func test_the_wilds_option_still_opens_the_world_without_the_town() -> void:
	assert_eq(Boot.world_path(["--seed=3"]), Boot.HUB)
	assert_eq(Boot.world_path(["--wilds", "--seed=3"]), Boot.WILDS)
	assert_eq(Boot.world_path([KeepVisit.ARGUMENT]), Boot.WILDS, "a demo da masmorra fechada")


func test_the_world_becomes_the_scene_of_the_game_and_the_screen_leaves() -> void:
	var boot: Boot = Boot.new()
	var world: Node

	boot.world_scene = SMALL_WORLD
	get_tree().root.add_child(boot)

	# O sinal, e não o assert_signal_emitted: a tela já se apagou quando ele volta.
	assert_true(await wait_for_signal(boot.finished, 20.0), "a tela saiu do caminho")
	world = get_tree().current_scene

	assert_eq(world.scene_file_path, SMALL_WORLD)
	assert_eq(world.get_parent(), get_tree().root)
	await wait_process_frames(2)
	assert_false(is_instance_valid(boot), "a tela saiu")
	get_tree().current_scene = _scene_before
	world.free()


func test_the_bar_never_goes_back() -> void:
	var screen: LoadingScreen = add_child_autofree(LoadingScreen.new())

	screen.show_progress(0.6)
	screen.show_progress(0.2)
	assert_almost_eq(screen.progress(), 0.6, 0.001)

	for frame in 1000:
		screen.creep(1.0)

	assert_lte(screen.progress(), 1.0)
	assert_gt(screen.progress(), 0.9)


func test_the_screen_holds_the_clicks_until_the_world_is_ready() -> void:
	var screen: LoadingScreen = add_child_autofree(LoadingScreen.new())
	var cover: Control = screen.get_child(0)

	assert_eq(cover.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_gt(screen.layer, 21, "na frente das telas do jogo")


## O que o motor só prepara depois de ver: cada um destes, de fora, compilaria tudo de novo.
func test_the_primer_shows_the_engine_every_feature_the_game_turns_on() -> void:
	var primer: RenderPrimer = add_child_autofree(RenderPrimer.new())
	var place: WorldEnvironment = primer.find_children("*", "WorldEnvironment", true, false)[0]
	var omni: OmniLight3D = primer.find_children("*", "OmniLight3D", true, false)[0]

	assert_true(place.environment.ssao_enabled)
	assert_true(place.environment.ssil_enabled)
	assert_true(omni.shadow_enabled)
	assert_eq(primer.find_children("*", "ReflectionProbe", true, false).size(), 1)
	assert_eq(place.compositor.compositor_effects.size(), 3, "sombra de contato, raios e rastro")
	assert_eq(primer.msaa_3d, get_viewport().msaa_3d)
