class_name Wilds
extends Node3D
## Mundo gerado fora da cidade: relevo, rios, biomas, plantas e bichos saídos de uma semente e
## carregados aos pedaços em volta do jogador (WildsStreamer), com as serras ao longe
## (WildsHorizon). `jogar.bat --wilds [--seed=N] [--character=male|female]`; com --keep no lugar de
## --wilds, o herói nasce diante do portão da masmorra fechada, pronto para ela (KeepVisit).
## A mesma semente dá sempre o mesmo mundo; sem --seed vale DEFAULT_SEED.

const SEED_ARGUMENT: String = "--seed="
const CHARACTER_ARGUMENT: String = "--character="
const DEFAULT_SEED: int = 20261128
const BODY_BY_NAME: Dictionary[String, PackedScene] = {
	"male": preload("res://art/characters/adventurer_male.gltf"),
	"female": preload("res://art/characters/adventurer_female.gltf"),
}
const HAIR_BY_NAME: Dictionary[String, Color] = {
	"male": Color(0.29, 0.2, 0.15),
	"female": Color(0.62, 0.36, 0.2),
}
const DEFAULT_CHARACTER: String = "male"
## Procura do ponto de nascer: espiral a partir da origem, até achar campo plano e seco.
const SPAWN_ATTEMPTS: int = 400
const SPAWN_STEP: float = 14.0
const SPAWN_TURN: float = 2.4
const SPAWN_MIN_FLATNESS: float = 0.96
const SPAWN_LIFT: float = 0.3
## Música, ambiente (vento, campo, grilos, cantos) e voz da água: a mesma trilha da vila.
const WORLD_AUDIO: PackedScene = preload("res://features/audio/world_audio.tscn")
## Por caminho: classes novas podem ainda não estar no cache de class_name sem --import.
const DEMO_GUIDE_SCRIPT: GDScript = preload("res://features/ui/demo_guide.gd")
const DEMO_END_SCRIPT: GDScript = preload("res://features/ui/demo_end_screen.gd")

var world_seed: int = DEFAULT_SEED

var _is_playing: bool = false
var _is_keep_visit: bool = false
var _world: OpenWorld = OpenWorld.new()
var _lair: BoitataLair = BoitataLair.new()
var _demo_guide: CanvasLayer
var _demo_end_screen: CanvasLayer
var _demo_started_msec: int = 0
var _demo_falls: int = 0
var _demo_end_shown: bool = false

@onready var streamer: WildsStreamer = $Streamer
@onready var _horizon: WildsHorizon = $Horizon
@onready var _player: PlayerController = $Player
@onready var _fps_counter: FpsCounter = $FpsCounter
@onready var _settings_menu: SettingsMenu = $SettingsMenu
@onready var _day_night: DayNightCycle = $DayNight


func _ready() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var character: String = _read_argument(arguments, CHARACTER_ARGUMENT, DEFAULT_CHARACTER)
	var seed_text: String = _read_argument(arguments, SEED_ARGUMENT, str(DEFAULT_SEED))
	var is_keep_visit: bool = KeepVisit.is_requested(arguments)
	var spawn: Vector3

	KeepVisit.clear_request()
	_is_keep_visit = is_keep_visit
	KeepVisit.is_demo_mode = is_keep_visit

	add_child(WorldCompositor.new($WorldEnvironment, _day_night.sun))

	if not BODY_BY_NAME.has(character):
		character = DEFAULT_CHARACTER

	world_seed = seed_text.to_int()
	_day_night.world_seed = world_seed
	_world.name = "OpenWorld"
	_world.streamer = streamer
	_world.horizon = _horizon
	_world.player = _player
	_world.day_night = _day_night
	add_child(_world)

	if is_keep_visit:
		KeepVisit.start_over()

	_world.open(world_seed)
	_lair.settle(streamer.terrain)
	_world.add_lair(_lair, "BoitataLair")
	spawn = (
		KeepVisit.arrival(KeepVisit.castle_of(_world), streamer.terrain)
		if is_keep_visit
		else find_spawn(streamer.terrain)
	)
	_world.start_at(spawn)
	_player.global_position = spawn + Vector3.UP * SPAWN_LIFT
	_player.set_appearance(BODY_BY_NAME[character], HAIR_BY_NAME[character])
	_settings_menu.visibility_changed.connect(_follow_settings_menu)
	_open_audio()
	start_playing()

	if is_keep_visit:
		KeepVisit.begin(_world)
		_setup_demo_ui()
		_demo_started_msec = Time.get_ticks_msec()
		_demo_guide.call(&"show_briefly")


func _exit_tree() -> void:
	if _is_keep_visit:
		KeepVisit.is_demo_mode = false


## O Boot espera por isto antes de tirar a tela de carregamento. Na demo, é aqui que a masmorra
## fica pronta; até lá o herói não anda.
func finish_opening(on_progress: Callable = Callable()) -> void:
	if not _is_keep_visit:
		return

	_player.is_input_enabled = false
	await KeepVisit.prepare(_world, on_progress)
	_player.is_input_enabled = _is_playing and not _settings_menu.visible
	_demo_started_msec = Time.get_ticks_msec()
	if _demo_guide != null:
		_demo_guide.call(&"show_briefly")


## Entra no modo demo do Forsworn Keep a partir de --wilds sem recarregar a cena.
func jump_to_keep_demo() -> void:
	_is_keep_visit = true
	KeepVisit.is_demo_mode = true
	_setup_demo_ui()
	restart_keep_demo()


## Reinicia a demo do Forsworn Keep no portão, zerando tempo, quedas e progresso da demo.
func restart_keep_demo() -> void:
	_is_keep_visit = true
	KeepVisit.is_demo_mode = true
	_setup_demo_ui()
	_demo_started_msec = Time.get_ticks_msec()
	_demo_falls = 0
	_demo_end_shown = false
	if _demo_end_screen != null:
		_demo_end_screen.call(&"close", false)
	KeepVisit.restart(_world, SPAWN_LIFT)
	_is_playing = true
	_player.is_input_enabled = not _settings_menu.visible
	if not _settings_menu.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _demo_guide != null:
		_demo_guide.call(&"show_briefly")


## Campo aberto, plano e seco mais perto da origem: onde o jogador nasce.
static func find_spawn(terrain: WildsTerrain) -> Vector3:
	var spot: Vector2 = Vector2.ZERO

	for attempt in SPAWN_ATTEMPTS:
		spot = Vector2.from_angle(attempt * SPAWN_TURN) * sqrt(attempt) * SPAWN_STEP

		if _is_good_spawn(terrain, spot):
			break

	return Vector3(spot.x, terrain.height_at(spot.x, spot.y), spot.y)


func start_playing() -> void:
	_player.is_input_enabled = true
	_player.make_camera_current()
	_is_playing = true


## Esconde a interface e trava o jogador; a câmera fica com quem chamou (print, vídeo, medida).
func show_scenery() -> void:
	_fps_counter.hide()
	_player.is_input_enabled = false
	_player.set_physics_process(false)
	_is_playing = false


func set_time_of_day(day_time: float) -> void:
	_day_night.set_time_of_day(day_time)


## O mundo em volta do foco já está todo na cena.
func is_settled() -> bool:
	return _world.is_settled()


func open_world() -> OpenWorld:
	return _world


func lair() -> BoitataLair:
	return _lair


func _open_audio() -> void:
	var audio: Node3D = WORLD_AUDIO.instantiate()

	add_child(audio)
	_world.open_audio(audio)


static func _is_good_spawn(terrain: WildsTerrain, spot: Vector2) -> bool:
	var is_meadow: bool = terrain.biome_at(spot.x, spot.y) == WildsTerrain.Biome.MEADOW
	var is_dry: bool = terrain.water_level_at(spot.x, spot.y) == WildsRivers.NO_WATER
	var is_flat: bool = terrain.normal_at(spot.x, spot.y).y >= SPAWN_MIN_FLATNESS

	return is_meadow and is_dry and is_flat


func _read_argument(arguments: PackedStringArray, prefix: String, fallback: String) -> String:
	var value: String = fallback

	for argument in arguments:
		if argument.begins_with(prefix):
			value = argument.trim_prefix(prefix)

	return value


func _follow_settings_menu() -> void:
	var is_menu_open: bool = _settings_menu.visible
	var is_end_open: bool = _demo_end_screen != null and bool(_demo_end_screen.call(&"is_open"))

	_player.is_input_enabled = _is_playing and not is_menu_open and not is_end_open

	if is_menu_open or is_end_open or not _is_playing:
		return

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _setup_demo_ui() -> void:
	if _demo_guide == null:
		_demo_guide = DEMO_GUIDE_SCRIPT.new()
		add_child(_demo_guide)

	if _demo_end_screen == null:
		_demo_end_screen = DEMO_END_SCRIPT.new()
		_demo_end_screen.set(&"player", _player)
		_demo_end_screen.connect(&"keep_exploring", _on_demo_keep_exploring)
		_demo_end_screen.connect(&"replay_requested", restart_keep_demo)
		add_child(_demo_end_screen)

		var vitals: Vitals = _player.get_node_or_null(^"Vitals") as Vitals
		if vitals != null and not vitals.died.is_connected(_on_demo_player_fell):
			vitals.died.connect(_on_demo_player_fell)

		var castle: SealedKeep = KeepVisit.castle_of(_world)
		if castle != null and castle.door != null:
			if not castle.door.exited_by_light.is_connected(_on_keep_exited_by_light):
				castle.door.exited_by_light.connect(_on_keep_exited_by_light)


func _on_demo_player_fell() -> void:
	if KeepVisit.is_demo_mode:
		_demo_falls += 1


func _on_keep_exited_by_light() -> void:
	if not KeepVisit.is_demo_mode or _demo_end_shown or _demo_end_screen == null:
		return

	if not BossLedger.is_defeated(KeepHalls.BOSS):
		return

	var clear_seconds: float = (Time.get_ticks_msec() - _demo_started_msec) / 1000.0
	var boss_name: String = BossCatalog.of(KeepHalls.BOSS)["name"]

	_demo_end_shown = true
	if _demo_guide != null:
		_demo_guide.call(&"hide_guide", true)
	_demo_end_screen.call(&"open", clear_seconds, _demo_falls, boss_name)


func _on_demo_keep_exploring() -> void:
	_player.is_input_enabled = _is_playing and not _settings_menu.visible
	if _is_playing and not _settings_menu.visible:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
