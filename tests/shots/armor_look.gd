extends Node3D
## As quatro classes de armadura viva dentro da fortaleza do mundo de verdade, para julgar os corpos
## com a luz do jogo: de frente e de costas, de perto, na distância de luta e de longe, paradas,
## andando e atacando, de olhos acesos. Argumentos (depois de --): --out=<pasta>,
## [--only=fila,perto,golpe,longe], [--places=praca,...], [--time-of-day=0.4]; [--ranks=warrior]: no
## lugar das quatro classes, a mesma em cada grau (ArmorRank), da mais fraca à mais forte. Grava
## <lugar>_<vista>.jpg. armor_look.tscn usa o mundo inteiro; armor_look_keep.tscn, só o trecho da
## praça com a penumbra de dentro (GloomZone), leve o bastante para a CPU. Sem placa de vídeo,
## com --fixed-fps 10: os segundos contam por quadro.

const MODEL: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const ROLES: Array[String] = ["warrior", "assassin", "archer", "mage"]
## O chão livre de cada lugar, em metros da planta; a câmera fica do lado do z menor.
const PLACES: Dictionary[String, Vector3] = {
	"praca": Vector3(116.0, 25.6, 57.0),
	"estrada": Vector3(204.0, 3.2, 226.0),
	"trono": Vector3(156.0, 0.0, 308.0),
}
const YARD_REGION: String = "B"
const APART: float = 1.7
const EYE_HEIGHT: float = 1.7
## A câmera do jogo fica a uns 4,2 m do herói, e ele a uns 2,5 do bicho.
const FIGHT_FAR: float = 6.7
const AFAR: Array[float] = [12.0, 20.0]
const NEAR: float = 2.3
const BLOW_FAR: float = 3.6
## [clipe, fração dele] de cada pose; quem não tem o clipe usa o segundo.
const POSES: Array[Array] = [
	["Walk", "Walk", 0.3],
	["Run", "Run", 0.25],
	["Run", "Run", 0.7],
	["Attack", "Shoot", 0.15],
	["Attack", "Shoot", 0.4],
	["Attack", "Shoot", 0.65],
	["Attack_Heavy", "Shoot", 0.35],
	["Attack_Heavy", "Shoot", 0.6],
	["Hit", "Hit", 0.4],
	["Death", "Death", 0.6],
]
## A névoa leva isto para encher.
const SETTLE_SECONDS: float = 1.2
const MOST_WAIT_SECONDS: float = 90.0
const NEAR_RINGS: int = 2
const CLEAR_WITHIN: float = 45.0

var _arguments: Dictionary[String, String] = {}
var _keep: Node3D
var _models: Array[LivingArmorModel] = []
var _is_blow: bool = false

## Nulo em armor_look_keep.tscn.
@onready var _wilds: Wilds = get_node_or_null(^"Wilds")
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_camera.near = 0.05
	_camera.make_current()

	if _wilds != null:
		_open_world()

	_run.call_deferred()


func _open_world() -> void:
	_wilds.show_scenery()
	_wilds.open_world().player.visible = false
	(_wilds.open_world().player.get_node(^"PlayerCombat") as PlayerCombat).vitals.god_mode = true

	for layer: CanvasLayer in _wilds.find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	_camera.far = OpenWorld.CAMERA_FAR
	_wilds.streamer.focus = _camera
	_wilds.set_time_of_day(_arguments.get("--time-of-day", "0.4").to_float())


func _run() -> void:
	if _arguments.has("--bare"):
		_keep = _bare_floor()
	elif _wilds == null:
		_keep = DungeonKeep.make(YARD_REGION)
		add_child(_keep)
	else:
		for dungeon: Dungeon in _wilds.open_world().dungeons:
			if dungeon is KeepDungeon:
				_keep = (dungeon as KeepDungeon).keep

	for listed: Array in _cast():
		var model: LivingArmorModel = MODEL.instantiate()

		model.role = listed[0]
		model.rank = listed[1]
		model.is_statue = true
		_keep.add_child(model)
		model._rouse(true)
		model._soul.is_striking = func() -> bool: return _is_blow
		_models.append(model)

	for place in PLACES if _wilds != null else PLACES.keys().slice(0, 1):
		if not _arguments.has("--places") or place in _arguments["--places"].split(","):
			await _photograph(place)

	get_tree().quit()


## [classe, grau] de cada uma na fila; sem grau, o aço do arquivo.
func _cast() -> Array:
	if not _arguments.has("--ranks"):
		return ROLES.map(func(role: String) -> Array: return [role, null])

	return ArmorRank.Grade.values().map(
		func(grade: ArmorRank.Grade) -> Array: return [_arguments["--ranks"], ArmorRank.of(grade)]
	)


## --bare: só um piso cinza e duas luzes de tocha no lugar da praça, para julgar os corpos depressa.
func _bare_floor() -> Node3D:
	var stage: Node3D = Node3D.new()
	var ground: MeshInstance3D = MeshInstance3D.new()
	var slab: PlaneMesh = PlaneMesh.new()
	var stone: StandardMaterial3D = StandardMaterial3D.new()

	stone.albedo_color = Color(0.3, 0.29, 0.29)
	slab.size = Vector2.ONE * 60.0
	slab.material = stone
	ground.mesh = slab
	ground.position = PLACES.values()[0]
	stage.add_child(ground)

	for side: float in [-3.0, 3.0]:
		var torch: OmniLight3D = OmniLight3D.new()

		torch.light_color = Color(1.0, 0.55, 0.22)
		torch.light_energy = 2.0
		torch.omni_range = 7.0
		torch.position = ground.position + Vector3(side, 2.6, 5.0)
		stage.add_child(torch)

	add_child(stage)

	return stage


func _photograph(place: String) -> void:
	for is_back: bool in [false, true]:
		var side: String = "costas" if is_back else "frente"

		_line_up(PLACES[place], is_back)
		_pose_all(["Idle", "Idle", 0.0])

		if _wants("fila"):
			await _shoot(place, "fila_" + side, PLACES[place], FIGHT_FAR)

		if _wants("longe") and not is_back:
			for far in AFAR:
				await _shoot(place, "longe_%d" % far, PLACES[place], far)

		# De perto e em golpe só na praça: o corpo é o mesmo nos outros lugares.
		if place == PLACES.keys()[0]:
			await _photograph_each(place, side)


func _photograph_each(place: String, side: String) -> void:
	for model in _models:
		if _wants("perto"):
			_pose_all(["Idle", "Idle", 0.0])
			await _shoot(place, "perto_%s_%s" % [_name_of(model), side], model.position, NEAR)

	for index in POSES.size():
		if _wants("golpe"):
			_pose_all(POSES[index])

			for model in _models:
				await _shoot(
					place,
					"golpe_%s_%d_%s" % [_name_of(model), index, side],
					model.position,
					BLOW_FAR
				)


static func _name_of(model: LivingArmorModel) -> String:
	return model.role if model.rank == null else "%s%d" % [model.role, model.rank.grade]


func _wants(what: String) -> bool:
	return not _arguments.has("--only") or what in _arguments["--only"].split(",")


func _line_up(middle: Vector3, is_back: bool) -> void:
	for index in _models.size():
		_models[index].position = (
			middle + Vector3((index - (_models.size() - 1) * 0.5) * APART, 0.0, 0.0)
		)
		_models[index].rotation.y = 0.45 if is_back else PI + 0.45


func _pose_all(pose: Array) -> void:
	_is_blow = pose[1] == "Shoot"

	for model in _models:
		var player: AnimationPlayer = model._animation_player
		var clip: String = pose[1] if model.main_weapon in ["besta", "cajado"] else pose[0]

		player.active = true
		player.play(clip)
		player.seek(player.current_animation_length * pose[2], true)
		player.pause()


func _shoot(place: String, view: String, spot: Vector3, away: float) -> void:
	var eye: Vector3 = spot + Vector3(0.0, EYE_HEIGHT, -away)

	_camera.look_at_from_position(
		_keep.to_global(eye), _keep.to_global(spot + Vector3(0.0, 1.05, 0.0))
	)

	if _wilds != null:
		await _bring_world()

	await get_tree().create_timer(SETTLE_SECONDS).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(
		_arguments["--out"].path_join("%s_%s.jpg" % [place, view]), 0.93
	)
	print("SHOT %s_%s %d s" % [place, view, Time.get_ticks_msec() / 1000])


## O mundo em volta da câmera, sem ninguém que entre na foto.
func _bring_world() -> void:
	var started: int = Time.get_ticks_msec()

	_wilds.open_world().player.global_position = _camera.global_position
	await get_tree().process_frame

	while _wilds.streamer.complete_rings() < NEAR_RINGS:
		await get_tree().process_frame

		if Time.get_ticks_msec() - started > MOST_WAIT_SECONDS * 1000.0:
			break

	# Os guardas do lugar acordariam em cima do herói e entrariam na foto.
	for creature: Node3D in _wilds.find_children("*", "Creature", true, false):
		# O chefe fica: a luta dele (BossFight) o procura a cada quadro.
		if creature is Boss:
			continue

		if creature.global_position.distance_to(_camera.global_position) < CLEAR_WITHIN:
			creature.queue_free()
