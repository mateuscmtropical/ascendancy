extends Node
## Configurações de tela, gráficos, áudio e controles: guarda em user://settings.cfg e aplica.
## Gráficos salvos com versão anterior voltam ao padrão atual; só a cena principal carrega o save.

signal setting_changed(setting: Setting)

enum Section { DISPLAY, GRAPHICS, AUDIO, CONTROLS }
## Ordem de aplicação: monitor antes do modo de janela, modo antes da resolução.
enum Setting {
	MONITOR,
	WINDOW_MODE,
	RESOLUTION,
	VSYNC,
	MAX_FPS,
	RENDER_SCALE,
	REDUCE_FLASHES,
	MSAA,
	SCREEN_SPACE_AA,
	TAA,
	SHADOWS,
	CONTACT_SHADOWS,
	SUN_SHAFTS,
	AMBIENT_OCCLUSION,
	INDIRECT_LIGHT,
	REFLECTIONS,
	GLOW,
	MOTION_BLUR,
	MASTER_VOLUME,
	AMBIENT_VOLUME,
	EFFECTS_VOLUME,
	MUSIC_VOLUME,
	MOUSE_SENSITIVITY,
}

## Por caminho: na primeira importação a classe nova ainda não está no cache de class_name.
const CONTACT_SHADOW_EFFECT: GDScript = preload("res://features/sky/contact_shadow.gd")
const SUN_SHAFTS_EFFECT: GDScript = preload("res://features/sky/sun_shafts.gd")
const MOTION_BLUR_EFFECT: GDScript = preload("res://features/sky/motion_blur.gd")
const SETTINGS_PATH: String = "user://settings.cfg"
const SETTINGS_SECTION: String = "settings"
## Sobe quando o padrão dos gráficos muda; gráficos salvos com versão menor são descartados.
const GRAPHICS_DEFAULTS_VERSION: int = 2
const GRAPHICS_VERSION_KEY: String = "GRAPHICS_DEFAULTS_VERSION"
const SECTION_BY_SETTING: Dictionary[Setting, Section] = {
	Setting.MONITOR: Section.DISPLAY,
	Setting.WINDOW_MODE: Section.DISPLAY,
	Setting.RESOLUTION: Section.DISPLAY,
	Setting.VSYNC: Section.DISPLAY,
	Setting.MAX_FPS: Section.DISPLAY,
	Setting.RENDER_SCALE: Section.DISPLAY,
	Setting.REDUCE_FLASHES: Section.DISPLAY,
	Setting.MSAA: Section.GRAPHICS,
	Setting.SCREEN_SPACE_AA: Section.GRAPHICS,
	Setting.TAA: Section.GRAPHICS,
	Setting.SHADOWS: Section.GRAPHICS,
	Setting.CONTACT_SHADOWS: Section.GRAPHICS,
	Setting.SUN_SHAFTS: Section.GRAPHICS,
	Setting.AMBIENT_OCCLUSION: Section.GRAPHICS,
	Setting.INDIRECT_LIGHT: Section.GRAPHICS,
	Setting.REFLECTIONS: Section.GRAPHICS,
	Setting.GLOW: Section.GRAPHICS,
	Setting.MOTION_BLUR: Section.GRAPHICS,
	Setting.MASTER_VOLUME: Section.AUDIO,
	Setting.AMBIENT_VOLUME: Section.AUDIO,
	Setting.EFFECTS_VOLUME: Section.AUDIO,
	Setting.MUSIC_VOLUME: Section.AUDIO,
	Setting.MOUSE_SENSITIVITY: Section.CONTROLS,
}
const LABEL_BY_SETTING: Dictionary[Setting, String] = {
	Setting.MONITOR: "Monitor",
	Setting.WINDOW_MODE: "Window mode",
	Setting.RESOLUTION: "Window size",
	Setting.VSYNC: "V-Sync",
	Setting.MAX_FPS: "FPS limit",
	Setting.RENDER_SCALE: "Render scale",
	Setting.REDUCE_FLASHES: "Reduce flashes",
	Setting.MSAA: "Anti-aliasing (MSAA)",
	Setting.SCREEN_SPACE_AA: "Smooth edges",
	Setting.TAA: "Temporal anti-aliasing (TAA)",
	Setting.SHADOWS: "Shadow quality",
	Setting.CONTACT_SHADOWS: "Contact shadows",
	Setting.SUN_SHAFTS: "Sun rays",
	Setting.AMBIENT_OCCLUSION: "Ambient occlusion",
	Setting.INDIRECT_LIGHT: "Indirect light",
	Setting.REFLECTIONS: "Reflections",
	Setting.GLOW: "Glow",
	Setting.MOTION_BLUR: "Motion blur",
	Setting.MASTER_VOLUME: "Master volume",
	Setting.AMBIENT_VOLUME: "Ambience",
	Setting.EFFECTS_VOLUME: "Effects",
	Setting.MUSIC_VOLUME: "Music",
	Setting.MOUSE_SENSITIVITY: "Mouse sensitivity",
}
## Cada lista tem constante tipada própria: lista solta dentro do dicionário constante
## fica sem tipo e chega vazia ao OptionButton.
const OFF_ON: PackedStringArray = ["Off", "On"]
const WINDOW_MODE_LABELS: PackedStringArray = [
	"Windowed", "Borderless fullscreen", "Exclusive fullscreen"
]
const RESOLUTION_LABELS: PackedStringArray = [
	"1280 x 720", "1600 x 900", "1920 x 1080", "2560 x 1440", "3840 x 2160"
]
const VSYNC_LABELS: PackedStringArray = ["Off", "On", "Adaptive", "Mailbox"]
const MAX_FPS_LABELS: PackedStringArray = ["Unlimited", "30", "60", "120", "144", "165", "240"]
const MSAA_LABELS: PackedStringArray = ["Off", "2x", "4x", "8x"]
const SCREEN_SPACE_AA_LABELS: PackedStringArray = ["Off", "FXAA", "SMAA"]
const SHADOW_LABELS: PackedStringArray = ["Low", "Medium", "High", "Ultra"]
## Ajustes contínuos viram slider em porcentagem: a opção escolhida é o próprio valor.
const SLIDER_RANGE: Dictionary[Setting, Vector2i] = {
	Setting.RENDER_SCALE: Vector2i(50, 100),
	Setting.MASTER_VOLUME: Vector2i(0, 100),
	Setting.AMBIENT_VOLUME: Vector2i(0, 100),
	Setting.EFFECTS_VOLUME: Vector2i(0, 100),
	Setting.MUSIC_VOLUME: Vector2i(0, 100),
	Setting.MOUSE_SENSITIVITY: Vector2i(25, 250),
}
## Sliders gravam com outra chave: a versão em passos guardava o índice da opção.
const SLIDER_KEY_SUFFIX: String = "_PERCENT"
const FIXED_OPTION_LABELS: Dictionary[Setting, PackedStringArray] = {
	Setting.WINDOW_MODE: WINDOW_MODE_LABELS,
	Setting.RESOLUTION: RESOLUTION_LABELS,
	Setting.VSYNC: VSYNC_LABELS,
	Setting.MAX_FPS: MAX_FPS_LABELS,
	Setting.MSAA: MSAA_LABELS,
	Setting.SCREEN_SPACE_AA: SCREEN_SPACE_AA_LABELS,
	Setting.TAA: OFF_ON,
	Setting.SHADOWS: SHADOW_LABELS,
	Setting.CONTACT_SHADOWS: OFF_ON,
	Setting.SUN_SHAFTS: OFF_ON,
	Setting.AMBIENT_OCCLUSION: OFF_ON,
	Setting.INDIRECT_LIGHT: OFF_ON,
	Setting.REFLECTIONS: OFF_ON,
	Setting.GLOW: OFF_ON,
	Setting.MOTION_BLUR: OFF_ON,
	Setting.REDUCE_FLASHES: OFF_ON,
}
## Padrão = o que o projeto já usa (project.godot e o Environment da praça).
## TAA e motion blur ficam desligados até serem vistos em movimento e medidos (P63).
const DEFAULT_OPTION: Dictionary[Setting, int] = {
	Setting.MONITOR: 0,
	Setting.WINDOW_MODE: 0,
	Setting.RESOLUTION: 2,
	Setting.VSYNC: 0,
	Setting.MAX_FPS: 0,
	Setting.RENDER_SCALE: 100,
	Setting.REDUCE_FLASHES: 0,
	Setting.MSAA: 0,
	Setting.SCREEN_SPACE_AA: 2,
	Setting.TAA: 0,
	Setting.SHADOWS: 2,
	Setting.CONTACT_SHADOWS: 1,
	Setting.SUN_SHAFTS: 1,
	Setting.AMBIENT_OCCLUSION: 1,
	Setting.INDIRECT_LIGHT: 0,
	Setting.REFLECTIONS: 0,
	Setting.GLOW: 1,
	Setting.MOTION_BLUR: 0,
	Setting.MASTER_VOLUME: 80,
	Setting.AMBIENT_VOLUME: 100,
	Setting.EFFECTS_VOLUME: 100,
	Setting.MUSIC_VOLUME: 60,
	Setting.MOUSE_SENSITIVITY: 100,
}
const WINDOW_MODES: Array[DisplayServer.WindowMode] = [
	DisplayServer.WINDOW_MODE_WINDOWED,
	DisplayServer.WINDOW_MODE_FULLSCREEN,
	DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
]
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160),
]
const VSYNC_MODES: Array[DisplayServer.VSyncMode] = [
	DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED,
	DisplayServer.VSYNC_ADAPTIVE, DisplayServer.VSYNC_MAILBOX,
]
const PERCENT: float = 0.01
const MAX_FPS_VALUES: Array[int] = [0, 30, 60, 120, 144, 165, 240]
const SCREEN_SPACE_AA_MODES: Array[Viewport.ScreenSpaceAA] = [
	Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA,
]
const MSAA_MODES: Array[Viewport.MSAA] = [
	Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X,
]
## O MSAA com que o motor prepara as pipelines antes de desenhar (_apply_msaa).
const PROJECT_MSAA: String = "rendering/anti_aliasing/quality/msaa_3d"
const SHADOW_ATLAS_SIZES: Array[int] = [2048, 4096, 4096, 8192]
const SHADOW_FILTERS: Array[RenderingServer.ShadowQuality] = [
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
]

var _option_labels: Dictionary[Setting, PackedStringArray] = {}
var _chosen_options: Dictionary[Setting, int] = {}
var _is_saving_enabled: bool = false
var _has_unsaved_changes: bool = false
var _applied_shadow_option: int = -1
var _appliers: Dictionary[Setting, Callable] = {
	Setting.MONITOR: _apply_monitor,
	Setting.WINDOW_MODE: _apply_window_mode,
	Setting.RESOLUTION: _apply_resolution,
	Setting.VSYNC: _apply_vsync,
	Setting.MAX_FPS: _apply_max_fps,
	Setting.RENDER_SCALE: _apply_render_scale,
	Setting.REDUCE_FLASHES: _keep_choice,
	Setting.MSAA: _apply_msaa,
	Setting.SCREEN_SPACE_AA: _apply_screen_space_aa,
	Setting.TAA: _apply_taa,
	Setting.SHADOWS: _apply_shadows,
	Setting.CONTACT_SHADOWS: CONTACT_SHADOW_EFFECT.set_on,
	Setting.SUN_SHAFTS: SUN_SHAFTS_EFFECT.set_on,
	Setting.AMBIENT_OCCLUSION: _apply_environment_flag.bind(&"ssao_enabled"),
	Setting.INDIRECT_LIGHT: _apply_environment_flag.bind(&"ssil_enabled"),
	Setting.REFLECTIONS: _apply_environment_flag.bind(&"ssr_enabled"),
	Setting.GLOW: _apply_environment_flag.bind(&"glow_enabled"),
	Setting.MOTION_BLUR: MOTION_BLUR_EFFECT.set_on,
	Setting.MASTER_VOLUME: _apply_volume.bind(&"Master"),
	Setting.AMBIENT_VOLUME: _apply_volume.bind(&"Ambient"),
	Setting.EFFECTS_VOLUME: _apply_volume.bind(&"Effects"),
	Setting.MUSIC_VOLUME: _apply_volume.bind(&"Music"),
	Setting.MOUSE_SENSITIVITY: _keep_choice,
}


## Dados prontos na construção: o menu da cena pode ficar pronto antes do _ready deste autoload.
func _init() -> void:
	_option_labels = FIXED_OPTION_LABELS.duplicate(true)
	_option_labels[Setting.MONITOR] = _monitor_labels()
	_chosen_options = DEFAULT_OPTION.duplicate()


func _ready() -> void:
	GameExit.closing.connect(flush_save)
	_use_saved_settings_in_main_scene.call_deferred()


func _exit_tree() -> void:
	flush_save()


## What the menu shows of a section.
func settings_in(section: Section) -> Array[Setting]:
	var settings: Array[Setting] = []

	settings.assign(
		SECTION_BY_SETTING.keys().filter(
			func(setting: Setting) -> bool: return SECTION_BY_SETTING[setting] == section
		)
	)

	return settings


func option_labels_of(setting: Setting) -> PackedStringArray:
	return _option_labels.get(setting, PackedStringArray())


func is_slider(setting: Setting) -> bool:
	return SLIDER_RANGE.has(setting)


## Menor e maior opção válida: índice da lista ou faixa do slider.
func option_range(setting: Setting) -> Vector2i:
	if is_slider(setting):
		return SLIDER_RANGE[setting]

	return Vector2i(0, _option_labels[setting].size() - 1)


## Trocar uma destas joga fora os desenhos que o motor já tinha prontos: quem aquece aquece de novo.
func is_graphics(setting: Setting) -> bool:
	return SECTION_BY_SETTING[setting] == Section.GRAPHICS


func chosen_option(setting: Setting) -> int:
	return _chosen_options[setting]


func mouse_sensitivity_scale() -> float:
	return _chosen_options[Setting.MOUSE_SENSITIVITY] * PERCENT


## Aplica a opção na hora e grava (na cena principal). Com save_now falso (arrasto de slider),
## adia o disco até flush_save.
func choose(setting: Setting, option: int, save_now: bool = true) -> void:
	var applier: Callable = _appliers[setting]

	_chosen_options[setting] = option
	applier.call(option)
	setting_changed.emit(setting)

	if not _is_saving_enabled:
		return

	if save_now:
		_has_unsaved_changes = false
		_save()
	else:
		_has_unsaved_changes = true


## Grava no disco se houve escolha adiada (fim do arrasto ou saída).
func flush_save() -> void:
	if not _is_saving_enabled or not _has_unsaved_changes:
		return

	_has_unsaved_changes = false
	_save()


func _use_saved_settings_in_main_scene() -> void:
	var main_scene_path: String = ProjectSettings.get_setting("application/run/main_scene")
	var current_scene: Node = get_tree().current_scene

	if _is_saving_enabled or current_scene == null or current_scene.scene_file_path != main_scene_path:
		return

	use_saved()


## Aplica o que está gravado e passa a gravar cada escolha. A cena principal chama sozinha; outra
## cena jogada por uma pessoa precisa chamar, ou o menu mostra um modo de janela que não é o real.
func use_saved() -> void:
	_is_saving_enabled = true
	_load()
	_apply_all()


## De novo os gráficos, sem reler o arquivo nem mexer na janela: SSAO, luz indireta e brilho
## moram no ambiente do mundo, que só existe depois que ele entra na cena (Boot).
func apply_graphics() -> void:
	for setting in settings_in(Section.GRAPHICS):
		_appliers[setting].call(_chosen_options[setting])


func _load() -> void:
	var config: ConfigFile = ConfigFile.new()

	if not FileAccess.file_exists(SETTINGS_PATH):
		return

	if config.load(SETTINGS_PATH) != OK:
		return

	for setting in _saved_settings_in(config):
		var saved_option: int = config.get_value(
			SETTINGS_SECTION, _key_of(setting), _chosen_options[setting]
		)
		var valid_range: Vector2i = option_range(setting)

		_chosen_options[setting] = clampi(saved_option, valid_range.x, valid_range.y)


func _save() -> void:
	var config: ConfigFile = ConfigFile.new()

	for setting in _chosen_options:
		config.set_value(SETTINGS_SECTION, _key_of(setting), _chosen_options[setting])

	config.set_value(SETTINGS_SECTION, GRAPHICS_VERSION_KEY, GRAPHICS_DEFAULTS_VERSION)
	config.save(SETTINGS_PATH)


## Configurações cujo valor salvo vale: os gráficos só se foram salvos com os padrões atuais.
func _saved_settings_in(config: ConfigFile) -> Array[Setting]:
	var saved_version: int = config.get_value(SETTINGS_SECTION, GRAPHICS_VERSION_KEY, 0)
	var is_graphics_current: bool = saved_version >= GRAPHICS_DEFAULTS_VERSION
	var settings: Array[Setting] = []

	for setting in _chosen_options:
		if is_graphics_current or SECTION_BY_SETTING[setting] != Section.GRAPHICS:
			settings.append(setting)

	return settings


func _key_of(setting: Setting) -> String:
	var key: String = Setting.find_key(setting)

	return key + SLIDER_KEY_SUFFIX if is_slider(setting) else key


func _apply_all() -> void:
	for setting in _chosen_options:
		var applier: Callable = _appliers[setting]

		applier.call(_chosen_options[setting])


func _monitor_labels() -> PackedStringArray:
	var labels: PackedStringArray = []
	var screen_count: int = maxi(DisplayServer.get_screen_count(), 1)

	for screen in screen_count:
		labels.append("Monitor %d" % (screen + 1))

	return labels


func _environment() -> Environment:
	return get_viewport().find_world_3d().environment


func _apply_monitor(option: int) -> void:
	DisplayServer.window_set_current_screen(option)
	_apply_resolution(_chosen_options[Setting.RESOLUTION])


func _apply_window_mode(option: int) -> void:
	DisplayServer.window_set_mode(WINDOW_MODES[option])
	_apply_resolution(_chosen_options[Setting.RESOLUTION])


## Tamanho só vale em janela; em tela cheia quem manda é a escala de render.
func _apply_resolution(option: int) -> void:
	var screen: int = DisplayServer.window_get_current_screen()
	var screen_rect: Rect2i = DisplayServer.screen_get_usable_rect(screen)
	var window_size: Vector2i = RESOLUTIONS[option].min(screen_rect.size)

	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return

	DisplayServer.window_set_size(window_size)
	DisplayServer.window_set_position(screen_rect.position + (screen_rect.size - window_size) / 2)


func _apply_vsync(option: int) -> void:
	DisplayServer.window_set_vsync_mode(VSYNC_MODES[option])


func _apply_max_fps(option: int) -> void:
	Engine.max_fps = MAX_FPS_VALUES[option]


func _apply_render_scale(option: int) -> void:
	var scale: float = option * PERCENT
	var is_upscaled: bool = scale < 1.0

	get_viewport().scaling_3d_mode = (
		Viewport.SCALING_3D_MODE_FSR if is_upscaled else Viewport.SCALING_3D_MODE_BILINEAR
	)
	get_viewport().scaling_3d_scale = scale


## Escolha que o motor não aplica: quem usa lê na hora (ImpactFrame lê o reduzir clarões).
func _keep_choice(_option: int) -> void:
	pass


## O motor prepara as pipelines de cada malha com o MSAA do projeto, não com o da janela: com os
## dois diferentes nada do que ele preparou serve, e cada coisa vista pela primeira vez trava o
## quadro compilando (Godot 4.7.2, a exigência global de MSAA do forward+).
func _apply_msaa(option: int) -> void:
	var mode: Viewport.MSAA = MSAA_MODES[option]

	if int(ProjectSettings.get_setting(PROJECT_MSAA)) != int(mode):
		ProjectSettings.set_setting(PROJECT_MSAA, mode)

	if get_viewport().msaa_3d != mode:
		get_viewport().msaa_3d = mode

	CONTACT_SHADOW_EFFECT.shared().follow_msaa(option > 0)


func _apply_screen_space_aa(option: int) -> void:
	get_viewport().screen_space_aa = SCREEN_SPACE_AA_MODES[option]


func _apply_taa(option: int) -> void:
	get_viewport().use_taa = option == 1


func _apply_shadows(option: int) -> void:
	if _applied_shadow_option == option:
		return

	_applied_shadow_option = option
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_ATLAS_SIZES[option], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTERS[option])


func _apply_environment_flag(option: int, property: StringName) -> void:
	var environment: Environment = _environment()

	if environment != null:
		environment.set(property, option == 1)


## Volume em porcentagem; zero silencia o canal de vez.
func _apply_volume(option: int, bus_name: StringName) -> void:
	var bus_index: int = AudioServer.get_bus_index(bus_name)

	if bus_index < 0:
		return

	AudioServer.set_bus_mute(bus_index, option == 0)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(option * PERCENT))
