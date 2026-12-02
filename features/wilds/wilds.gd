class_name Wilds
extends Node3D
## Mundo gerado fora da cidade: relevo, rios, biomas, plantas e bichos saídos de uma semente e
## carregados aos pedaços em volta do jogador (WildsStreamer), com as serras ao longe
## (WildsHorizon). `jogar.bat --wilds [--seed=N] [--character=male|female]`.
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
## As serras ficam a quilômetros: a câmera precisa enxergar até lá.
const CAMERA_FAR: float = 7000.0
## Procura do ponto de nascer: espiral a partir da origem, até achar campo plano e seco.
const SPAWN_ATTEMPTS: int = 400
const SPAWN_STEP: float = 14.0
const SPAWN_TURN: float = 2.4
const SPAWN_MIN_FLATNESS: float = 0.96
const SPAWN_LIFT: float = 0.3
## Música, ambiente (vento, campo, grilos, cantos) e voz da água: a mesma trilha da vila.
const WORLD_AUDIO: PackedScene = preload("res://features/audio/world_audio.tscn")

var world_seed: int = DEFAULT_SEED

var _is_playing: bool = false
var _grass: WildsGrass = WildsGrass.new()
var _clutter: WildsNearClutter = WildsNearClutter.new()
var _far_trees: WildsFarTrees = WildsFarTrees.new()
## Borboletas, revoadas e folhas caindo em volta do jogador.
var _life: WorldLife = WorldLife.new()
var _lair: BoitataLair = BoitataLair.new()

@onready var streamer: WildsStreamer = $Streamer
@onready var _horizon: WildsHorizon = $Horizon
@onready var _scars: WildsScars = $Scars
@onready var _fauna: WildsFaunaKeeper = $Fauna
@onready var _player: PlayerController = $Player
@onready var _fps_counter: FpsCounter = $FpsCounter
@onready var _settings_menu: SettingsMenu = $SettingsMenu
@onready var _day_night: DayNightCycle = $DayNight


func _ready() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var character: String = _read_argument(arguments, CHARACTER_ARGUMENT, DEFAULT_CHARACTER)
	var seed_text: String = _read_argument(arguments, SEED_ARGUMENT, str(DEFAULT_SEED))
	var spawn: Vector3

	if not BODY_BY_NAME.has(character):
		character = DEFAULT_CHARACTER

	world_seed = seed_text.to_int()
	_day_night.world_seed = world_seed
	streamer.open_world(world_seed)
	_lair.name = "BoitataLair"
	_lair.streamer = streamer
	_lair.scars = _scars
	_lair.prey = _player
	_lair.settle(streamer.terrain)
	add_child(_lair)
	_grass.name = "Grass"
	_grass.world_seed = world_seed
	_grass.streamer = streamer
	add_child(_grass)
	_clutter.name = "NearClutter"
	_clutter.world_seed = world_seed
	_clutter.streamer = streamer
	add_child(_clutter)
	_far_trees.name = "FarTrees"
	_far_trees.streamer = streamer
	_far_trees.horizon = _horizon
	add_child(_far_trees)
	_scars.grass = _grass
	_scars.clutter = _clutter
	_fauna.ground = streamer.height_at
	_fauna.is_water = streamer.is_water_at
	_fauna.world_seed = world_seed
	_fauna.floor_index = streamer.terrain.floor_index
	streamer.chunk_loaded.connect(_on_chunk_loaded)
	streamer.chunk_unloaded.connect(_fauna.remove_chunk)
	streamer.chunk_unloaded.connect(_life.remove_chunk)
	spawn = find_spawn(streamer.terrain)
	streamer.focus = _player
	streamer.load_around(spawn)
	_horizon.streamer = streamer
	_player.global_position = spawn + Vector3.UP * SPAWN_LIFT
	_player.set_appearance(BODY_BY_NAME[character], HAIR_BY_NAME[character])
	_see_far(_player)
	_settings_menu.visibility_changed.connect(_follow_settings_menu)
	_life.name = "WorldLife"
	_life.streamer = streamer
	_life.day_night = _day_night
	add_child(_life)
	_open_audio()
	start_playing()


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
	return streamer.is_settled() and _horizon.is_settled() and _far_trees.is_settled()


func grass() -> WildsGrass:
	return _grass


func lair() -> BoitataLair:
	return _lair


func _open_audio() -> void:
	var audio: Node3D = WORLD_AUDIO.instantiate()
	var soundscape: Soundscape = audio.get_node("Soundscape")
	var water: WaterVoices = audio.get_node("WaterVoices")

	add_child(audio)
	soundscape.listener = _player
	soundscape.day_night = _day_night
	soundscape.listen_to_spells(_player.get_node("SpellCaster"))
	water.listener = _player
	water.rivers = streamer.terrain.rivers


func _on_chunk_loaded(chunk: WildsChunk, _view: WildsChunkView) -> void:
	_fauna.add_chunk(chunk)
	_life.add_chunk(chunk)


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


func _see_far(player: Node) -> void:
	var cameras: Array[Node] = player.find_children("*", "Camera3D", true, false)

	for camera: Camera3D in cameras:
		camera.far = CAMERA_FAR


func _follow_settings_menu() -> void:
	var is_menu_open: bool = _settings_menu.visible

	_player.is_input_enabled = _is_playing and not is_menu_open

	if is_menu_open or not _is_playing:
		return

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
