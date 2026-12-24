extends GutTest

const VOLUME_BUS_BY_SETTING: Dictionary[GameSettings.Setting, StringName] = {
	GameSettings.Setting.MASTER_VOLUME: &"Master",
	GameSettings.Setting.AMBIENT_VOLUME: &"Ambient",
	GameSettings.Setting.EFFECTS_VOLUME: &"Effects",
	GameSettings.Setting.MUSIC_VOLUME: &"Music",
}
const HALF_VOLUME: int = 50


func after_each() -> void:
	for setting in VOLUME_BUS_BY_SETTING:
		GameSettings.choose(setting, GameSettings.DEFAULT_OPTION[setting])


func test_every_volume_slider_moves_its_bus() -> void:
	for setting in VOLUME_BUS_BY_SETTING:
		var bus_index: int = AudioServer.get_bus_index(VOLUME_BUS_BY_SETTING[setting])

		GameSettings.choose(setting, HALF_VOLUME)

		assert_ne(bus_index, -1, "%s bus exists" % VOLUME_BUS_BY_SETTING[setting])
		assert_almost_eq(AudioServer.get_bus_volume_db(bus_index), linear_to_db(0.5), 0.01)


func test_volumes_are_sliders_from_zero_to_one_hundred() -> void:
	for setting in VOLUME_BUS_BY_SETTING:
		assert_true(GameSettings.is_slider(setting))
		assert_eq(GameSettings.option_range(setting), Vector2i(0, 100))


## Com o MSAA só na janela, o motor preparava as pipelines para outro e tudo compilava no primeiro
## desenho: quadros soltos de 0,7 a 1,8 s em cada lugar novo.
func test_the_engine_prepares_shaders_for_the_msaa_the_window_uses() -> void:
	for option in GameSettings.MSAA_MODES.size():
		GameSettings.choose(GameSettings.Setting.MSAA, option)

		assert_eq(
			int(ProjectSettings.get_setting(GameSettings.PROJECT_MSAA)),
			int(get_viewport().msaa_3d),
			GameSettings.MSAA_LABELS[option]
		)

	GameSettings.choose(
		GameSettings.Setting.MSAA, GameSettings.DEFAULT_OPTION[GameSettings.Setting.MSAA]
	)


func test_graphics_saved_with_old_defaults_fall_back_to_the_new_ones() -> void:
	var config: ConfigFile = ConfigFile.new()
	var kept: Array[GameSettings.Setting]

	config.set_value(GameSettings.SETTINGS_SECTION, "MSAA", 2)
	kept = GameSettings._saved_settings_in(config)

	assert_false(GameSettings.Setting.MSAA in kept)
	assert_false(GameSettings.Setting.INDIRECT_LIGHT in kept)
	assert_true(GameSettings.Setting.MASTER_VOLUME in kept)
	assert_true(GameSettings.Setting.RESOLUTION in kept)


func test_graphics_saved_with_current_defaults_are_kept() -> void:
	var config: ConfigFile = ConfigFile.new()

	config.set_value(
		GameSettings.SETTINGS_SECTION,
		GameSettings.GRAPHICS_VERSION_KEY,
		GameSettings.GRAPHICS_DEFAULTS_VERSION
	)

	assert_true(GameSettings.Setting.MSAA in GameSettings._saved_settings_in(config))
