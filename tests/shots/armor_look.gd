extends Node3D
## As quatro classes de armadura viva dentro da fortaleza do mundo de verdade, para julgar os corpos
## com a luz do jogo: de frente e de costas, de perto, na distância de luta e de longe, paradas,
## andando e atacando, de olhos acesos. Argumentos (depois de --): --out=<pasta>,
## [--only=fila,perto,golpe,longe], [--time-of-day=0.4]. Grava <lugar>_<vista>.jpg.

const MODEL: PackedScene = preload("res://features/mobs/living_armor_model.tscn")
const ROLES: Array[String] = ["warrior", "assassin", "archer", "mage"]
## O chão livre de cada lugar, em metros da planta; a câmera fica do lado do z menor.
const PLACES: Dictionary[String, Vector3] = {
	"praca": Vector3(116.0, 25.6, 57.0),
	"estrada": Vector3(204.0, 3.2, 226.0),
	"trono": Vector3(156.0, 0.0, 308.0),
}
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
const SETTLE_SECONDS: float = 0.6
const MOST_WAIT_SECONDS: float = 90.0
const NEAR_RINGS: int = 2
const CLEAR_WITHIN: float = 45.0

var _arguments: Dictionary[String, String] = {}
var _keep: DungeonKeep
var _models: Array[LivingArmorModel] = []
var _is_blow: bool = false

@onready var _wilds: Wilds = $Wilds
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	for argument in OS.get_cmdline_user_args():
		_arguments[argument.get_slice("=", 0)] = argument.substr(argument.find("=") + 1)

	_wilds.show_scenery()
	_wilds.open_world().player.visible = false
	(_wilds.open_world().player.get_node(^"PlayerCombat") as PlayerCombat).vitals.god_mode = true

	for layer: CanvasLayer in _wilds.find_children("*", "CanvasLayer", true, false):
		layer.visible = false

	_camera.far = OpenWorld.CAMERA_FAR
	_camera.near = 0.05
	_camera.make_current()
	_wilds.streamer.focus = _camera
	_wilds.set_time_of_day(_arguments.get("--time-of-day", "0.4").to_float())
	_run.call_deferred()


func _run() -> void:
	for dungeon: Dungeon in _wilds.open_world().dungeons:
		if dungeon is KeepDungeon:
			_keep = (dungeon as KeepDungeon).keep

	for role in ROLES:
		var model: LivingArmorModel = MODEL.instantiate()

		model.role = role
		model.is_statue = true
		_keep.add_child(model)
		model._rouse(true)
		model._soul.is_striking = func() -> bool: return _is_blow
		_models.append(model)

	for place in PLACES:
		await _photograph(place)

	get_tree().quit()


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
			await _shoot(place, "perto_%s_%s" % [model.role, side], model.position, NEAR)

	for index in POSES.size():
		if _wants("golpe"):
			_pose_all(POSES[index])

			for model in _models:
				await _shoot(
					place, "golpe_%s_%d_%s" % [model.role, index, side], model.position, BLOW_FAR
				)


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
	var started: int = Time.get_ticks_msec()
	var eye: Vector3 = spot + Vector3(0.0, EYE_HEIGHT, -away)

	_camera.look_at_from_position(
		_keep.to_global(eye), _keep.to_global(spot + Vector3(0.0, 1.05, 0.0))
	)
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

	await get_tree().create_timer(SETTLE_SECONDS).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(
		_arguments["--out"].path_join("%s_%s.jpg" % [place, view]), 0.93
	)
	print(
		(
			"SHOT %s_%s calls=%d tris_m=%.2f"
			% [
				place,
				view,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000000.0,
			]
		)
	)
