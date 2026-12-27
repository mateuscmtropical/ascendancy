class_name Hub
extends Node3D
## Primeiro andar: vila inicial no centro cercada pelo mundo aberto (OpenWorld), com escolha de
## personagem, jogo em terceira pessoa ou tour (--cinematic).
## Argumentos (depois de --): --character=male|female pula a escolha; --cinematic roda o tour;
## --ruins começa no campo de ruínas destrutíveis (testar golpes e magias); --seed=N escolhe a
## semente do mundo gerado em volta da vila.

const CHARACTER_ARGUMENT: String = "--character="
const CINEMATIC_ARGUMENT: String = "--cinematic"
const SEED_ARGUMENT: String = "--seed="
const RUINS_ARGUMENT: String = "--ruins"
## Onde o jogador aparece com --ruins: na borda sul do campo, olhando as ruínas.
const RUINS_START_OFFSET: Vector3 = Vector3(0, 0.3, 20)
## O Boitatá mora no terreiro das casas abandonadas, na saída da vila: ronda o chão livre entre elas
## e persegue só até perto do portão.
const BOITATA_YARD: Vector3 = Vector3(2.0, 0.0, 3.0)
const BOITATA_ROAM: float = 9.0
const BOITATA_CHASE: float = 42.0
const CHOICE_BY_NAME: Dictionary[String, CharacterSelect.Choice] = {
	"male": CharacterSelect.Choice.MALE,
	"female": CharacterSelect.Choice.FEMALE,
}
const BODY_BY_CHOICE: Dictionary[CharacterSelect.Choice, PackedScene] = {
	CharacterSelect.Choice.MALE: preload("res://art/characters/adventurer_male.gltf"),
	CharacterSelect.Choice.FEMALE: preload("res://art/characters/adventurer_female.gltf"),
}
const HAIR_BY_CHOICE: Dictionary[CharacterSelect.Choice, Color] = {
	CharacterSelect.Choice.MALE: Color(0.29, 0.2, 0.15),
	CharacterSelect.Choice.FEMALE: Color(0.62, 0.36, 0.2),
}
## De noite o vitral visto de dentro quase apaga: só sobra o luar fraco atrás do vidro.
const NIGHT_GLASS_GLOW: float = 0.08
const GLASS_MATERIAL_MARK: String = "Glass"
## Abaixo disso os feixes somem: escondidos não custam nada (somar alfa 0 ainda custa overdraw).
const MIN_SHAFT_SUNLIGHT: float = 0.01

const WALKING_NPC_SCENE: PackedScene = preload("res://features/hub/walking_npc.tscn")
var world_seed: int = Wilds.DEFAULT_SEED
## Só o jogo de verdade (Boot) guarda o herói, as missões e o mapa: teste, filme e medição que abrem
## a vila direto não mexem no progresso de quem joga nesta máquina.
var keeps_progress: bool = false
## Quando verdadeiro (Boot), a abertura pesada do andar roda em etapas (finish_opening) por trás da
## tela de carregamento, evitando travar a thread principal num único quadro ao entrar na árvore.
var opens_in_steps: bool = false

var _shader_sun_direction: Vector3 = Vector3.ZERO
var _shader_sunlight: float = -1.0
var _is_playing: bool = false
var _world: OpenWorld = OpenWorld.new()
## Fumaça das chaminés da vila.
var _chimney_smoke: ChimneySmoke = ChimneySmoke.new()
var _lair: BoitataLair = BoitataLair.new()
## Material de vidro da catedral -> brilho (emissão) dele em pleno sol.
var _glass_day_glow: Dictionary[StandardMaterial3D, float] = {}

@onready var _player: PlayerController = $Player
@onready var _loot_toast: LootToast = $Player/LootToast
@onready var _ruins_field: Node3D = $RuinsField
@onready var _character_select: CharacterSelect = $CharacterSelect
@onready var _select_camera: Camera3D = $SelectCamera
@onready var _cinematic_tour: CinematicTour = $CinematicTour
@onready var _fps_counter: FpsCounter = $FpsCounter
@onready var _sun: DirectionalLight3D = $Sun
@onready var _settings_menu: SettingsMenu = $SettingsMenu
@onready var _day_night: DayNightCycle = $DayNight
@onready var _cathedral: Node3D = $Buildings/Cathedral
@onready var _light_shafts: Node3D = _cathedral.find_child("LightShafts", true, false)
@onready var _streamer: WildsStreamer = $WildsStreamer
@onready var _horizon: WildsHorizon = $WildsHorizon
@onready var _world_audio: Node = $HubAudio/WorldAudio
@onready var _townsfolk: Node3D = $Townsfolk


func _ready() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var seed_text: String = _read_argument(arguments, SEED_ARGUMENT)

	add_child(WorldCompositor.new($WorldEnvironment, _day_night.sun))

	if not seed_text.is_empty():
		world_seed = seed_text.to_int()
		_day_night.world_seed = world_seed

	_character_select.choice_previewed.connect(preview_choice)
	_character_select.choice_confirmed.connect(start_playing)
	_settings_menu.visibility_changed.connect(_follow_settings_menu)
	_collect_cathedral_glass()

	if opens_in_steps:
		_player.is_input_enabled = false
		_character_select.hide()
		_select_camera.make_current()
		return

	_open_wilds()
	_open_chimneys()
	_open_shops()
	_open_quests()
	# Atrás da tela de carregamento (Boot): cada ícone compila shader na primeira imagem.
	_loot_toast.prepare_icons()
	_enter_initial_mode(arguments)


## Termina a abertura do andar em etapas, cedendo um quadro entre cada marco/masmorra/espécie para
## a janela continuar respondendo e as superfícies compilarem aos poucos atrás da tela de carga.
func finish_opening(on_progress: Callable = Callable()) -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var yard: Vector3 = _ruins_field.position + BOITATA_YARD
	var clearing: WildsClearing = WildsClearing.hub_default()

	# Deixa os nós próprios da vila (hub.tscn) desenharem antes de empilhar o andar inteiro.
	await get_tree().process_frame
	await get_tree().process_frame
	# Atrás da tela de carregamento (Boot): os 29 ícones vão sendo feitos ao longo das etapas abaixo.
	_loot_toast.prepare_icons()

	_prepare_world()
	await _world.open_staged(
		world_seed,
		0,
		clearing,
		func(share: float) -> void:
			if on_progress.is_valid():
				on_progress.call(share * 0.88)
	)
	_lair.settle_at(_streamer.terrain, Vector2(yard.x, yard.z), BOITATA_ROAM, BOITATA_CHASE)
	_world.add_lair(_lair, "BoitataLair")
	_world.start_at(_player.global_position)
	await get_tree().process_frame
	_world.open_audio(_world_audio)
	_open_tavern()
	_open_bandstand()
	_select_camera.far = OpenWorld.CAMERA_FAR
	_report_progress(on_progress, 0.92)
	await get_tree().process_frame
	_open_chimneys()
	_open_shops()
	_report_progress(on_progress, 0.96)
	await get_tree().process_frame
	_open_quests()
	_enter_initial_mode(arguments)
	_report_progress(on_progress, 1.0)
	await get_tree().process_frame


func _enter_initial_mode(arguments: PackedStringArray) -> void:
	var character_name: String = _read_argument(arguments, CHARACTER_ARGUMENT)

	if CINEMATIC_ARGUMENT in arguments:
		show_scenery()
		_cinematic_tour.start_tour()

		return

	if keeps_progress and character_name.is_empty():
		character_name = HeroLedger.pick(
			HeroLedger.read().get(HeroLedger.HERO, {}), "body", character_name
		)

	if CHOICE_BY_NAME.has(character_name):
		start_playing(CHOICE_BY_NAME[character_name])

		return

	open_character_select()


static func _report_progress(on_progress: Callable, share: float) -> void:
	if on_progress.is_valid():
		on_progress.call(share)


## Feixes dos vitrais (art/shaders/light_shaft.gdshader) seguem o sol, não a luz direcional (que
## de noite vira a lua), e somem com a força dele: de noite e no eclipse não há feixe.
func _process(_delta: float) -> void:
	var sun_direction: Vector3 = -_day_night.sun_direction_now
	var sunlight: float = _day_night.sunlight

	if not _is_playing:
		_follow_active_camera()

	if not sun_direction.is_equal_approx(_shader_sun_direction):
		_shader_sun_direction = sun_direction
		RenderingServer.global_shader_parameter_set(&"sun_direction", sun_direction)

	if is_equal_approx(sunlight, _shader_sunlight):
		return

	_shader_sunlight = sunlight
	RenderingServer.global_shader_parameter_set(&"sunlight", sunlight)
	_dim_cathedral_glass(sunlight)

	if _light_shafts:
		_light_shafts.visible = sunlight > MIN_SHAFT_SUNLIGHT


func open_character_select() -> void:
	_player.is_input_enabled = false
	_select_camera.make_current()
	_character_select.show()


func preview_choice(choice: CharacterSelect.Choice) -> void:
	_player.set_appearance(BODY_BY_CHOICE[choice], HAIR_BY_CHOICE[choice])


func start_playing(choice: CharacterSelect.Choice) -> void:
	_character_select.hide()
	preview_choice(choice)
	_player.is_input_enabled = true
	_player.make_camera_current()
	_streamer.focus = _player
	_is_playing = true

	if keeps_progress:
		open_progress(CHOICE_BY_NAME.find_key(choice))
	else:
		BossLedger.give_back(_player.get_node(^"Inventory") as Inventory)

	if RUINS_ARGUMENT in OS.get_cmdline_user_args():
		_player.global_position = _ruins_field.global_position + RUINS_START_OFFSET


## Esconde a interface e trava o jogador; a câmera fica com quem chamou (tour, vídeo).
func show_scenery() -> void:
	_character_select.hide()
	_fps_counter.hide()
	_player.is_input_enabled = false
	_is_playing = false


## O mundo gerado em volta do foco já está todo carregado na cena.
func is_settled() -> bool:
	return _world.is_settled()


## Pula o céu para uma hora do dia (vídeo, tour); o relógio continua andando dali.
func set_time_of_day(day_time: float) -> void:
	_day_night.set_time_of_day(day_time)


func start_meteor_shower() -> void:
	_day_night.start_meteor_shower()


func _prepare_world() -> void:
	_world.name = "OpenWorld"
	_world.streamer = _streamer
	_world.horizon = _horizon
	_world.player = _player
	_world.day_night = _day_night
	_world.pens.assign($FarmAnimals.get_children())
	_world.life.add_town_trees($Trees)
	add_child(_world)


func _open_wilds() -> void:
	var yard: Vector3 = _ruins_field.position + BOITATA_YARD
	var clearing: WildsClearing = WildsClearing.hub_default()

	_prepare_world()
	_world.open(world_seed, 0, clearing)
	_lair.settle_at(_streamer.terrain, Vector2(yard.x, yard.z), BOITATA_ROAM, BOITATA_CHASE)
	_world.add_lair(_lair, "BoitataLair")
	_world.start_at(_player.global_position)
	_world.open_audio(_world_audio)
	_open_tavern()
	_open_bandstand()
	_select_camera.far = OpenWorld.CAMERA_FAR


## Os fregueses da noite entram como filhos da taverna (o espaço local é o do plano dela).
func _open_tavern() -> void:
	var crowd: TavernCrowd = TavernCrowd.new()

	crowd.name = "Crowd"
	crowd.day_night = _day_night
	crowd.listener = _player
	crowd.soundscape = _world_audio.get_node("Soundscape")
	$Shops/Shop04Tavern.add_child(crowd)


## A musicista do coreto toca alaúde e a música sai dele.
func _open_bandstand() -> void:
	_give_lute(_townsfolk.get_node(^"Bard"))

	if _world.barrow != null:
		_give_lute(_world.barrow.fair.get_node(BarrowFair.MINSTREL))


func _give_lute(minstrel: Node3D) -> void:
	var bard: BandstandBard = BandstandBard.new()

	bard.name = "Bandstand"
	bard.day_night = _day_night
	bard.listener = _player
	bard.soundscape = _world_audio.get_node("Soundscape")
	minstrel.add_child(bard)


func _open_chimneys() -> void:
	_chimney_smoke.name = "ChimneySmoke"
	_chimney_smoke.day_night = _day_night
	add_child(_chimney_smoke)


## Uma tela de loja para a praça e um balcão em cada lojista que vende (ShopCatalog): perto dele,
## a tecla de interagir abre a loja dele.
func _open_shops() -> void:
	var screen: ShopScreen = ShopScreen.new()

	add_child(screen)

	for shop in ShopCatalog.SHOPS:
		_open_counter(shop, screen)


## O herói, as missões e o mapa explorado continuam de onde a última sessão parou, e passam a ser
## guardados. body: o corpo dele, pelo nome.
func open_progress(body: String) -> void:
	var keeper: HeroKeeper = HeroKeeper.new(_player, _day_night)
	var here: Vector3

	keeper.body = body
	add_child(keeper)
	here = keeper.open(HeroLedger.read())

	if here.is_finite() and world_seed == Wilds.DEFAULT_SEED:
		_world.return_to(here)

	(get_node(^"QuestLog") as QuestLog).open_book()
	(_player.get_node(^"WorldMapScreen") as WorldMapScreen).open_book()


## As missões (QuestCatalog): o caderno, a conversa, o rastreador e quem pede cada uma, um morador
## que já existe na vila ou um posto aqui de pé no lugar dele.
func _open_quests() -> void:
	var quest_log: QuestLog = QuestLog.new()
	var dialog: QuestDialog = QuestDialog.new()

	quest_log.name = "QuestLog"
	add_child(quest_log)
	quest_log.watch(_player.get_node(^"Inventory") as Inventory)
	dialog.quest_log = quest_log
	add_child(dialog)
	add_child(QuestTracker.new(quest_log))

	# O que a Tower Roc já comeu em outro dia conta para a menina da pipa.
	for _meal in RocTrust.meals():
		quest_log.achieve(QuestCatalog.Quest.EGG)

	if _world.glasshaven != null:
		_world.glasshaven.kite.follow(quest_log)

	for quest in QuestCatalog.QUESTS:
		var giver: Node3D = _quest_giver_of(quest)

		if giver != null:
			giver.add_child(QuestGiver.new(quest, quest_log, dialog))


## Quem está no campo role de data: um morador da vila ou, com "aboard", alguém da feira da Old
## Barrow, com "farm", da fazenda de Westfold (nulo no mundo que não tem a estrada dela) e, com
## "spire", de Spirewick; com "post", o capitão do posto do norte; com "well", a zeladora do
## chafariz de Eastwater, com "gate", o carreteiro parado na porta dela, com "kite", a menina da
## pipa de Glasshaven, e com "wall", quem manda em Anchorfoot.
func _someone(data: Dictionary, role: String) -> Node3D:
	var crowd: Node3D = _townsfolk

	if data.has("aboard"):
		crowd = null if _world.barrow == null else _world.barrow.fair
	elif data.has("farm"):
		crowd = _world.westfold
	elif data.has("spire"):
		crowd = _world.spirewick
	elif data.has("post"):
		crowd = _world.north_post
	elif data.has("well"):
		crowd = _world.eastwater
	elif data.has("gate"):
		crowd = _world.carter
	elif data.has("kite"):
		crowd = null if _world.glasshaven == null else _world.glasshaven.kite
	elif data.has("wall"):
		crowd = _world.anchorfoot

	return null if crowd == null else crowd.get_node_or_null(String(data[role]))


func _quest_giver_of(quest: QuestCatalog.Quest) -> Node3D:
	var data: Dictionary = QuestCatalog.QUESTS[quest]
	var npc: WalkingNpc = null

	if data.has("npc"):
		return _someone(data, "npc")

	var body_key: StringName = StringName(data["body"])

	npc = WALKING_NPC_SCENE.instantiate()
	npc.name = String(data["voice"]).capitalize() + "Quest"
	npc.body_scene = (
		TavernCrowd.BODY_SCENES[body_key]
		if TavernCrowd.BODY_SCENES.has(body_key)
		else load(QuestCatalog.BODY_PATH % data["body"])
	)
	npc.activity = WalkingNpc.Activity.STAND
	npc.position = data["spot"]
	npc.rotation.y = deg_to_rad(data["facing"])
	_townsfolk.add_child(npc)

	return npc


func _open_counter(shop: ShopCatalog.Shop, screen: ShopScreen) -> void:
	var keeper: Node3D = _someone(ShopCatalog.SHOPS[shop], "keeper")

	if keeper == null:
		return

	keeper.add_child(ShopCounter.new(shop, screen))


func _follow_active_camera() -> void:
	var active_camera: Camera3D = get_viewport().get_camera_3d()

	if active_camera != null:
		_streamer.focus = active_camera


## Menu aberto trava o personagem; ao fechar, quem estava jogando volta com o mouse preso.
func _follow_settings_menu() -> void:
	var is_menu_open: bool = _settings_menu.visible

	_player.is_input_enabled = _is_playing and not is_menu_open

	if is_menu_open or not _is_playing:
		return

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _read_argument(arguments: PackedStringArray, prefix: String) -> String:
	for argument in arguments:
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)

	return ""


func _collect_cathedral_glass() -> void:
	var meshes: Array[Node] = _cathedral.find_children("*", "MeshInstance3D", true, false)

	for mesh in meshes:
		_collect_glass_of(mesh as MeshInstance3D)


func _collect_glass_of(mesh: MeshInstance3D) -> void:
	if mesh.mesh == null:
		return

	for surface in mesh.mesh.get_surface_count():
		var material: StandardMaterial3D = (
			mesh.mesh.surface_get_material(surface) as StandardMaterial3D
		)

		if material == null or not material.emission_enabled:
			continue

		if not material.resource_name.contains(GLASS_MATERIAL_MARK):
			continue

		_glass_day_glow[material] = material.emission_energy_multiplier


func _dim_cathedral_glass(sunlight: float) -> void:
	var glow_share: float = lerpf(NIGHT_GLASS_GLOW, 1.0, sunlight)

	for material in _glass_day_glow:
		material.emission_energy_multiplier = _glass_day_glow[material] * glow_share
