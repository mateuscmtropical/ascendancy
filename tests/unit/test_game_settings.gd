extends GutTest

const VOLUME_BUS_BY_SETTING: Dictionary[GameSettings.Setting, StringName] = {
	GameSettings.Setting.MASTER_VOLUME: &"Master",
	GameSettings.Setting.AMBIENT_VOLUME: &"Ambient",
	GameSettings.Setting.EFFECTS_VOLUME: &"Effects",
	GameSettings.Setting.MUSIC_VOLUME: &"Music",
}
const HALF_VOLUME: int = 50
## Entram desligados: custam quadro e o TAA deixa rastro, até serem medidos.
const MOTION_EFFECTS: Array[GameSettings.Setting] = [
	GameSettings.Setting.TAA, GameSettings.Setting.MOTION_BLUR
]


func after_each() -> void:
	for setting in VOLUME_BUS_BY_SETTING:
		GameSettings.choose(setting, GameSettings.DEFAULT_OPTION[setting])

	for setting in MOTION_EFFECTS:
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


func test_taa_turns_on_and_off_in_the_game_view() -> void:
	GameSettings.choose(GameSettings.Setting.TAA, 1)
	assert_true(get_viewport().use_taa)

	GameSettings.choose(GameSettings.Setting.TAA, 0)
	assert_false(get_viewport().use_taa)


func test_motion_blur_turns_the_effect_of_the_world_on_and_off() -> void:
	assert_false(MotionBlur.is_on())

	GameSettings.choose(GameSettings.Setting.MOTION_BLUR, 1)
	assert_true(MotionBlur.is_on())

	GameSettings.choose(GameSettings.Setting.MOTION_BLUR, 0)
	assert_false(MotionBlur.is_on())


## O vetor de um quadro lento é mais comprido: a parte dele que vira rastro encolhe junto.
func test_the_trail_is_as_long_at_any_frame_rate() -> void:
	var trail: float = MotionBlur.strength_at(1.0 / 60.0) / 60.0

	for rate: float in [40.0, 90.0, 120.0]:
		assert_almost_eq(MotionBlur.strength_at(1.0 / rate) / rate, trail, 0.0001, "%d fps" % rate)


func test_contact_shadows_start_on_and_turn_off_in_the_menu() -> void:
	assert_eq(GameSettings.DEFAULT_OPTION[GameSettings.Setting.CONTACT_SHADOWS], 1)

	GameSettings.choose(GameSettings.Setting.CONTACT_SHADOWS, 0)
	assert_false(ContactShadow.is_on())

	GameSettings.choose(GameSettings.Setting.CONTACT_SHADOWS, 1)
	assert_true(ContactShadow.is_on())


func test_sun_rays_start_on_and_turn_off_in_the_menu() -> void:
	assert_eq(GameSettings.DEFAULT_OPTION[GameSettings.Setting.SUN_SHAFTS], 1)

	GameSettings.choose(GameSettings.Setting.SUN_SHAFTS, 0)
	assert_false(SunShafts.is_on())

	GameSettings.choose(GameSettings.Setting.SUN_SHAFTS, 1)
	assert_true(SunShafts.is_on())


func test_motion_effects_start_off_and_keep_the_choice() -> void:
	for setting in MOTION_EFFECTS:
		assert_has(GameSettings.settings_in(GameSettings.Section.GRAPHICS), setting)
		assert_eq(GameSettings.DEFAULT_OPTION[setting], 0)

		GameSettings.choose(setting, 1)
		assert_eq(GameSettings.chosen_option(setting), 1)


## Uma opção nova esquecida numa das tabelas só quebraria ao abrir o menu.
func test_every_setting_is_in_every_table() -> void:
	for setting: GameSettings.Setting in GameSettings.Setting.values():
		assert_true(GameSettings.SECTION_BY_SETTING.has(setting))
		assert_true(GameSettings.LABEL_BY_SETTING.has(setting))
		assert_true(GameSettings.DEFAULT_OPTION.has(setting))
		assert_true(GameSettings._appliers.has(setting))
		assert_true(
			GameSettings.is_slider(setting) or not GameSettings.option_labels_of(setting).is_empty()
		)
