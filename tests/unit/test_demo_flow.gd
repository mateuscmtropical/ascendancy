extends GutTest
## End-to-end tests for demo controls, audio/mouse sensitivity settings,
## Forsworn Keep shortcut/restart, and the Chapter Zero completion screen.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const SETTINGS_MENU_SCENE: PackedScene = preload("res://features/ui/settings_menu.tscn")
const DEMO_GUIDE_SCRIPT: GDScript = preload("res://features/ui/demo_guide.gd")
const DEMO_END_SCRIPT: GDScript = preload("res://features/ui/demo_end_screen.gd")
const VOLUME_BUS_BY_SETTING: Dictionary[GameSettings.Setting, StringName] = {
	GameSettings.Setting.MASTER_VOLUME: &"Master",
	GameSettings.Setting.AMBIENT_VOLUME: &"Ambient",
	GameSettings.Setting.EFFECTS_VOLUME: &"Effects",
	GameSettings.Setting.MUSIC_VOLUME: &"Music",
}
const DEMO_LEDGER: String = "user://test_demo_flow_progress.cfg"

var _usual_ledger: String
var _usual_demo_mode: bool
var _options: Dictionary[GameSettings.Setting, int]
var _was_saving: bool
var _was_dirty: bool
var _mouse_mode: Input.MouseMode


func before_each() -> void:
	_options = GameSettings._chosen_options.duplicate()
	_was_saving = GameSettings._is_saving_enabled
	_was_dirty = GameSettings._has_unsaved_changes
	_mouse_mode = Input.mouse_mode
	GameSettings._is_saving_enabled = false
	_usual_ledger = BossLedger.path
	_usual_demo_mode = KeepVisit.is_demo_mode
	KeepVisit.is_demo_mode = false
	KeepVisit.clear_request()
	Boot.next_world_scene = ""


func after_each() -> void:
	GameSettings._is_saving_enabled = false
	for setting: GameSettings.Setting in _options:
		if GameSettings.chosen_option(setting) != _options[setting]:
			GameSettings.choose(setting, _options[setting])
	GameSettings._is_saving_enabled = _was_saving
	GameSettings._has_unsaved_changes = _was_dirty
	Input.mouse_mode = _mouse_mode
	KeepVisit.is_demo_mode = _usual_demo_mode
	KeepVisit.clear_request()
	Boot.next_world_scene = ""
	BossLedger.path = _usual_ledger
	DirAccess.remove_absolute(DEMO_LEDGER)
	DirAccess.remove_absolute(KeepVisit.LEDGER)


func test_audio_volumes_and_mouse_sensitivity_apply_live_and_persist() -> void:
	var had_file: bool = FileAccess.file_exists(GameSettings.SETTINGS_PATH)
	var saved_bytes: PackedByteArray = (
		FileAccess.get_file_as_bytes(GameSettings.SETTINGS_PATH) if had_file else PackedByteArray()
	)
	var was_saving: bool = GameSettings._is_saving_enabled
	var player: PlayerController = PLAYER_SCENE.instantiate()
	var camera: PlayerCamera

	add_child_autofree(player)
	player.set_physics_process(false)
	camera = player.get_node(^"CameraYaw") as PlayerCamera

	# Verify all 4 audio buses apply live dB and mute at 0%.
	var levels: Dictionary[GameSettings.Setting, int] = {
		GameSettings.Setting.MASTER_VOLUME: 65,
		GameSettings.Setting.AMBIENT_VOLUME: 40,
		GameSettings.Setting.EFFECTS_VOLUME: 75,
		GameSettings.Setting.MUSIC_VOLUME: 30,
	}
	for setting: GameSettings.Setting in levels:
		var bus_name: StringName = VOLUME_BUS_BY_SETTING[setting]
		var bus_index: int = AudioServer.get_bus_index(bus_name)

		assert_ne(bus_index, -1, "%s bus exists" % bus_name)
		GameSettings.choose(setting, 0)
		assert_true(AudioServer.is_bus_mute(bus_index), "%s muted at 0%%" % bus_name)
		GameSettings.choose(setting, levels[setting])
		assert_false(AudioServer.is_bus_mute(bus_index), "%s unmuted above 0%%" % bus_name)
		assert_almost_eq(
			AudioServer.get_bus_volume_db(bus_index),
			linear_to_db(levels[setting] * GameSettings.PERCENT),
			0.02,
			"%s dB matches linear percent" % bus_name
		)

	# Verify mouse sensitivity scales live camera look delta.
	camera.rotation.y = 0.0
	GameSettings.choose(GameSettings.Setting.MOUSE_SENSITIVITY, 100)
	camera.rotate_by_mouse(Vector2(100.0, 0.0))
	var yaw_default: float = camera.rotation.y

	camera.rotation.y = 0.0
	GameSettings.choose(GameSettings.Setting.MOUSE_SENSITIVITY, 200)
	camera.rotate_by_mouse(Vector2(100.0, 0.0))
	assert_almost_eq(camera.rotation.y, yaw_default * 2.0, 0.0001, "200% sensitivity doubles yaw")

	camera.rotation.y = 0.0
	GameSettings.choose(GameSettings.Setting.MOUSE_SENSITIVITY, 50)
	camera.rotate_by_mouse(Vector2(100.0, 0.0))
	assert_almost_eq(camera.rotation.y, yaw_default * 0.5, 0.0001, "50% sensitivity halves yaw")

	# Verify persistence through save/load cycle.
	GameSettings._is_saving_enabled = true
	for setting: GameSettings.Setting in levels:
		GameSettings.choose(setting, levels[setting], false)
	GameSettings.choose(GameSettings.Setting.MOUSE_SENSITIVITY, 160, false)
	GameSettings.flush_save()

	# Reset in-memory choices then reload from disk.
	GameSettings._is_saving_enabled = false
	for setting: GameSettings.Setting in levels:
		GameSettings.choose(setting, 10)
	GameSettings.choose(GameSettings.Setting.MOUSE_SENSITIVITY, 25)
	GameSettings._load()
	GameSettings._apply_all()

	for setting: GameSettings.Setting in levels:
		assert_eq(GameSettings.chosen_option(setting), levels[setting], "volume persisted")
	assert_eq(
		GameSettings.chosen_option(GameSettings.Setting.MOUSE_SENSITIVITY),
		160,
		"mouse sensitivity persisted"
	)

	# Restore original settings file state cleanly.
	GameSettings._is_saving_enabled = was_saving
	if had_file:
		var out: FileAccess = FileAccess.open(GameSettings.SETTINGS_PATH, FileAccess.WRITE)
		out.store_buffer(saved_bytes)
		out.close()
	elif FileAccess.file_exists(GameSettings.SETTINGS_PATH):
		DirAccess.remove_absolute(GameSettings.SETTINGS_PATH)


func test_settings_menu_wires_controls_slider_and_keep_shortcut_label() -> void:
	var menu: SettingsMenu = SETTINGS_MENU_SCENE.instantiate()

	add_child_autofree(menu)
	var controls_rows: GridContainer = menu.get_node(^"%ControlsRows") as GridContainer
	var keep_button: Button = menu.get_node(^"%KeepButton") as Button

	assert_gt(controls_rows.get_child_count(), 0, "Controls tab renders mouse sensitivity row")
	assert_true(menu._sliders_by_setting.has(GameSettings.Setting.MOUSE_SENSITIVITY))
	assert_eq(keep_button.text, SettingsMenu.JUMP_KEEP_TEXT)

	KeepVisit.is_demo_mode = true
	menu._show_chosen_options()
	assert_eq(keep_button.text, SettingsMenu.RESTART_KEEP_TEXT)

	var slider: HSlider = menu._sliders_by_setting[GameSettings.Setting.MOUSE_SENSITIVITY]
	slider.value = 140.0
	assert_eq(GameSettings.chosen_option(GameSettings.Setting.MOUSE_SENSITIVITY), 140)


func test_demo_guide_renders_real_bindings_toggles_and_auto_hides() -> void:
	var guide: CanvasLayer = DEMO_GUIDE_SCRIPT.new()

	add_child_autofree(guide)
	assert_eq(guide.layer, DEMO_GUIDE_SCRIPT.LAYER)
	assert_false(guide.call(&"is_shown"))

	var text: String = guide.call(&"rendered_text")
	assert_string_contains(text, "WASD")
	assert_string_contains(text, "Alt")
	assert_string_contains(text, "LMB")
	assert_string_contains(text, "RMB")
	assert_string_contains(text, "MMB")
	assert_string_contains(text, "Hold R")
	assert_string_contains(text, "Hold Q")
	assert_string_contains(text, "Esc")
	assert_string_contains(text, DEMO_GUIDE_SCRIPT.COMBAT_TIP)

	for node: Node in guide.find_children("*", "Control", true, false):
		assert_eq((node as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)

	# Auto-show and auto-hide cleanly.
	guide.call(&"show_briefly", 0.05)
	assert_true(guide.call(&"is_shown"))
	assert_false(get_tree().paused, "DemoGuide never pauses combat")
	guide._process(0.1)
	assert_false(guide.call(&"is_shown"), "auto-hides after timer expires")

	# Toggle via H and F1 without pausing.
	var key_h: InputEventKey = InputEventKey.new()
	key_h.physical_keycode = KEY_H
	key_h.pressed = true
	guide._unhandled_input(key_h)
	assert_true(guide.call(&"is_shown"), "H toggles guide on")
	assert_false(get_tree().paused)

	var key_f1: InputEventKey = InputEventKey.new()
	key_f1.physical_keycode = KEY_F1
	key_f1.pressed = true
	guide._unhandled_input(key_f1)
	assert_false(guide.call(&"is_shown"), "F1 toggles guide off")


func test_keep_shortcut_request_and_restart_reset_state_cleanly() -> void:
	assert_false(KeepVisit.is_requested(["--wilds"]))
	KeepVisit.request_demo()
	assert_true(KeepVisit.is_requested(["--wilds"]))
	assert_false(KeepVisit.is_asked(["--wilds"]), "is_asked remains pure")
	KeepVisit.clear_request()
	assert_false(KeepVisit.is_requested(["--wilds"]))

	var hero: PlayerController = PLAYER_SCENE.instantiate()
	# These fixtures never enter the tree. Adopt their constructor-created nodes
	# before assigning external references, as their normal setup would do.
	var castle: SealedKeep = autofree(SealedKeep.new())
	var world: OpenWorld = autofree(OpenWorld.new())
	var combat: PlayerCombat
	var bag: Inventory

	_own_parts(castle)
	_own_parts(world)
	add_child_autofree(hero)
	hero.set_physics_process(false)
	combat = hero.get_node(^"PlayerCombat") as PlayerCombat
	bag = hero.get_node(^"Inventory") as Inventory
	castle.door = KeepDoor.make()
	castle.door.hero = hero
	add_child_autofree(castle.door)
	world.player = hero
	world.dungeons.assign([castle])

	# Simulate boss beaten, potions used, player moved away.
	KeepVisit.start_over()
	BossLedger.record(KeepHalls.BOSS)
	assert_true(BossLedger.is_defeated(KeepHalls.BOSS))
	hero.global_position = Vector3(500.0, 10.0, 500.0)
	combat.vitals.take_damage(80.0)

	KeepVisit.restart(world, 0.3)
	assert_true(KeepVisit.is_demo_mode)
	assert_false(BossLedger.is_defeated(KeepHalls.BOSS), "demo ledger cleared on restart")
	assert_eq(bag.equipped_in(ItemCatalog.Slot.MAIN_HAND), KeepVisit.WEAPON)
	assert_eq(bag.count_of(&"health_potion"), KeepVisit.BAG[&"health_potion"])
	assert_almost_eq(
		combat.vitals.value(Vitals.Pool.HEALTH), combat.vitals.maximum(Vitals.Pool.HEALTH), 0.1
	)
	assert_lt(
		hero.global_position.distance_to(
			castle.door.to_global(Vector3(0.0, 0.3, KeepVisit.ARRIVAL))
		),
		0.5,
		"hero returned to Keep entrance"
	)

	# Restarting twice does not duplicate bag items.
	KeepVisit.restart(world, 0.3)
	assert_eq(bag.count_of(&"health_potion"), KeepVisit.BAG[&"health_potion"])

	# Pending door and respawn callbacks would move the hero again after a restart.
	BossLedger.record(KeepHalls.BOSS)
	var before: Vector3 = Vector3(30.0, 1.0, 0.0)
	hero.global_position = before
	castle.door.titles.pass_through("", func() -> void: pass)
	assert_false(KeepVisit.restart(world))
	assert_true(BossLedger.is_defeated(KeepHalls.BOSS), "no reset during the crossing")
	assert_eq(hero.global_position, before)
	await castle.door.titles._fade.finished
	assert_true(KeepVisit.can_restart(world))
	castle.door.passage.step = LightPassage.Step.LEAVING
	assert_false(KeepVisit.restart(world))
	castle.door.passage.step = LightPassage.Step.NONE

	combat.vitals.take_damage(9999.0)
	assert_true(PlayerCombat.is_fallen(hero))
	if combat.stain != null:
		autofree(combat.stain)
	assert_false(KeepVisit.restart(world))
	assert_true(BossLedger.is_defeated(KeepHalls.BOSS), "no reset while dead")
	assert_true(combat.vitals.is_dead())


func test_demo_end_screen_stats_input_blocking_and_portal_exit_flow() -> void:
	assert_eq(DEMO_END_SCRIPT.format_duration(0.0), "00:00")
	assert_eq(DEMO_END_SCRIPT.format_duration(125.9), "02:05")
	assert_eq(DEMO_END_SCRIPT.format_duration(-4.0), "00:00")

	var hero: PlayerController = PLAYER_SCENE.instantiate()
	var screen: CanvasLayer = DEMO_END_SCRIPT.new()
	var door: KeepDoor = KeepDoor.make()
	var opened_by_portal: Array[bool] = [false]

	add_child_autofree(hero)
	hero.set_physics_process(false)
	hero.is_input_enabled = true
	door.hero = hero
	add_child_autofree(door)
	screen.set(&"player", hero)
	add_child_autofree(screen)

	assert_true(screen.is_in_group(AdminPanel.MOUSE_GROUP))
	assert_false(screen.call(&"is_open"))

	door.exited_by_light.connect(
		func() -> void:
			if KeepVisit.is_demo_mode and BossLedger.is_defeated(KeepHalls.BOSS):
				opened_by_portal[0] = true
				screen.call(&"open", 187.0, 2, BossCatalog.of(KeepHalls.BOSS)["name"])
	)

	# Outside demo mode, LightPassage arrival must NOT open DemoEndScreen.
	BossLedger.path = DEMO_LEDGER
	BossLedger.record(KeepHalls.BOSS)
	KeepVisit.is_demo_mode = false
	door.passage._finish_arrival()
	assert_false(opened_by_portal[0], "ignored outside demo mode")
	assert_false(screen.call(&"is_open"))

	# In demo mode after Aldric defeat, LightPassage finish opens DemoEndScreen.
	KeepVisit.is_demo_mode = true
	door.passage._finish_arrival()
	assert_true(opened_by_portal[0], "opens after LightPassage arrival in demo mode")
	assert_true(screen.call(&"is_open"))
	assert_eq(Input.mouse_mode, Input.MOUSE_MODE_VISIBLE)
	assert_false(hero.is_input_enabled, "blocks player input while open")
	assert_eq(screen.call(&"clear_time_text"), "03:07")
	assert_eq(screen.call(&"falls_text"), "2")
	assert_eq(screen.call(&"boss_text"), "Aldric, the Forsworn Knight")
	assert_string_contains(screen.call(&"summary_text"), DEMO_END_SCRIPT.TITLE_TEXT)
	assert_string_contains(screen.call(&"summary_text"), DEMO_END_SCRIPT.SUBTITLE_TEXT)

	# Keep Exploring closes screen and restores player input.
	watch_signals(screen)
	(screen.get(&"keep_exploring_button") as Button).pressed.emit()
	assert_signal_emitted(screen, "keep_exploring")
	assert_false(screen.call(&"is_open"))
	assert_true(hero.is_input_enabled)

	# Replay the Keep closes screen and emits replay_requested.
	screen.call(&"open", 45.0, 0)
	assert_true(screen.call(&"is_open"))
	(screen.get(&"replay_button") as Button).pressed.emit()
	assert_signal_emitted(screen, "replay_requested")
	assert_false(screen.call(&"is_open"))
	assert_true(hero.is_input_enabled)


func _own_parts(host: Node) -> void:
	for prop: Dictionary in host.get_property_list():
		if prop.type != TYPE_OBJECT or not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var part: Node = host.get(prop.name) as Node
		if part != null and part.get_parent() == null and part != host:
			host.add_child(part)
			_own_parts(part)
